---
phase: 20-deterministic-save-state-format-and-visitor
plan: 02
subsystem: state
tags: [save-state, fork, determinism, spu, audio]

requires:
  - phase: 20
    plan: 01
    provides: the 24-byte format-22 header and full-state visitor
provides:
  - no-content state fork continuation oracle (core.state.fork_no_content)
  - SPU-voice state fork continuation oracle (fixtures.boot.spu_fork)
  - per-frame drains that keep the four-frame audio ring empty at every compared frame
affects: [20-03, 20-04, 20-05, 21]

actuals:
  tokens: 3797
  tasks: 2
  commits: 2
plan_head_before: a0ed16020ac856f0d9e30f35753fed483f4cb40f
plan_head_after: 04c477b6

tech-stack:
  added: []
  patterns:
    - "One 887-pair drain per frame empties the four-frame audio ring, so no warm-up overflows it"
    - "A test-local FNV per test file hashes the frame (display words) and the PCM (four little-endian bytes per pair)"

key-files:
  created: []
  modified:
    - tests/core/test_state.c
    - tests/core/tests.cmake
    - tests/core/inventory.txt
    - tests/fixtures/boot_tests.c
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt

key-decisions:
  - "The no-content fork drains one 887-pair buffer per warm-up and compared frame, asserting dropped == 0, so both instances begin every compared frame with an empty ring"
  - "The SPU fork warms up 60 drained frames (the tone has started) and compares 30 frames of frame hash, PCM bytes and body bytes"
  - "PCM is hashed as four little-endian bytes per pair, never a host-endian integer"

patterns-established:
  - "Fork continuation compares three independent per-frame oracles (frame hash, PCM hash, body bytes) and names the differing frame"

requirements-completed: [STATE-01]

coverage:
  - id: D1
    description: "An instance restored from a saved no-content state continues the uninterrupted run: frame hash, per-frame PCM bytes and body bytes match for 30 frames, with both rings empty at every compared frame."
    requirement: STATE-01
    verification:
      - kind: unit
        ref: "ctest --test-dir build/ci -R '^core\\.state\\.fork_no_content$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D2
    description: "The spu_tone fixture restored from a saved state after the tone has started matches the uninterrupted instance on frame hash, PCM bytes and body bytes for 30 frames, with both rings empty at every compared frame."
    requirement: STATE-01
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^fixtures\\.boot\\.spu_fork$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D3
    description: "Both fork cases are registered in CMake and have sorted inventory rows in the same change that adds their bodies, so no registered case lacks a body."
    requirement: STATE-01
    verification:
      - kind: other
        ref: "cmake --preset ci (inventory.cmake sorted-row check) and grep of tests/core/inventory.txt and tests/fixtures/inventory.txt"
        status: pass
    human_judgment: false

duration: 15min
completed: 2026-12-12
status: complete
---

# Phase 20 Plan 02: State Fork Continuation Cases Summary

**A no-content instance and the spu_tone fixture both continue a saved state exactly as the uninterrupted run for 30 frames, comparing frame hash, PCM bytes and body bytes with an empty audio ring at every compared frame.**

## Performance

- **Duration:** 15 min
- **Completed:** 2026-12-12
- **Tasks:** 2
- **Files modified:** 6

## Accomplishments

- Added `test_fork_no_content` (`core.state.fork_no_content`): warm-up of 30 drained NTSC-U frames, save, load into a second instance, then 30 compared frames whose frame hash, PCM hash and body bytes must match.
- Added `spu_fork` (`fixtures.boot.spu_fork`): boots `spu_tone.exe`, warms up 60 drained frames until the tone has started, saves, loads, then compares 30 frames on the same three oracles.
- Both files drain exactly one `SCHWAY__PAL_MAX_PAIRS` (887) buffer per frame and assert `dropped == 0`, so the shared four-frame ring never overflows and every compared frame starts empty.
- Registered both cases in CMake and added their byte-sorted inventory rows; the inventory sort check passes at configure.
- Hashed PCM as four little-endian bytes per pair everywhere, never a host-endian integer.

## Task Commits

1. **Task 1: No-content fork continuation case** - `5decc7a5` (feat)
2. **Task 2: SPU-voice fork continuation case** - `04c477b6` (feat)

## Files Created/Modified

- `tests/core/test_state.c` - `drain_audio`, `run_frame_drain`, `pcm_hash`, `test_fork_no_content` and its case-table entry
- `tests/core/tests.cmake` - `state.fork_no_content` in the state `foreach` list
- `tests/core/inventory.txt` - sorted `core.state.fork_no_content` row
- `tests/fixtures/boot_tests.c` - `fork_drain`, `fork_run_frame`, `fork_frame_hash`, `fork_pcm_hash`, `fork_save`, `spu_fork` and its dispatcher branch
- `tests/fixtures/tests.cmake` - `fixtures.boot.spu_fork` registration (TIMEOUT 60)
- `tests/fixtures/inventory.txt` - sorted `fixtures.boot.spu_fork` row

## Decisions Made

- The comparisons compare the full saved bytes; body bytes are compared from `SCHWAY__STATE_HEADER_SIZE` onward, and the post-load round trip compares the whole state.
- `tone_started` is set when any drained warm-up frame writes at least one pair, proving the SPU voice path is active before the save.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## Next Phase Readiness

- Fork continuation is proven for a no-content machine and an active SPU voice, both with empty rings; plan 03's cards fork and plans 04-05 build on the same helper shape.
- No body bytes or header layout changed in this plan; the format stays at 22 / behaviour 21.

---
*Phase: 20-deterministic-save-state-format-and-visitor*
*Completed: 2026-12-12*

## Self-Check: PASSED
