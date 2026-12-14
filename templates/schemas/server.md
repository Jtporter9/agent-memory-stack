---
title: server
type: schema
entity: server
version: 1
schema:
  spec?(array): string, hardware or OS spec
  status?: string
  fact?(array): string
  decision?(array): string
  todo?(array): string
  hosts?(array): Service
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

# server

Physical or virtual machines in `homelab/`. Loose on purpose (all optional, warn only); see [[Agent Guide]].
