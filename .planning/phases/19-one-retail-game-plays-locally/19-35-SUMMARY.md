---
phase: 19-one-retail-game-plays-locally
plan: "35"
subsystem: diagnostic
tags: [pal, bios-boot, cpu, cdrom, bounded-observation]
requires: [19-34]
provides: [safe-post-rfe-record-classification]
affects: [19-06, 19-07, v3.0-audit]
tech-stack:
  added: []
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-35-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-35-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-35-VALIDATION.md
    - .planning/phases/19-one-retail-game-plays-locally/19-35-SUMMARY.md
  modified:
    - .planning/ROADMAP.md
    - .planning/STATE.md
key-decisions:
  - Correct the disposable output classifier and observer controls before spending one PAL run.
  - Treat uncomparable_window as no activity evidence and do not retry within this plan.
patterns-established:
  - Bind the exact reviewed scratch file set to preflight before local input lookup.
  - Keep raw runner streams and local asset identity out of retained artifacts.
requirements-completed: []
metrics:
  duration: About 45 minutes including bounded scratch fixes, independent review, offline preflight, one run, and cleanup.
  runner_duration_ms: 15245
  completed: 2026-12-06
  status: complete
actuals:
  tasks: 2
  commits: 0
plan_head_before: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
plan_head_after: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
runtime-model: Codex; exact model ID unavailable
---

# Phase 19 Plan 35: Bounded post-RFE output classification

## Outcome

Independent source/controller review, source-pinned warning-as-error builds, parser and process controls, real-bus controls, and the final reviewed preflight passed. One PAL full-boot runner invocation exited 0, was reaped without timeout, and returned the fixed status `uncomparable_window`. The stream contained no validated P34 activity vector. No activity or gameplay conclusion can be drawn from that status.

The bounded output parser accepted the runner's exact uncomparable marker. Earlier offline preflight attempts failed closed on two controller expectations; the archive location and C string marker were corrected in scratch, the changed controller was independently re-reviewed, and the final preflight file-set digest matched the review. No local input lookup occurred before that final review and preflight. The plan's one-run limit was honored.

## Findings

The observer's strict handoff/window requirements did not all hold, but the fixed uncomparable marker does not name the missing gate. The raw streams were discarded, and no retry is allowed under this plan. This is new evidence for a narrowly scoped gate-reason diagnostic, not evidence of an emulator defect. Do not change emulator behavior based on this run.

## Verification

- The line parser passed synthetic tests for unrelated stdout/stderr, exact marker handling, malformed and duplicate records, contradictions, candidate length boundaries, and output flooding.
- Observer and real-bus controls passed, including durable I_STAT-clear evidence through matched RFE, exact same-class successful read streaks, backward-edge semantics, real route dispatch, invalidators, and process cleanup.
- The offline CHD runner and controls built with warnings as errors. Source pin and tracked-tree comparisons passed.
- Independent review passed; the final preflight binding's file-set digest matched the reviewed file-set digest.
- The final local result was `uncomparable_window`; no activity vector was retained.
- The runner exited 0, did not time out, was reaped, and completed in 15,245 ms. Stderr was present: no.
- The exact scratch root is absent. No production source, public diagnostic, compatibility record, CI/CD configuration, or Docker resource was changed or created.
- The owner's prior RetroArch observation remains at the Sony startup logo. This headless plan does not establish gameplay, input response, picture motion, or audible output.

## Coverage

```yaml
coverage:
  - id: P35-parser
    description: Preserve one valid P34 record across unrelated output and classify bounded candidate lines.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Synthetic parser, output-flood, process-group, and final offline preflight checks passed.
        status: pass
    human_judgment: false
  - id: P35-activity-vector
    description: Produce a validated post-RFE activity vector for the 1,200-frame PAL window.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: One runner invocation returned uncomparable_window with no vector; the plan did not retry.
        status: fail
    human_judgment: false
  - id: P35-retail-gameplay
    description: Reach input-driven gameplay with visible motion and audible sound through RetroArch.
    requirement: RETAIL-01
    verification:
      - kind: e2e
        ref: The owner-provided RetroArch screen remains at the Sony startup logo; this headless run did not establish gameplay.
        status: fail
    human_judgment: true
  - id: P35-compatibility
    description: Establish the exact-title compatibility predicates required by COMPAT-04.
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: No validated activity vector or gameplay evidence was produced; compatibility remains unknown.
        status: unknown
    human_judgment: false
  - id: P35-cleanup
    description: Reap the runner and remove all task-owned scratch resources.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Controller reported reaped=yes; the exact task root is absent.
        status: pass
    human_judgment: false
```

```yaml
commits: 0
requirements-completed: []
controller_status: uncomparable_window
runner_exit: 0
timed_out: false
reaped: true
duration_ms: 15245
scratch_removed: true
```
