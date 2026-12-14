---
phase: 22-movies-record-replay-and-runner-display
plan: 04
subsystem: runner
tags: [movie, display, emulated-time, input-display, lag, integer-time]
requires:
  - phase: 22
    plan: 02
    provides: the recorded movie header, body, lag markers and summary-ready run count
  - phase: 22
    plan: 03
    provides: the replay path and its own accumulated lag count
provides:
  - schway__movie_time deriving HH:MM:SS.mmm from the core's own frame-rate rational
  - one movie frames/time/lag summary per recorded or replayed session
  - --input-display with a frame-1 baseline and change-only lines
  - schway__movie_input_line in the input-script glyph order and script-order axes
  - runner.movie.display integration case and extended runner.movie.format unit checks
affects: [22-05 docs, 22-06 signal and disc movies]
actuals:
  tokens: 6933
  tasks: 3
  commits: 3
  plan_head_before: 036fb89f
  plan_head_after: 753697c6
tech-stack:
  added: []
  patterns:
    - "Emulated time is one integer helper fed by the core's own rational, read once after the resolved profile and before frame one"
    - "The input display tracks the effective snapshot plus lid and disc from the frame's consumed cursor range and prints only on a change"
    - "Every new line is gated behind a movie option or --input-display, so anchored stdout stays unchanged"
key-files:
  created: []
  modified:
    - runner/main.c
    - runner/movie.c
    - runner/movie.h
    - tests/runner/test_movie.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "The frame-rate rational is read once with schway_get_info after the fast-boot re-application and before the first frame, because the region locks at frame one."
  - "The input-display line prints after schway_run_frame so it can carry this frame's lag flag; change detection runs earlier and only stores the decision."
  - "The glyph table and axis reorder live in movie.c beside the helper, mirroring the input-script grammar without widening the inputs.c surface."
metrics:
  duration: ~4min
  completed: 2026-12-14T20:58:29Z
status: complete
requirements-completed: [MOVIE-05]
coverage:
  - id: D1
    description: "A recorded or replayed session prints exactly one movie frames=<n> time=HH:MM:SS.mmm lag=<n> summary, with integer time from the core's own rational and the run's own lag count."
    requirement: MOVIE-05
    verification:
      - kind: integration
        ref: "runner.movie.display"
        status: pass
      - kind: unit
        ref: "runner.movie.format"
        status: pass
    human_judgment: false
  - id: D2
    description: "--input-display prints a frame-1 baseline and then one line only when the effective controller, lid or disc state changes, in the documented glyph order and script-order axes."
    requirement: MOVIE-05
    verification:
      - kind: integration
        ref: "runner.movie.display"
        status: pass
      - kind: unit
        ref: "runner.movie.format"
        status: pass
    human_judgment: false
  - id: D3
    description: "A replayed session reports the same summary time as the recording and its own non-zero lag count, not zero."
    requirement: MOVIE-05
    verification:
      - kind: integration
        ref: "runner.movie.display"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 04: Movie time and input display Summary

**A recorded or replayed session prints one integer-time `movie frames/time/lag` summary, and `--input-display` prints a frame-1 baseline plus one line per real controller, lid or disc change.**

## Performance

- **Duration:** ~4 min
- **Completed:** 2026-12-14T20:58:29Z
- **Tasks:** 3
- **Files modified:** 6

## Accomplishments

- `schway__movie_time` computes microseconds with a 64-bit multiply before a single truncating divide, splits with integer division and formats exactly `HH:MM:SS.mmm`; no floating point, no nominal rate, no clock.
- The frame-rate rational is read once with `schway_get_info` after the resolved profile and fast-boot re-application, before the first frame.
- Every recorded or replayed run prints exactly one `movie frames=<ran> time=<end of the last frame> lag=<lag_frames>` line after the existing `lag frames=` line and before the bench report; inputs-only and content-free runs print nothing.
- `--input-display` prints a baseline at frame one and then one `input frame=<n> time=<start of the frame> ... lag=<0|1>` line only when `schway__inputs_same` reports a change or the tracked lid or disc value changed, showing `lid=` and `disc=` only on their change.
- `schway__movie_input_line` mirrors the input-script shape: `.` for a released port, the documented glyph order `UDLRSsTOXQ1234<>M`, and the four axes reordered from the struct's right-first order to left X, left Y, right X, right Y.
- `runner.movie.display` proves one summary per run, equal summary time across recording and replay, the replay's own non-zero lag count, the frame-1 baseline and the frame-30 change, and silence without a movie option or the flag.

## Task Commits

Each task was committed atomically:

1. **Task 1: Integer emulated time and the movie summary line** - `e0356499` (feat)
2. **Task 2: `--input-display` baseline and per-change lines** - `51ec92d4` (feat)
3. **Task 3: Unit time and glyph checks and the display case** - `753697c6` (test)

## Files Created/Modified

- `runner/movie.c` - `schway__movie_time`, `schway__movie_input_line` and its port formatter with the documented glyph table
- `runner/movie.h` - the two helper declarations
- `runner/main.c` - the `input_display` option and parser, the synopsis and mode-exclusivity entries, the `schway_get_info` capture, the display change tracking and print, and the one summary line
- `tests/runner/test_movie.c` - the time boundary checks for both region rationals and the glyph and axis-order checks
- `tests/runner/tests.cmake` - the `movie_display` case and its registration
- `tests/runner/inventory.txt` - the sorted `runner.movie.display` row

## Decisions Made

- The display line prints after `schway_run_frame` so `lag=` is this frame's own flag; change detection still runs at apply time and only parks its decision.
- The replay's lag count is the loop's own `lag_frames`, incremented for a replay exactly as for a recording, so the summary never reports zero.
- The glyph table sits in `movie.c` rather than widening the shared input module, matching the plan's file list and the frozen published grammar.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None. `runner.stop` and `runner.bench.format` stayed green because both new line families are gated behind a movie option or `--input-display`.

## Known Stubs

None.

## Self-Check: PASSED

All three task commits are ancestors of HEAD; `runner/movie.c`, `runner/movie.h`, `runner/main.c`, `tests/runner/test_movie.c`, `tests/runner/tests.cmake` and `tests/runner/inventory.txt` contain the changes; `ctest -R '^runner\.movie\.(format|display)$'` exits 0.
