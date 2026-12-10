---
phase: 19-one-retail-game-plays-locally
plan: "10"
subsystem: testing
tags: [cpu, reset-rom, bios, exceptions]
requires:
  - phase: 19-02
    provides: "Documented DEV0 empty-read behavior and test interfaces"
  - phase: 19-09
    provides: "Bounded reset and audio controls that avoid repeating the prior diagnostic"
provides:
  - "Normal-reset authored ROM regression for DEV0 load-delay continuation"
  - "Normal-reset authored ROM regression for true-gap DBE and BEV handler provenance"
affects: [19-06, 19-07]
actuals:
  tasks: 2
  commits: 1
tech-stack:
  added: []
  patterns:
    - "Construct small test BIOS images in memory and execute them through ordinary reset and bounded schway_run"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-10-SUMMARY.md
  modified:
    - tests/cpu/exception_tests.c
    - tests/cpu/tests.cmake
    - tests/cpu/inventory.txt
key-decisions:
  - "Use an 8,192-cycle deterministic bound, measured after the initial 2,048-cycle run stopped before its markers."
  - "Keep production behavior unchanged; passing reset-ROM coverage is not evidence of the retail root cause or acceptance."
requirements-completed: []
coverage:
  - id: reset-rom-dev0
    description: "The authored guest enters from reset with BEV set, reads empty DEV0, proves the one-instruction load delay and reaches its own marker without a fault. This closes a CPU integration gap; RETAIL-01 remains pending."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^cpu[.]exception[.](reset_rom_dev0|reset_rom_dbe)$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: reset-rom-dbe
    description: "The authored guest raises a true-gap DBE from reset and its BEV handler records Cause/EPC; the failed load leaves its target unchanged and BadVaddr unchanged. This does not diagnose or accept retail boot."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^cpu[.]exception[.](reset_rom_dev0|reset_rom_dbe)$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
completed: 2026-12-05
status: complete
duration: 16min
commits: 1
---

# Phase 19 Plan 10: Authored reset-ROM CPU coverage

**Both deterministic reset-ROM cases pass: the DEV0 continuation reaches its marker, and a true-gap DBE enters the authored BEV handler with its Cause/EPC intact.**

## Work

Added two in-memory, authored BIOS guests to the existing exception test executable. Each test loads the image
through the public BIOS copy path, performs a power reset, checks the ordinary `BFC00000` entry and `SR.BEV`,
then runs with a fixed cycle budget. The DEV0 case verifies the empty-device byte value and dependent-store
load delay. The DBE case verifies exception code 7, EPC at the authored faulting instruction, an executed BEV
handler, an unchanged failed-load destination, and BadVaddr remaining at its reset value. The tests also assert
that the normal and exception completion markers are mutually exclusive where required.

The first 2,048-cycle attempt stopped before the guest completion and handler-store markers. Raising the fixed
bound to 8,192 cycles made both complete while remaining deterministic and short. No production source, BIOS,
disc, capture, path, log, or fixture manifest changed.

## Verification

- `LC_ALL=C sort -c tests/cpu/inventory.txt` — exit 0.
- `git diff --check -- tests/cpu/exception_tests.c tests/cpu/tests.cmake tests/cpu/inventory.txt` — exit 0.
- `cmake --preset ci` — exit 0.
- `ctest --test-dir build/ci -N -R '^cpu[.]exception[.](reset_rom_dev0|reset_rom_dbe|dev0_preboot|dbe_unmapped_read|ibe_unmapped_fetch|bev_vectors)$|^built[.]bios[.]synthetic_rom$'` — exit 0; exactly seven tests discovered.
- `cmake --build --preset ci --target schwaystation-test-exception schwaystation-test-bios` — exit 0.
- `ctest --test-dir build/ci -R '^cpu[.]exception[.](reset_rom_dev0|reset_rom_dbe|dev0_preboot|dbe_unmapped_read|ibe_unmapped_fetch|bev_vectors)$|^built[.]bios[.]synthetic_rom$' --output-on-failure --no-tests=error` — exit 0; all seven passed.
- No hosted CI or broad suite ran.

## Result and next action

This closes the authored reset-ROM/DEV0/BEV test gap only. The owner-observed RetroArch session remains at the
Sony logo with slow audio; a fresh log correlated to that launch is still unavailable, so the retail root cause
and `RETAIL-01`/`COMPAT-04` remain pending. Resume Plan 19-06 with a sanitized RetroArch verbose log and the
controlled same-BIOS comparison with no disc and then the same disc. Preserve no raw log, commercial data,
private path, or capture in the repository. RetroArch was not running when checked; it opened to the main menu,
with no title loaded or fresh session log available, then was closed after inspection.

No test processes remain. The owner-edited `.planning/config.json` and untracked prompt were left untouched.
