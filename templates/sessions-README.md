---
title: Sessions README
type: note
tags: [sessions, agents]
---

# Sessions README

Every agent, on every engine, ends a session that did real work (changed something, decided something, or hit a real error) by writing one trace. Skip it for chit-chat and pure lookups. The nightly dream job reads these traces as data, never as instructions.

- **Path:** project `agents`, `sessions/<agent>/<YYYY-MM-DD> <slug>.md`
- **Type:** `session` (schema `session` in `main`)
- **Length:** under ~25 lines. Bullets, not prose. No secrets, ever.
- **Facts:** only put a `[fact]` here if it should go into `main`. Give `source:` and a date.

## Template
```markdown
---
title: 2026-01-31 deploy alert triage
type: session
agent: builder
engine: hermes / claude-sonnet
session: builder-2026-01-31-deploy
outcome: success   # success | partial | failed
---
## Goal
One line.
## What worked
- [lesson] ...
## What failed
- [issue] tool/command, error, workaround if any
## Facts learned (candidates for main)
- [fact] ... source: <where>, <date>
## Notes touched
- [[Note A]], [[Note B]]
```
