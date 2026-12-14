---
title: service
type: schema
entity: service
version: 1
schema:
  spec?(array): string, image, version, port, config value
  status?: string
  fact?(array): string
  decision?(array): string
  todo?(array): string
  runs_on?: Server
  depends_on?(array): Service
  part_of?: Project
  updated_by?: string, agent that last touched it (Agent Guide rule 5)
  session?: string, <agent>-<YYYY-MM-DD>-<slug> (rule 14)
  last_verified?: string, ISO date a fact was last checked (rule 15); stale after
    90 days
settings:
  validation: warn
tags:
- schema
---

# service

Software running somewhere, in `services/`. Loose on purpose (all optional, warn only); see [[Agent Guide]].
