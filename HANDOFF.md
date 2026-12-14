# HANDOFF: build your own agent-memory-stack

This file is written so you **or an AI coding agent working for you** (Claude Code, etc.) can build the whole setup from scratch. Work through the phases in order; each ends with a check. Replace every `<placeholder>`.

## Placeholders

| Placeholder | Meaning | Example |
|---|---|---|
| `<tailnet>` | Your Tailscale tailnet name | `tail1234ab` |
| `<memory-host>` | Tailscale node name of the memory server | `memory` |
| `<vault-user>` | Linux user that owns the vault on the server (UID 1000 in the container) | `vault` |
| `<agent-host>` | Machine that runs Acclimatize | `agentbox` |
| `<gh-owner>/<vault-repo>` | **Private** GitHub repo that backs up the vault | `alice/second-brain` |
| `<ntfy-topic>` | ntfy topic for notifications | `basic-memory` |

## Rules for the agent doing this build
- Never put secrets in chat, notes or commits. Tokens go in root-owned files via a `read -rsp` prompt the human types into.
- Confirm with the human before anything destructive or network-exposing. The memory server has **no auth**: it must only listen on loopback, published to the tailnet with Tailscale Serve. Never port-forward it.
- Verify each phase with its check before moving on.

## Prerequisites
- A Linux host for the memory server (a small VM/LXC is plenty: 2–4 CPU, 4–6 GB RAM; each Basic Memory container uses ~850 MB).
- Docker + Docker Compose, Tailscale on every device, git, `gitleaks` (`apt install gitleaks`).
- A private GitHub repo for the vault and a deploy key with write access.
- Optional: Obsidian + Syncthing on your laptop; a second machine for the agents; self-hosted ntfy.

---

## Phase 0: Memory server
1. Create `/srv/basic-memory/{main,agents,state}` owned by `<vault-user>`. Clone your vault repo so its **root** is `/srv/basic-memory/` with `main/` and `agents/` as sibling folders (one repo backs up both projects).
2. Copy [`server/.gitignore`](server/.gitignore) to `/srv/basic-memory/.gitignore` (ignores `state/` and the per-container state dirs: SQLite index and config are rebuildable and must never be committed).
3. Copy [`server/compose.yaml`](server/compose.yaml) to `/opt/basic-memory/compose.yaml`. Start only the main service first: `docker compose up -d basic-memory`.
4. Publish it to the tailnet: `tailscale serve --bg http://127.0.0.1:8000` → `https://<memory-host>.<tailnet>.ts.net/mcp`.

**Check:** from another tailnet device, an MCP `initialize` POST to `/mcp` returns 200; `bm_project list` shows `main` and `agents`.

## Phase 1: Backups with a secret scan and attribution
1. Install [`server/bm-git-backup`](server/bm-git-backup) to `/usr/local/bin/` and the two systemd files in [`server/`](server/) (`bm-git-backup.service`, `.timer`, every 15 min, runs as `<vault-user>`).
2. Set `NTFY_URL` in the script if you want push alerts.

What it does: `git add -A` → **gitleaks** on staged changes (on a hit: unstage, don't commit, alert) → commit with a message that lists every file and its `updated_by` → `pull --rebase` (abort and alert on conflict) → push. Never force-pushes.

**Check:** put a fake AWS key (`AKIA` + 16 random uppercase letters/digits) in `agents/inbox/test.md`, run the script: it must exit 1, commit nothing, and alert. Delete the file.

## Phase 2: House rules and schemas
1. Copy [`templates/AGENT_GUIDE.md`](templates/AGENT_GUIDE.md) into `main/AGENTS.md` (title "Agent Guide"). Edit the folder layout to match your vault.
2. Copy the Picoschemas from [`templates/schemas/`](templates/schemas/) into `main/schemas/`. They are deliberately loose (`validation: warn`, all fields optional).

**Check:** `bm schema validate` runs with warnings only.

## Phase 3: Session traces
1. Copy [`templates/sessions-README.md`](templates/sessions-README.md) to `agents/sessions/README.md`.
2. Wire each engine:
   - **Claude Code:** add [`clients/claude-code/CLAUDE.md.snippet`](clients/claude-code/CLAUDE.md.snippet) to `~/.claude/CLAUDE.md` and install the skill [`clients/claude-code/skills/trace/SKILL.md`](clients/claude-code/skills/trace/SKILL.md) to `~/.claude/skills/trace/`.
   - **Hermes agents:** add [`clients/hermes/SOUL-memory-section.md`](clients/hermes/SOUL-memory-section.md) to each `SOUL.md` and the MCP block in [`clients/hermes/config-snippet.yaml`](clients/hermes/config-snippet.yaml) to `config.yaml`. If your SOULs are root-owned and immutable (recommended), `chattr -i` → edit → `chattr +i`.
   - **Chat apps** (Claude.ai, Grok, Gemini, other chat apps): paste [`templates/bootstrap-prompt.md`](templates/bootstrap-prompt.md) into their custom instructions / personal preferences.

**Check:** after a day, `agents/sessions/` has traces from at least two engines.

## Phase 4: Cheap reads: lessons and hub briefs
1. Create `agents/lessons/All Agents Lessons.md` and one `agents/lessons/<agent> Lessons.md` per agent from [`templates/lessons.md`](templates/lessons.md).
2. Add a `## Brief` (≤10 lines, dated, see [`templates/hub-brief.md`](templates/hub-brief.md)) to the top of each hub note (one hub per major topic).
3. The read order (lessons → shared lessons → hub Brief → search) is already in the Agent Guide, CLAUDE.md snippet, SOUL section and bootstrap prompt.

**Check:** compare session-start search calls / tokens for a week before and after.

## Phase 5: Who can write `main`
Default here: **every agent you run writes `main`**, with no delete/move tools, so anything you ask to save is saved from any chat. The safety net is git (undo), gitleaks, `updated_by`, and Acclimatize's nightly review of agent edits.

For agents you don't run yourself (or untrusted models), start the optional containers in `compose.yaml`:
- `basic-memory-ro` (`--project main`, `main` mounted `:ro`, :8001): give clients **read tools only**.
- `basic-memory-agents` (`--project agents`, :8002): writable scratch.

> ⚠️ Don't rely on a `:ro` mount alone: Basic Memory 1.0.0 reports writes to a read-only mount as successful and silently drops them. Restrict tools in the client too. See [docs/lessons-learned.md](docs/lessons-learned.md).

## Phase 6: Acclimatize (the dream job)
On `<agent-host>`:
1. Copy the [`acclimatize/`](acclimatize/) folder there and fill the placeholders in `mcp.json`, `run.sh` and `install.sh`.
2. Create a **fine-grained** GitHub token: Only select repositories → `<vault-repo>`; Repository permissions → **Contents: Read and write**, **Pull requests: Read and write**. Check the token page afterwards: it should list both as read *and write*.
3. `sudo bash install.sh`. It creates user `acclimatize`, installs Claude Code (official installer), saves the GitHub token to `/etc/acclimatize/github-token` (root:acclimatize 640), clones the vault to `/srv/acclimatize/vault`, and enables the timers (nightly 03:13, weekly Sunday 04:13).
4. Sign Claude Code in as that user: `sudo -u acclimatize -i claude` → log in with your Claude account → `/exit`. (Don't use `claude setup-token` for this: the token is shown masked and can't be copied.)

How it stays safe:
- `settings.json`: allow only the memory MCP tools, `Read` of the checkout, `Edit` of `main/` in the checkout; deny Bash, web, delete/move, and reads of `/etc`, `/home`, `/proc`, `/opt` (so it can't read its own credentials).
- `run.sh` (root-owned): refuses deletions, files outside `main/`, protected folders; runs gitleaks; pushes `dream/<date>-<mode>`; opens a PR; pings ntfy.
- Merging the PR is the only way its changes reach `main`; the server's 15-minute backup `git pull` brings them live.

**Check (seeded test):** create a test note in `main` with two facts; write two fake session traces in `agents/sessions/test-a/` and `test-b/` containing 5 near-identical `[lesson]` lines and one `[fact]` that contradicts the test note. Run `sudo -u acclimatize /opt/acclimatize/run.sh nightly --since <today>`. Expect: the 5 lessons merged into 1 in `All Agents Lessons`, the stale fact marked `[superseded]`, a dream report in `agents/dreams/`, and a PR. Merge it, confirm the live note changed within 15 minutes, then delete the fixtures.

## Phase 7: Notifications
Self-hosted ntfy (tailnet only) with topic `<ntfy-topic>`; subscribe in the ntfy phone app with "Use another server". `run.sh` pings after every run (PR link or "no PR tonight") and on failures; `bm-git-backup` pings on a blocked snapshot or push problem.

## Phase 8: Measure
- Memory accuracy: 10 questions about your vault, answered by each engine, scored against the notes; before Acclimatize and two weeks after.
- Repeated-mistake rate: `[issue]`s in traces whose fix already exists as a `[lesson]`; should trend to zero.
- Dream quality: share of dream PRs merged unchanged.
- Session-start tokens and search calls (Phase 4 check).

## Day-2 operations
- **Undo a bad agent edit:** `git log -- main/<note>.md` on the server, then `git revert` or copy the old version back.
- **Pause Acclimatize:** `sudo systemctl disable --now acclimatize-nightly.timer acclimatize-weekly.timer`.
- **Logs:** `/srv/acclimatize/state/logs/`, `journalctl -t bm-git-backup`.
- **Rotate the GitHub token:** create a new one, write it to `/etc/acclimatize/github-token`, delete the old one.
