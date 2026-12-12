---
gsd_state_version: "1.0"
milestone: v4.0
milestone_name: States and movies
status: planning
last_updated: "2026-12-11T00:00:00.000Z"
last_activity: 2026-12-11
progress:
  total_phases: 4
  completed_phases: 0
  total_plans: 0
  completed_plans: 0
  percent: 0
---

# Project State

## Resume here (fresh context)

**v4.0 “States and movies” is defined and ready for Phase 20 planning.** The roadmap maps all 16 v4.0
requirements to four phases: the deterministic save state format and visitor (20), the host integrations for
serialization, rewind, run-ahead and Playstead continuation (21), the own movie format and runner display (22),
and BK2/PJM import (23). Phase 20 is the foundation: its fixed-size state and public visitor gate every later
phase.

Runtime/model for this step: Claude Code / `@preset/ivs-flash-sail`.

Next: `/gsd-plan-phase 20` after the roadmap is approved. Phase 20 must land the CMake skeleton and
per-directory test inventories in plan 1, and it ends in one automated release.

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-11)

**Core value:** PlayStation games behave as they do on the console, identically on every platform, from a small MIT-licensed C library that any host can embed.
**Current focus:** Phase 20 — Deterministic save state format and visitor

## Current Position

Phase: 20 of 23 (Deterministic save state format and visitor)
Plan: — of TBD
Status: Ready to plan
Last activity: 2026-12-11 — Roadmap created for milestone v4.0

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Velocity:**
- Total plans completed: 0 in this milestone
- Average duration: —
- Total execution time: —

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 20. Deterministic save state format and visitor | 0 | TBD | — |
| 21. Hosts save, rewind and continue | 0 | TBD | — |
| 22. Movies record, replay and runner display | 0 | TBD | — |
| 23. BK2 and PJM import | 0 | TBD | — |

**Recent Trend:** — (new milestone)

*Updated after each plan completion*

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table. Recent decisions affecting current work:

- v4.0: One fixed-size integer-only state under 4 MiB, validated in full before apply, with cards outside by default and `WITH_CARDS` for TAS.
- v4.0: libretro serialization, rewind and run-ahead, movies and Playstead continuation all consume the same state walk and behaviour revision.
- v4.0: BK2 and PJM are imports; the own text movie format is native. No speed-changing option enters the hashed path.

### Pending Todos

None yet.

### Blockers/Concerns

- Phase 20 must freeze the state format and behaviour revision before Phase 21 can stage the `.info` `deterministic` claim; reordering those phases would invalidate the claim evidence.
- The hosted producer must record the measured state size in `quality.json` (STATE-06); a local measurement alone cannot satisfy it.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| *(none)* | | | | |

## Session Continuity

Last session: 2026-12-11 — Roadmap creation for v4.0
Stopped at: ROADMAP.md, STATE.md and REQUIREMENTS.md traceability written; awaiting roadmap approval
Resume file: None
