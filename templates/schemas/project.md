---
title: project
type: schema
entity: project
version: 1
schema:
  status?: string
  decision?(array): string
  fact?(array): string
  constraint?(array): string
  todo?(array): string
  part_of?: Project
  relates_to?(array): Note
  updated_by?: string, agent that last touched it (Agent Guide rule 5)
  session?: string, <agent>-<YYYY-MM-DD>-<slug> (rule 14)
  last_verified?: string, ISO date a fact was last checked (rule 15); stale after
    90 days
settings:
  validation: warn
tags:
- schema
---

# project

Ongoing efforts with a goal, in `projects/`. Per rule 12, keep `[status]`, `[decision]`, `[constraint]`, `[fact]` and open `[todo]` here; dated logs go in `agents/logs/`. Loose on purpose (all optional, warn only); see [[Agent Guide]].
