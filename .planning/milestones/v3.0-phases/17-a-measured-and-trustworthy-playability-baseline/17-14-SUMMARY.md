---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "14"
subsystem: testing
tags:
  - BE32
  - CTest
  - JUnit
  - quality-controls
dependency-graph:
  requires:
    - 17-13
  provides:
    - Current graph proof for the BE32 692/1/1 selector partition
    - Lossless merged-report proof through the existing checker
    - Measured counted-tree headroom for Plan 17-15
  affects:
    - TUNE-10
    - TODO-052
tech-stack:
  added: []
  patterns:
    - Inventory-backed CTest selector proof
    - Equality-checked disposable JUnit transport
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-14-SUMMARY.md
  modified:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BE32-REVIEW.md
    - tests/cmake/quality_controls.cmake
decisions:
  - Use the ci graph for names, labels and selectors because PPC GCC and QEMU are unavailable locally.
  - Retain only the tested compare-helper fold, which gives four counted lines of actual headroom.
  - Keep TUNE-10 and TODO-052 open; Plan 17-15 was not attempted with four lines available.
metrics:
  duration: 15m
  completed: 2026-11-30
  status: complete
  commits: 2
  plan_head_before: 6d08785563bd24c36df7fb68880f324ae1b447fc
  plan_head_after: 7f9fdc3e3574d296ca9d0075cf19cc141295730c
actuals:
  tokens: 2517
  tasks: 2
  commits: 2
requirements-completed: []
coverage:
  - id: be32-selector-partition
    description: The CI graph and selected inventories prove the disjoint 694-name 692/1/1 partition; PPC execution remains hosted-only.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: cmake --preset ci plus disposable selector and sorted-inventory proof
      status: pass
    human_judgment: false
  - id: merged-junit-transport
    description: Three intact suites merge losslessly; the existing checker accepts the union and rejects duplicate-host and missing-movie reports.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: Disposable XML recursive-equality probe and tests/cmake/check_junit.cmake
      status: pass
    human_judgment: false
  - id: measured-budget-headroom
    description: Existing controls pass with the measured compare fold; the counted tree is 4690 lines under the unchanged 4694 cap.
    requirement: TUNE-10
    verification:
      kind: unit
      ref: Full quality_controls.cmake and line_budget.cmake on tested source commit 7f9fdc3e
      status: pass
    human_judgment: false
---

# Phase 17 Plan 14: BE32 report transport proof

Proved lossless three-report transport through the existing checker and measured four lines of actual headroom.

## Execution

- Duration: 15 minutes; 2026-11-30T02:41:28Z to 2026-11-30T02:56:41Z.
- Runtime/model: Codex GSD executor; configured model gpt-6-luna. Primary runtime model ID was not exposed.
- Task commits: 1b82ec0e (Task 1 docs), 7f9fdc3e (Task 2 refactor).
- The plan commit ledger measured two task commits from 6d087855 to 7f9fdc3e. This summary is the final metadata commit.

## Results

- powerpc-linux-gnu-gcc and qemu-ppc are unavailable. cmake --preset ci configured successfully (exit 0); the cache selected inventory ci, Release, warnings-as-errors, CHD on, native CHD tool on, and timeout scale 1. The fallback proves names, labels and selectors only, not PPC compilation or execution.
- The portable graph equals the sorted selected inventory: 694 unique names partitioned broad 692, audio 1, movie 1. The movie retains RUN_SERIAL and its 240-second timeout; libretro.host retains 360 seconds; runner.hashes_file requires disc_fmv_predicates and openbios_shell.
- The disposable XML proof removed only declarations and kept each testsuite intact. Recursive equality passed for attributes, text, nested content and tails. The unchanged checker accepted the union and rejected duplicate-host and missing-movie mutations; metadata corruption failed equality. Exit 0.
- The legacy checker permits unknown extra names. This evidence supports only the trusted route backed by exact registration/inventory equality and future static selector/output/artifact bindings; it does not establish general strict report validation.
- Baseline controls passed at N=4694. The archive prototype and integrated source both passed full controls and measured N=4690, H=4 under the unchanged cap. The tested source is commit 7f9fdc3e3574d296ca9d0075cf19cc141295730c; the exact tested file matched the prototype SHA-256 recorded in 17-BE32-REVIEW.md.
- Earlier rejected prototypes measured 4865 (+171), 4783 (+89) and 4806 (+112). The generic runner helper added 24 lines and was reverted; only the measured four-line compare fold was retained.

## Commands and outcomes

| Check | Result |
| --- | --- |
| cmake --preset ci | Exit 0; current fallback graph configured. |
| Disposable selector, inventory and XML equality proof | Exit 0; union passed; duplicate host, missing movie and metadata corruption rejected. |
| Baseline full quality_controls.cmake | Exit 0. |
| Baseline line-budget producer | Exit 0; N=4694. |
| Archive-prototype full controls and line-budget producer | Both exit 0; N=4690. |
| Integrated-root full controls and line-budget producer | Both exit 0; N=4690, H=4. |
| git diff --check and protected-file comparison | Exit 0; no checker, workflow, preset or quality-bound change. |

No product suite or hosted request ran. No checker extension, workflow edit or quality-bound change was made. Plan 17-15 was not attempted: its complete producer/wiring/control candidate must first prove fit against the actual four-line headroom. TUNE-10 and TODO-052 remain open.

Task-owned build/ci, archive prototype, test reports, logs and outputs were removed after commands exited. The GSD worktree and task branch were removed by the guarded manifest-scoped cleanup-wave integration; the wave manifest remains as workflow evidence. The source commits are integrated at root phase-branch HEAD 42db0523. The orchestrator owns STATE.md and ROADMAP.md updates.

## Task Commits

1. Task 1: Prove the current BE32 partition and merged-report path — 1b82ec0e (docs).
2. Task 2: Retain measured compare-helper savings and record actual headroom — 7f9fdc3e (refactor).

## Deviations from Plan

None. The documented CI-graph fallback applied because PPC tools were unavailable. The guarded GSD worktree create first hit the sandbox shared .git lock restriction; automatic review allowed rerunning the same guarded command, which created and recorded the isolated worktree.

## User Setup Required

None.

## Self-Check: PASSED

This summary exists, both task commits are ancestors of HEAD, and `git diff --check` passes.
