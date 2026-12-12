---
gsd_state_version: "1.0"
milestone: v4.0
milestone_name: States and movies
current_phase: 20
current_phase_name: Deterministic save state format and visitor
status: planning
stopped_at: ROADMAP.md, STATE.md and REQUIREMENTS.md traceability written; awaiting roadmap approval
last_updated: "2026-12-12T04:59:51.557Z"
last_activity: 2026-12-11
last_activity_desc: Phase 20 plan set written (5 sequential plans)
state_head: "0bd8211101ad4cfed5e32010a4dbb4004f589e29"
progress:
  total_phases: 4
  completed_phases: 0
  total_plans: 5
  completed_plans: 0
  percent: 0
---

# Project State

## Resume here (fresh context)

**Phase 20 context is gathered and ready for planning.** The discuss step confirmed that a six-pass state walk,
public visitor, disc-identity matching, profile carry and hosted `state.bytes` producer already ship; Phase 20
is a delta: a 24-byte header with a distinct behaviour revision and format 22, a size-tagged `schway_state_options`
with a `_with` family, a cards-included mode for the two primary cards, a disc-mismatch override, full visitor
coverage of the header, and a per-frame fork test. Decisions are in
`.planning/phases/20-deterministic-save-state-format-and-visitor/20-CONTEXT.md`.

Runtime/model for this step: Claude Code / `@preset/ivs-flash-sticky`.

Next: `/gsd-plan-phase 20`. Plan 1 must land the CMake skeleton and the per-directory test inventories; the
phase ends in one automated release.

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-11)

**Core value:** PlayStation games behave as they do on the console, identically on every platform, from a small MIT-licensed C library that any host can embed.
**Current focus:** Phase 20 — Deterministic save state format and visitor

## Current Position

Phase: 20 (Deterministic save state format and visitor) — READY TO EXECUTE
Plan: 0 of 5
Status: Plans ready — ready to execute
Last activity: 2026-12-11 — Phase 20 plan set written (5 sequential plans)

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Velocity:**
- Total plans completed: 0 in this milestone
- Average duration: —
- Total execution time: —

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 20. Deterministic save state format and visitor | 5 | TBD | — |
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
