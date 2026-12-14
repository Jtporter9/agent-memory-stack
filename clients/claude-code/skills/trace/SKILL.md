---
name: trace
description: Write this session's trace to Basic Memory (project agents, sessions/claude-code/) for the nightly Acclimatize memory job. Use on /trace, "write the session trace", or when a task that did real work is finished.
---

# Session trace

Write one short trace of this session to Basic Memory so Acclimatize (the nightly memory job) can learn from it.

1. Skip if the session did no real work (only chat or lookups). Say so in one line.
2. Read the template: `bm_read` `sessions/README.md` in project `agents`.
3. Write `sessions/claude-code/<YYYY-MM-DD> <short slug>.md` in project `agents` with `bm_write`:
   - frontmatter `type: session`, `agent: claude-code`, `engine: claude-code / <model id>`, `session: claude-code-<YYYY-MM-DD>-<slug>`, `outcome: success|partial|failed`, `updated_by: claude`
   - Goal (one line); What worked (`[lesson]`); What failed (`[issue]`: tool or command, error, workaround); Facts learned (`[fact]` with `source:` and date, only things worth adding to `main`); Notes touched (`[[links]]` to notes that exist).
   - Under ~25 lines. No secrets, hostnames with credentials, tokens or keys.
4. If a trace for the same work already exists today, update it with `bm_edit` (read it first, pass `expected_checksum`) instead of making a second one.
5. Reply with the trace's path in one line.
