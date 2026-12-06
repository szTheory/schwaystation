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
  tokens: 4745
  tasks: 1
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
  - "Leave RETAIL-01 and COMPAT-04 pending until the private local trace and same-session acceptance are available."
requirements-completed: []
coverage:
  - id: bounded-runner-trace
    description: "The runner supports bounded BIOS-disc tracing and preserves frame, audio, exit-status, and existing EXE trace behavior."
    verification:
      - kind: integration
        ref: "cmake --preset ci && cmake --build --preset ci --target schwaystation-run schwaystation-test-trace-format && ctest --test-dir build/ci -R '^build[.]revision_matches_head$|^runner[.](disc[.]trace|trace[.]golden|usage[.]exe|exit_table)$|^fixtures[.]trace[.]' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
  - id: local-retail-diagnosis
    description: "The selected retail BIOS-disc trace has not identified a hardware seam or gameplay result."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "The bounded local trace was not run because this session exposed no authorized BIOS-disc runner binding; .env.local was not read."
        status: unknown
    human_judgment: true
    rationale: "The remaining diagnosis requires the owner's private BIOS/disc inputs through an approved local runner driver."
duration: 15min
completed: 2026-12-05
status: halted
plan_head_before: 0c76af09a2319301430e38eb9d52641deb18dd27
plan_head_after: 3f9ab9e959960f5cc733ceb46d2d8c7fae178dff
---

# Phase 19 Plan 14: Bounded BIOS-disc trace Summary

**The runner now traces explicitly bounded BIOS-disc runs without changing ordinary boot output; the private retail trace remains blocked on an available local driver.**

## Performance

- **Runtime/model:** Codex; the root model ID was not exposed. OpenGSD's adaptive Codex tier resolver now returns gpt-6-luna/xhigh for light and standard, and gpt-6.2-sol/high for heavy.
- **Duration:** About 15 minutes of resumed work; the original execution start was not retained.
- **Completed:** 2026-12-05.
- **Tasks:** 1 of 2 complete. Review and focused verification for Task 2 are complete; its local retail trace is not.
- **Files changed by this plan:** Five implementation/configuration files and the review and summary artifacts.

## Accomplishments

- Added the existing bounded trace API to BIOS-disc runner invocations that specify `--frames`, emitting one trace tail at the frame cap without treating the run as a mailbox hang.
- Added `runner.disc.trace` coverage for output parity, trace grammar and size, invalid combinations, successful mailbox completion, and the existing EXE fault-plus-hang behavior. Updated the runner guide to describe the option and its local-data handling.
- Updated the adaptive heavy-tier model to gpt-6.2-sol. Resolved light and standard tiers to gpt-6-luna at xhigh, with heavy at high.
- Reviewed the runner change. The review caught and fixed a possible duplicate tail and clarified the BIOS-disc/`--bench` incompatibility.

## Task Commits

1. **OpenGSD profile correction** — `89f2d8f0` (`chore`); only the requested heavy-tier model line was committed. The existing `use_worktrees` edit was preserved unstaged.
2. **Task 1: Bounded BIOS-disc tracing** — `3f9ab9e9` (`fix`).

## Verification

- `LC_ALL=C sort -c tests/runner/inventory.txt && git diff --check && cmake --preset ci && ctest --test-dir build/ci -N -R '^runner[.]disc[.]trace$'` — exit 0; the new selector appeared exactly once, with its two fixture prerequisites.
- `cmake --build --preset ci --target schwaystation-run schwaystation-test-trace-format && ctest --test-dir build/ci -R '^build[.]revision_matches_head$|^runner[.](disc[.]trace|trace[.]golden|usage[.]exe|exit_table)$|^fixtures[.]trace[.]' --output-on-failure --no-tests=error && git diff --check` — exit 0; 17/17 selected checks passed on the committed runner.
- No hosted run applies to this local diagnostic slice. Broad CI remains in Plan 19-07.

## Local Retail Diagnosis

The owner-provided BIOS/disc trace was not run. This session has no approved local BIOS-disc runner binding or related environment variable, and project guidance says not to read `.env.local`. I did not launch or interact with RetroArch. No private input, raw trace, commercial output, or path was read or retained. The next specific missing signal is a safe way to invoke the runner with the owner's selected BIOS and disc while keeping raw output local.

RETAIL-01 and COMPAT-04 remain pending. The trace API regression proves only the runner diagnostic path; it does not establish boot progress, gameplay, or compatibility.

## TDD Gate Compliance

The interrupted working tree already contained both the new regression and implementation. No durable pre-change failure result was present, so this recovery did not reconstruct a red run or claim one. The focused post-review and post-commit checks passed.

## Issues Encountered

The local retail trace is halted until the approved private-input runner binding is available. The unrelated pre-existing worktree edits were preserved and left outside the Plan 19-14 commits.

## Next Phase Readiness

Resume the local BIOS-disc trace when its approved driver is available, then return to Plan 19-06's same-session retail acceptance. Plan 19-07 remains responsible for broad and hosted verification.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-05 (halted)*

## Self-Check: PASSED

- The committed runner, regression, inventory and guide pass the recorded focused checks.
- The adaptive tier mapping resolves to the requested models and efforts.
- The owner-specific trace remains explicitly halted, with no gameplay or compatibility claim made.
