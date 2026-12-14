# Lessons learned

Things that went wrong or surprised us while building this, so you can skip them.

## Basic Memory
- **A `:ro` mount does not make Basic Memory read-only.** In 1.0.0, a `bm_write`/`bm_edit` against a project whose folder is mounted read-only returns success, updates the SQLite index, and silently drops the file write. Agents would believe they saved things they didn't. Fix: run a separate container per project with `--project <name>` (the `project` argument is then ignored, so an agents-only server can never reach `main`), and give clients only read tools on the read-only one. Keep the `:ro` mount as a second layer.
- **Each container needs its own state dir** (config + SQLite index). Don't share `~/.basic-memory` between containers. For a read-only container set `ensure_frontmatter_on_sync: false` in its config, or it tries to add frontmatter to files it can't write.
- **Give each extra container its own state dir in `.gitignore`** before the next backup runs, or you'll commit a SQLite database.
- Basic Memory has **no auth**. Bind to `127.0.0.1` and publish with Tailscale Serve (tailnet only). For phone/web clients, put it behind Cloudflare Tunnel + Access, never a port forward.

## Git backups
- **One repo for both projects.** Put the git root at the parent folder (`/srv/basic-memory/` with `main/` and `agents/`), not inside `main/`; otherwise the scratch project has no backup. Moving the root later is one commit of renames.
- **Run git as the vault owner**, not root, or git refuses with "dubious ownership".
- Before changing a repo layout, grep systemd units, `/usr/local/bin` and `/opt` for the old path (static site generators and sync tools often read the folder directly, which is fine; anything that runs git there isn't).

## Claude Code (headless)
- Permission rules for file writes must be `Edit(path)`; `Write(path)` rules are ignored for file permission checks.
- Read-only tools (Read/Glob/Grep) are allowed by default. To keep a headless agent away from its own credentials, **deny** reads of `/etc`, `/home`, `/proc`, `/opt`, and keep tokens in root-owned files the wrapper reads after the model exits.
- A checkout folder may contain a `CLAUDE.md` meant for humans (e.g. "commit and push"). Tell the job to ignore it, and don't give it a shell anyway.
- `claude setup-token` prints the long-lived token masked; copying it from the terminal copies the dots. For a service user, log in once interactively (`sudo -u <user> -i claude` → login → `/exit`).

## GitHub tokens
- On a fine-grained token, `GET /repos/{owner}/{repo}` → `permissions.push` reflects **your** account's rights, not the token's. Verify with a real push and PR.
- PR creation needs **Pull requests: Read and write** in *Repository* permissions. The API's `X-Accepted-GitHub-Permissions` response header tells you exactly what's missing. Check the token's page after saving: it must say "Read and Write access to … pull requests".

## Agents and prompts
- **Agents must be able to save what you tell them.** We first made `main` read-only for non-Claude agents (proposals only, approved via PR). In practice the owner wanted "remember this" to work from any chat or agent, so all owned agents write `main`, with no delete/move tools, git as undo, and the nightly job reviewing their edits. Keep read-only for agents you don't run.
- Hermes SOULs that are root-owned and `chattr +i` can't be edited even by root until you `chattr -i`. Patch in place and relock; never `chown` them to the agent.
- Name the exact MCP tool when asking an agent to use one; vague asks get answered from its own memory instead.
