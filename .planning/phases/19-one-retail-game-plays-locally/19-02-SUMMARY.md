---
phase: 19-one-retail-game-plays-locally
plan: "02"
subsystem: bus
tags: [ps1, bus, cpu, retail-boot]
requires:
  - phase: 19-one-retail-game-plays-locally
    provides: SCPH-5501 expansion-port measurement and Phase 19 test skeleton
provides:
  - Source-supported empty DEV0 and DEV1 read behavior with true-gap faults preserved
  - Authored preboot CPU continuation regression for a DEV0 read
affects: [retail-boot, bus, cpu, phase-19]
actuals:
  tokens: 6396
  tasks: 2
  commits: 2
tech-stack:
  added: []
  patterns: [measured device contract, authored CPU regression]
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-02-REVIEW.md
  modified:
    - src/bus.c
    - tests/bus/bus_tests.c
    - tests/cpu/exception_tests.c
    - docs/hardware/bus.md
key-decisions:
  - "Apply the measured all-ones read value to empty DEV0 and DEV1 while charging the configured core port timing model."
  - "Keep unsupported writes, fetches, remapping, and absent-device timing behavior unchanged."
patterns-established:
  - "Test hardware-backed bus behavior at the shared decoder and preserve true-gap control cases."
requirements-completed: []
coverage:
  - id: D1
    description: Empty DEV0 and DEV1 reads return the measured all-ones values and preserve the configured per-port timing model.
    verification:
      kind: unit
      ref: "cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^bus[.]|^cpu[.]exception[.]' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: D2
    description: An authored preboot DEV0 load continues through its sentinel; true unmapped reads and fetches retain DBE and IBE behavior.
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^bus[.]|^cpu[.]exception[.]' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
duration: 40min
completed: 2026-12-05
status: complete
plan_head_before: 1e9fad1113548fcb5589fe46b80c076f592e259e
plan_head_after: 765363c59c4e5a64d7f143a104e63e52fa3e1fa8
---

# Phase 19 Plan 02 Summary

**Measured empty-expansion reads now avoid the reproduced preboot bus fault while genuine memory gaps retain their exceptions.**

## Performance

- **Duration:** Approximately 40 minutes of observed elapsed work; the exact task start was not separately instrumented.
- **Started:** Approximately 2026-12-05 06:02 UTC, from the prior state checkpoint.
- **Completed:** 2026-12-05 06:42 UTC.
- **Tasks:** 2.
- **Implementation files changed:** 10, plus the review and summary records.

## Accomplishments

- Recorded SCPH-5501 no-cartridge measurements showing empty DEV0 and DEV1 byte, halfword, and word reads return all ones without an exception.
- Updated the common expansion decoder for those reads and preserved the core's configured per-port cycle model. The absent-port hardware timing cost remains unmeasured.
- Added bus-width/alias/timing coverage and an authored CPU preboot load continuation case. The CPU regression also checks load-delay behavior and preserves true-gap DBE/IBE controls.
- Kept writes, instruction fetches, programmable-base and size-remapping cases outside the unsupported measurement scope.

## Task Commits

1. **Task 1: Model measured empty expansion reads** — `62b7ca0f`.
2. **Task 2: Cover preboot CPU continuation** — `765363c5`.

**Plan metadata:** This summary and the clean review report are committed together.
The two implementation commits changed 25,583 characters (6,396 estimated tokens at chars/4).

## Executed Checks

- RED evidence: the new absent-DEV0 bus regression failed before the fix. With the bus change reverted, the authored preboot CPU case failed while the true-gap DBE/IBE controls passed.
- Final focused verification: `cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^bus[.]|^cpu[.]exception[.]' --output-on-failure --no-tests=error` exited 0; 47/47 selected tests passed.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake` exited 0 at the 5,460-line limit; sorted bus/CPU inventories and `git diff --check origin/main` also passed.
- The standard code review in [19-02-REVIEW.md](./19-02-REVIEW.md) is clean after the identified test-coverage and DEV1-base documentation corrections.
- No hosted CI run was needed for this plan. The local environment lacks the pinned WASI toolchain and Cachegrind, so the existing `size.wasm` and instruction-count producers remain hosted-only. This plan does not change their code or bounds.
- No commercial BIOS or disc data was used in this plan. No Docker resources or test processes remain.

## Decisions Made

- Apply the supported empty-read behavior to both expansion ports through the shared decoder.
- Treat configured delay charging as the emulator's existing model, not as measured hardware timing for an absent device.

## Deviations from Plan

- Independent review exposed missing empty-DEV1 fetch control coverage and a misleading DEV1 base-address statement. Both were corrected within the owning plan and verified before final review.

## Next Phase Readiness

Plan 19-06 is now eligible to run the selected title through the normal local RetroArch path. RETAIL-01 and COMPAT-04 remain unproven until that same-session run establishes gameplay, input response, moving picture, and audible game output. No owner action is needed unless local display, audio, or input access prevents observation.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-05*

## Self-Check: PASSED

- Required summary exists, and the two task commits are present on the phase branch.
- Final focused verification, repository budget, sorted inventories, review, and diff checks are recorded above.
- The recorded implementation range is `1e9fad1113548fcb5589fe46b80c076f592e259e` through `765363c59c4e5a64d7f143a104e63e52fa3e1fa8`.
