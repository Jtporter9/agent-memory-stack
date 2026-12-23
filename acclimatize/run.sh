#!/bin/bash
# Acclimatize: nightly/weekly memory consolidation (Memory Dreaming Upgrade Phase 4).
# Claude edits a vault checkout (main/ only) and writes agents notes via MCP; this script
# does all git work: it refuses deletions, changes outside main/ and guarded paths, runs
# gitleaks, pushes dream/<date>-<mode> and opens a PR (merged automatically if AUTO_MERGE=1).
# Never touches the live vault.
# Tokens: /etc/acclimatize/{claude-token,github-token} (root:acclimatize 640); Claude is denied reads there.
# Usage: run.sh nightly|weekly [--dry-run] [--since YYYY-MM-DD]
set -uo pipefail
MODE=${1:-nightly}; shift || true
DRY=""; SINCE_ARG=""
while [ $# -gt 0 ]; do case $1 in --dry-run) DRY=1;; --since) SINCE_ARG=$2; shift;; esac; shift; done
APP=/opt/acclimatize
BASE=/srv/acclimatize
VAULT=$BASE/vault
STATE=$BASE/state
REPO="<gh-owner>/<vault-repo>"   # EDIT ME
export PATH=/home/acclimatize/.local/bin:/usr/local/bin:/usr/bin:/bin
mkdir -p "$STATE/logs"
NTFY="https://<memory-host>.<tailnet>.ts.net:10000/basic-memory"   # EDIT ME, or "" to turn pings off
notify() { # title tags click message
  [ -n "$NTFY" ] || return 0
  curl -s -m 15 -H "Title: $1" -H "Tags: $2" ${3:+-H "Click: $3"} -d "$4" "$NTFY" >/dev/null 2>&1 || true; }

DATE=$(date +%F)
LOG=$STATE/logs/$DATE-$MODE.log
exec > >(tee -a "$LOG") 2>&1
echo "== acclimatize $MODE $(date -Is)"

case $MODE in
  nightly) if [ -z "$SINCE_ARG" ] && [ "$(date +%u)" = 7 ]; then echo "Sunday: the weekly pass runs instead"; exit 0; fi
           MODEL=sonnet; DEFAULT_SINCE="1 day ago"; TURNS=60 ;;
  weekly)  MODEL=opus;   DEFAULT_SINCE="7 days ago"; TURNS=120 ;;
  *) echo "usage: run.sh nightly|weekly"; exit 2 ;;
esac
SINCE=${SINCE_ARG:-$(cat "$STATE/last-$MODE" 2>/dev/null || date -d "$DEFAULT_SINCE" +%F)}

exec 9>"$STATE/lock"; flock -n 9 || { echo "another run is active"; exit 0; }

cd "$VAULT" || exit 1
BRANCH="dream/$DATE-$MODE"
GH_TOKEN=$(cat /etc/acclimatize/github-token) git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1 && BRANCH="$BRANCH-$(date +%H%M)"
GH_TOKEN=$(cat /etc/acclimatize/github-token) git fetch -q origin main && git checkout -q -B "$BRANCH" origin/main && git clean -qfd \
  || { echo "git setup failed"; exit 1; }

# Agent edits to main since the last run (snapshot commit bodies list file + updated_by).
EDITS=$(git log origin/main --since="$SINCE 00:00" --format='%n# %h %ad %s%n%b' --date=format:'%F %H:%M' -- main/ \
        | grep -E '^(# |[AMDR] main/)' | grep -v 'updated_by: claude)$' | head -150)
HEADER="## Run header
- mode: $MODE
- date: $DATE
- since: $SINCE
- session id: acclimatize-$DATE-$MODE

## Edits to main since $SINCE (from git; the owner's and claude's own edits left out)
${EDITS:-none}"

# Sign-in: Claude Code login stored in /home/acclimatize/.claude (Claude is denied reads there).
# Optional override: a long-lived token in /etc/acclimatize/claude-token.
[ -s /etc/acclimatize/claude-token ] && export CLAUDE_CODE_OAUTH_TOKEN=$(cat /etc/acclimatize/claude-token)
export HOME=/home/acclimatize
claude -p "$(cat "$APP/prompt.md")

$HEADER" \
    --model "$MODEL" --max-turns "$TURNS" \
    --settings "$APP/settings.json" --mcp-config "$APP/mcp.json" --strict-mcp-config \
    --output-format text
rc=$?
[ $rc -eq 0 ] || { echo "claude run failed (rc=$rc)"; notify "Acclimatize $MODE failed" warning "" "Claude run failed (rc=$rc). Log: $LOG"; exit 1; }

# ---- guard rails on what Claude changed in the checkout ----
PR_FILE=.acclimatize-pr.md
PR_TEXT=""; [ -f "$PR_FILE" ] && { PR_TEXT=$(cat "$PR_FILE"); rm -f "$PR_FILE"; }
git add -A
if git diff --cached --quiet; then
  echo "no main changes this run"; echo "$DATE" > "$STATE/last-$MODE"
  notify "Dream done: no PR tonight" crescent_moon "" "Acclimatize $MODE finished with no changes to main. Report: dreams/$DATE Dream Report.md (agents)."; exit 0
fi
bad=$(git diff --cached --name-only | grep -v '^main/' || true)
dels=$(git diff --cached --name-only --diff-filter=D || true)
guarded=$(git diff --cached --name-only | grep -E '^main/(AGENTS\.md|schemas/|profile/|health/|finance/|people/)' || true)
if [ -n "$bad$dels$guarded" ]; then
  echo "REFUSED: outside main/: [$bad] deletions: [$dels] guarded: [$guarded]"; git reset -q --hard
  notify "Acclimatize $MODE refused its own changes" warning "" "It tried to delete or touch protected files; nothing was pushed. Log: $LOG"; exit 1
fi
if ! gitleaks protect --staged --redact --no-banner >/dev/null 2>&1; then
  echo "REFUSED: gitleaks found a possible secret; nothing pushed"; git reset -q --hard
  notify "Acclimatize $MODE blocked: possible secret" warning "" "Secret scan stopped the PR; nothing was pushed. Log: $LOG"; exit 1
fi

TITLE=$(printf '%s\n' "$PR_TEXT" | head -1); [ -n "$TITLE" ] || TITLE="Acclimatize $MODE $DATE"
BODY=$(printf '%s\n' "$PR_TEXT" | tail -n +3)
git -c user.name="Acclimatize" -c user.email="acclimatize@localhost" commit -q -m "Acclimatize $MODE $DATE: $TITLE"
git show --stat --format= HEAD | tail -20
if [ -n "$DRY" ]; then echo "dry run: not pushing (branch $BRANCH kept locally)"; exit 0; fi

export GH_TOKEN; GH_TOKEN=$(cat /etc/acclimatize/github-token)
git push -q origin "$BRANCH" || { echo "push failed"; notify "Acclimatize $MODE push failed" warning "" "Log: $LOG"; exit 1; }
URL=$(gh pr create -R "$REPO" --base main --head "$BRANCH" --title "$TITLE" --body "$BODY

Dream report: \`dreams/$DATE Dream Report.md\` in the agents project. Merge to apply; the memory server pulls within 15 minutes.")
echo "PR: $URL"

# Optional auto-merge: set AUTO_MERGE=1 to merge the PR once the guard rails above have passed.
# If GitHub can't merge cleanly (main moved during the run), the PR is left open.
AUTO_MERGE=${AUTO_MERGE:-0}
if [ "$AUTO_MERGE" = 1 ]; then
  state=UNKNOWN
  for _ in 1 2 3 4 5 6; do
    state=$(gh pr view "$URL" -R "$REPO" --json mergeable -q .mergeable 2>/dev/null || echo UNKNOWN)
    [ "$state" != UNKNOWN ] && break; sleep 5
  done
  if [ "$state" = MERGEABLE ] && gh pr merge "$URL" -R "$REPO" --merge --delete-branch; then
    notify "Dream merged" mountain "$URL" "$TITLE. Live within 15 minutes. See Needs the owner in the dream report."
  else
    notify "Dream PR needs a merge" warning "$URL" "$TITLE: couldn't auto-merge (mergeable=$state)."
  fi
else
  notify "Dream PR ready" mountain "$URL" "$TITLE (tap to review and merge)"
fi
echo "$DATE" > "$STATE/last-$MODE"
