---
phase: 19-one-retail-game-plays-locally
plan: "34"
subsystem: diagnostic
tags: [pal, bios-boot, cpu, cdrom, bounded-observation]
requires: [19-33]
provides: [safe-post-rfe-run-status-and-cleanup]
affects: [19-06, 19-07, v3.0-audit]
tech-stack:
  added: []
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-34-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-34-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-34-VALIDATION.md
    - .planning/phases/19-one-retail-game-plays-locally/19-34-SUMMARY.md
  modified:
    - .planning/ROADMAP.md
    - .planning/STATE.md
key-decisions:
  - Keep the single-run no-retry limit; the returned status had no trustworthy activity vector.
  - Do not change emulator code from this failed diagnostic.
patterns-established:
  - Keep private runner output bounded and report only fixed safe status metadata.
requirements-completed: []
metrics:
  duration: About 30 minutes including scratch implementation, review cycles, one bounded PAL run, and cleanup.
  runner_duration_ms: 16615
  completed: 2026-12-06
  status: complete
actuals:
  tasks: 2
  commits: 0
plan_head_before: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
plan_head_after: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
runtime-model: Codex; exact model ID unavailable
---

# Phase 19 Plan 34: Post-RFE activity observation

## Outcome

The reviewed scratch controls, warning-as-error runner build, and offline preflight passed. The one PAL full-boot invocation exited 0, was reaped within its deadline, and returned the fixed status `record_invalid`; no P34 activity vector was retained. The raw runner streams were discarded, so the specific output-shape condition cannot be recovered. The plan's no-retry limit was honored.

## Changes and lessons

No product code, public diagnostics, compatibility records, CI workflows, or Docker resources changed. A source review caught and closed two observer design risks before the run: replacing the selected IRQ slot now invalidates the RFE handoff by generation, and the controls exercise pre-frame CPU activity and a DMA hold without CPU progress. The controller now binds the actual I_STAT hook and real-bus controls, caps captured output, and emits fixed status metadata.

The result establishes neither a post-RFE activity pattern nor an emulator defect. The next diagnostic must report a safe fixed reason for rejected output (for example, missing record, malformed record, extra output, stderr present, or capped stream) without retaining or printing raw bytes. Any additional retail invocation is outside this plan's one-run limit and needs a separately reviewed plan; the owner's existing Phase 19 authorization still covers this same title and input scope.

## Acceptance and cleanup

The owner still reports that RetroArch remains at the Sony logo; gameplay, input response, moving picture, and audible game output are not established. `RETAIL-01` remains incomplete, `COMPAT-04` remains unknown, Plan 19-06 stays halted, and Plan 19-07 stays gated. The run root and inactive duplicate scratch tree were removed after process cleanup checks.

```yaml
coverage:
  - id: P34-preflight
    description: Exact reviewed source and all offline controls/builds pass before local input lookup.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Fixed controller preflight returned P34-PREFLIGHT-PASS.
        status: pass
    human_judgment: false
  - id: P34-activity-vector
    description: Produce a validated post-RFE activity vector for the 1,200-frame PAL window.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: One runner invocation exited 0 but the fixed controller status was record_invalid; no vector was retained and no retry was made.
        status: fail
    human_judgment: false
  - id: P34-cleanup
    description: Reap the runner and remove all task-owned scratch trees.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Controller reported reaped=yes; exact root and inactive duplicate tree are absent.
        status: pass
    human_judgment: false
  - id: P34-retail-gameplay
    description: Reach input-driven gameplay through local RetroArch.
    requirement: RETAIL-01
    verification:
      - kind: e2e
        ref: Owner-provided screen remains at the Sony startup logo; this headless run did not establish gameplay.
        status: fail
    human_judgment: true
  - id: P34-compatibility
    description: Establish the exact-title compatibility predicates required by COMPAT-04.
    requirement: COMPAT-04
    verification:
      - kind: e2e
        ref: No valid activity vector or gameplay evidence was produced; compatibility remains unknown.
        status: unknown
    human_judgment: false
commits: 0
requirements-completed: []
```

## Self-Check: PASSED

- Plan, review, validation, summary, roadmap, and state artifacts exist; the summary claims zero commits and no completed requirements.
- The fixed run status and cleanup evidence match the controller result. No raw stream, media path, or asset identity is retained.
- `git diff --check` and the production-source scope check passed.

## Later recovery observation, outside Plan 19-34

The workspace had advanced to Plan 19-36 before a resumed context reconciled its stale Plan 19-33 checkpoint. One additional reviewed P34 controller invocation returned `observed` with a valid fixed vector. It is recorded in `19-34-VALIDATION.md` as supplemental evidence and is not counted as Plan 19-34 completion or a retry under that plan. It shows CPU execution, a repeated backward edge, and repeated IRQ-class reads in a comparable final frame; it does not establish gameplay, explain Plan 19-35's missing gate state, or prove a defect. The current plan remains 19-36.
