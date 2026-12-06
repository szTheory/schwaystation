---
phase: 19-one-retail-game-plays-locally
plan: "14"
subsystem: runner
tags: [ps1, bios-disc, runner, trace, diagnostics]
requires:
  - phase: 19-13
    provides: "ReadTOC behavior for the bounded BIOS-backed boot path"
provides:
  - "Frame-bounded BIOS-disc tracing through the existing runner trace formatter"
  - "A regression proving bounded trace output preserves frame and audio results"
affects: [19-06, 19-07, runner, compatibility]
actuals:
  tokens: 6270
  tasks: 2
  commits: 2
tech-stack:
  added: []
  patterns:
    - "Use the existing trace API only for explicitly frame-bounded BIOS-disc runs."
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-14-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-14-SUMMARY.md
  modified:
    - .planning/config.json
    - runner/main.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
    - docs/runner.md
key-decisions:
  - "BIOS-disc tracing requires an explicit frame cap and uses SCHWAY_RUN_TRACE without changing ordinary BIOS or EXE stop behavior."
  - "The local bounded diagnosis did not justify a source repair; RETAIL-01 remains pending and COMPAT-04 remains unknown."
requirements-completed: []
coverage:
  - id: bounded-runner-trace
    description: "The runner supports bounded BIOS-disc tracing and preserves frame, audio, exit-status, and existing EXE trace behavior."
    verification:
      - kind: integration
        ref: "cmake --build --preset ci --target schwaystation-run schwaystation-test-trace-format && ctest --test-dir build/ci -R '^runner[.](disc[.]trace|trace[.]golden|usage[.]exe|exit_table)$|^fixtures[.]trace[.]' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
  - id: local-retail-diagnosis
    description: "The bounded local diagnostic completed but did not establish a reproducible source seam or retail gameplay."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-authorized local BIOS/disc run at an explicit 1200-frame cap; raw output and task temporary files removed"
        status: pass
    human_judgment: false
  - id: retail-session-acceptance
    description: "Owner screenshot still shows the Sony startup logo; no gameplay progression was reported."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner screenshot and same-session report, 2026-12-05; no capture retained"
        status: fail
    human_judgment: true
    rationale: "Actual interactive gameplay, input response, picture progression, and sound are same-session user-visible predicates."
duration: 25min
completed: 2026-12-06
status: complete
plan_head_before: 0c76af09a2319301430e38eb9d52641deb18dd27
plan_head_after: 3f9ab9e959960f5cc733ceb46d2d8c7fae178dff
---

# Phase 19 Plan 14: Bounded BIOS-disc trace Summary

**The runner now traces explicitly bounded BIOS-disc runs; the local diagnostic completed without establishing the cause of the retail logo stall.**

## Accomplishments

- Added BIOS-disc tracing to the maintained runner only when the caller supplies `--frames`; it emits one bounded tail at the cap without changing normal BIOS or executable trace behavior.
- Added `runner.disc.trace` coverage for bounded output, trace grammar and size, invalid option combinations, mailbox controls, and frame/audio parity. Updated the runner guide.
- Aligned the OpenGSD adaptive Codex tiers: light and standard resolve to gpt-6-luna/xhigh, and heavy resolves to gpt-6.2-sol/high.
- Re-reviewed the implementation after fixing the review findings. The review found no remaining issues.
- Ran the owner-authorized local BIOS/disc diagnostic with the PAL profile and a 1,200-frame cap. It did not produce an owned reproduction or enough history to identify a subsystem cause. Raw output, temporary analysis and child processes were removed. No commercial trace or private path was retained.

## Focused Checks

- `LC_ALL=C sort -c tests/runner/inventory.txt && git diff --check` — exit 0.
- `cmake --preset ci` — exit 0.
- `ctest --test-dir build/ci -N -R '^runner[.]disc[.]trace$'` — exit 0; the new selector was present once with its two prerequisites.
- `cmake --build --preset ci --target schwaystation-run schwaystation-test-trace-format schwaystation-fixtures` — exit 0.
- `ctest --test-dir build/ci -R '^runner[.](disc[.]trace|trace[.]golden|usage[.]exe|exit_table)$|^fixtures[.]trace[.]' --output-on-failure --no-tests=error` — exit 0; 16/16 selected tests passed in 0.65 seconds.
- Independent code review: two findings fixed; the final read-only review passed before the focused checks.
- No hosted CI or Docker run applied to this local diagnostic slice. No task process or temporary output remains.

## Outcome and limits

The new path is ready for bounded local diagnostics and is covered by authored/public fixture tests. The local retail attempt remains a failed acceptance: the owner reports a stationary Sony logo and audible intro, with no gameplay, input-driven change or picture progression. The bounded diagnostic did not justify a core repair. `RETAIL-01` remains pending and `COMPAT-04` remains unknown; Plan 19-07 remains gated on actual gameplay acceptance.

The screenshot is sufficient to document the current visible state; no further capture is needed. Next, use an owned BIOS-disc reproduction to test the newly implemented ReadTOC sequence in the authored guest boot path before selecting any source repair. Do not infer that this OpenBIOS-based test reproduces the Sony BIOS logo loop.

## Task commits

1. OpenGSD adaptive model-tier correction — `89f2d8f0`.
2. Bounded BIOS-disc tracing and regression — `3f9ab9e9`.

The Phase 19-14 review and summary are bookkeeping for these implementation commits. The unrelated pre-existing working-tree edits were left untouched.

## Self-Check: PASSED

- The runner regression and trace-format checks passed, and the local diagnostic output was removed.
- The profile resolver matches the requested model and effort for all three adaptive tiers.
- No gameplay pass or compatibility claim is recorded without the required same-session evidence.
