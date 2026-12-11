---
phase: 19-one-retail-game-plays-locally
plan: "33"
subsystem: testing
tags: [headless-runner, local-diagnostic, process-cleanup]
requires:
  - phase: 19-one-retail-game-plays-locally
    provides: The Plan 19-32 post-RFE boundary and source pin.
provides:
  - A validated fixed observation for the post-SetLoc IRQ/RFE comparability window.
  - Sanitized evidence that the window stayed clear through the 1,200-frame PAL cap.
affects: [RETAIL-01, COMPAT-04, phase-19]
tech-stack:
  added: []
  patterns: [scratch-only observer, fixed safe record, bounded process cleanup]
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-33-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-33-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-33-VALIDATION.md
    - .planning/phases/19-one-retail-game-plays-locally/19-33-SUMMARY.md
  modified: []
key-decisions:
  - Preserve the single comparable observation; do not repeat the unchanged retail runner invocation.
  - Use the no-post-RFE-read result to scope the next diagnosis after the matched SetLoc handoff.
  - Leave RETAIL-01 incomplete and COMPAT-04 unknown; this runner probe is not RetroArch gameplay acceptance.
metrics:
  duration: About 8 seconds for the combined elevated preflight and one-run tool call; runner-only duration was not reported by the fixed controller.
  completed: 2026-12-06
  status: complete
actuals:
  tasks: 2
  commits: 0
plan_head_before: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
plan_head_after: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
runtime-model: Codex; exact model ID unavailable
commits: 0
requirements-completed: []
coverage:
  - id: P33-preflight
    description: The exact reviewed source, controls, offline build, routes, and cleanup gates passed before local input lookup.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Reviewed controller --preflight-only; exit 0 and fixed preflight pass.
        status: pass
    human_judgment: false
  - id: P33-comparable-window
    description: Produce a valid handoff-to-frame-1200 record with all comparability flags independently checked.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: One PAL full-boot controller run; status observed, runner exit 0, all nine fields valid, cap and both frame-1200 boundaries yes.
        status: pass
    human_judgment: false
  - id: P33-post-RFE-activity
    description: Measure same-tag re-entry and the mapped guest CD-ROM read, command, reset, and lid invalidators through the cap.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: The fixed P33 vector recorded all five post-RFE event flags no through frame 1200.
        status: pass
    human_judgment: false
  - id: P33-cleanup
    description: Reap the bounded runner and remove the exact task-owned scratch tree and generic links.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Controller reported the child group reaped; elevated runner-process check returned zero; exact root and dangling-link checks passed.
        status: pass
    human_judgment: false
  - id: P33-retail-gameplay
    description: Reach input-driven gameplay in the owner-selected title through local RetroArch.
    requirement: RETAIL-01
    verification:
      - kind: e2e
        ref: Owner-provided RetroArch screenshot remains at the Sony startup logo; the headless runner did not establish gameplay.
        status: fail
    human_judgment: true
  - id: P33-compatibility
    description: Establish the compatibility predicates required by COMPAT-04.
    requirement: COMPAT-04
    verification:
      - kind: e2e
        ref: No gameplay or same-session RetroArch result was produced; compatibility remains unknown.
        status: unknown
    human_judgment: false
---

# Phase 19 Plan 33: Post-SetLoc comparability diagnostic Summary

**The single PAL run passed the CPU IRQ/RFE handoff and 1,200-frame comparability window, but issued no further mapped CD-ROM reads or commands and did not reach gameplay.**

## Accomplishments

- Independent plan and scratch reviews passed. The source-pinned diagnostic stayed in a private scratch copy; the project source, index, and worktree still match the pinned `src/` and `runner/` trees.
- The offline warning-as-error build, authored observer controls, strict parser, CHD routing controls, process-group lifecycle controls, source-pin/HEAD drift check, partial-link cleanup control, and exact review binding passed.
- The elevated preflight passed before any local-input lookup. Exactly one PAL full-boot run then returned `observed`, exited 0, and completed all 1,200 frames. It recorded the terminal ReadTOC/selected-tag IRQ handoff, actual I_STAT clear, and matched RFE; no same-tag IRQ re-entry or post-RFE CD-ROM read, command write, reset, or lid invalidation occurred.
- The controller reaped the run process group. An elevated process check found no headless runner process; generic links and the exact scratch tree were removed and verified absent.
- No raw output, media bytes, private paths, BIOS/disc identities, or captures were retained. CI, Docker, and hosted actions were not used.

## Interpretation and Next Evidence

The run establishes a clean handoff into the BIOS exception return and a full frame interval without further mapped CPU CD-ROM data reads or command writes. The owner's screen still shows the Sony logo, so this is not gameplay acceptance. The observation does not establish whether guest execution is polling a memory value, looping at another point, or blocked by a different modeled device; it proves no source defect. The next plan should inspect the first post-RFE execution point or wait state with a narrow, non-sensitive predicate, reusing this result rather than repeating the same run.

## Acceptance Status

- RETAIL-01 remains incomplete; Plan 19-06 remains halted.
- COMPAT-04 remains unknown; Plan 19-07 remains gated.
- Requirements completed: none.
- Commits: 0; planning artifacts remain unstaged.

## Self-Check: PASSED
