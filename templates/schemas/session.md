---
title: session
type: schema
entity: session
version: 1
schema:
  agent: string, which agent wrote the trace
  engine: string, runtime or model
  session: string, <agent>-<YYYY-MM-DD>-<slug>
  outcome(enum):
  - success
  - partial
  - failed
settings:
  validation: warn
tags:
- schema
- agents
---

# session

Schema for session traces in the `agents` project (`sessions/<agent>/<date> <slug>.md`). Input for the dream job. Template and rules: the sessions README.
