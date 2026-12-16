---
phase: 22-movies-record-replay-and-runner-display
plan: 02
subsystem: runner
tags: [movie, recording, frame-loop, lag, sha256, atomic-write]
requires:
  - phase: 22
    plan: 01
    provides: the pure version-1 movie formatter, the shared input grammar and exit status 9
  - phase: 21
    provides: schway_host_file_save_atomic, the temp-fsync-rename writer
provides:
  - --record-movie FILE parsed once, refused with --probe, --library-inventory, --cheat, --load-state and --patch
  - resolved-profile and identity capture before the frame loop
  - consumed-event prefix, lag markers, frame count and stop token recorded from the frame loop
  - record-aware audio drain with a single finalisation shared by the printed line and the trailer
  - digest helpers runner_frame_hash_hex, runner_audio_hash_hex, runner_state_hash_hex
  - runner.movie.record integration case
affects: [22-03 replay, 22-04 display, 22-05 docs, 22-06 signal and disc movies]
actuals:
  tokens: 7646
  tasks: 3
  commits: 3
plan_head_before: 6174d7622a6aa9becb3ad1669abb4e3ea4611390
plan_head_after: b03b769157d4c0ad5a8138545a69aa88bed43d96
tech-stack:
  added: []
  patterns:
    - "Recording borrows the consumed prefix of the loaded script; the cursor is the body boundary, so an idle body stays empty"
    - "Digest helpers fill a 65-byte hex string so each hash has one definition shared by its printer and the trailer"
    - "The movie is formatted once after the loop and written through the atomic card writer; a write error only overrides a zero status"
key-files:
  created: []
  modified:
    - runner/main.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "The body is borrowed from the already-loaded input movie rather than copied, so a one-million-record script is not duplicated in memory."
  - "The audio accumulator is finalised exactly once into a local hex string; the printed line and the trailer read the same bytes."
  - "An idle run still carries lag markers, so the recording test proves no input record is synthesised instead of asserting an empty body after the separator."
metrics:
  duration: 41min
  completed: 2026-12-14T23:30:00Z
status: complete
requirements-completed: [MOVIE-01]
coverage:
  - id: R1
    description: "A recorded run writes a version-1 movie whose header carries the resolved profile, BIOS identity, one digest per disc member, behaviour revision, state format and library version."
    requirement: MOVIE-01
    verification:
      - kind: integration
        ref: "runner.movie.record"
        status: pass
    human_judgment: false
  - id: R2
    description: "The body is exactly the consumed prefix the input cursor advanced over, in order, with no synthesised snapshot; each lagged frame appends one marker and the header total equals the marker count."
    requirement: MOVIE-01
    verification:
      - kind: integration
        ref: "runner.movie.record"
        status: pass
    human_judgment: false
  - id: R3
    description: "The trailer carries frame, audio and state digests even without --hash-audio; the state digest is omitted for a disc movie."
    requirement: MOVIE-01
    verification:
      - kind: integration
        ref: "runner.movie.record (no-flag trailer); manual fault run wrote state= and stop=fault"
        status: pass
    human_judgment: false
  - id: R4
    description: "A recording is finalised on every loop exit, including SIGINT/SIGTERM, and a write error raises status 1 only while the run status is still 0."
    requirement: MOVIE-01
    verification:
      - kind: other
        ref: "manual probes: SIGTERM at 143 frames wrote frames 143 stop=signal and exited 0; an unwritable path exited 1 while the run was OK"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 02: Record a movie Summary

**The runner records its own frame-exact version-1 movie from the resolved profile, the consumed input prefix, lag markers and a complete hash trailer, written atomically after every way the loop can end.**

## Performance

- **Duration:** ~41 min
- **Completed:** 2026-12-14T23:30:00Z
- **Tasks:** 3
- **Files modified:** 3

## Accomplishments

- `--record-movie FILE` is parsed once, refused with `--probe` and `--library-inventory`, and refused with `--cheat`, `--load-state` and `--patch` because a movie recorded with them cannot be replayed.
- The header is built after the fast-boot profile re-application and the BIOS and disc setup: resolved board (zero maps to PU18), resolved region, flags, disc flags, both multitap ports, behaviour revision and state format from `schway_get_versions`, the BIOS digest or `none`, and one `runner_disc_identity` digest per playlist member.
- The body borrows exactly the consumed prefix of the loaded script: the cursor saved before `schway__inputs_apply_frame` and the final cursor bound the range, so no snapshot is synthesised and an idle run records no input record.
- Lag is counted for a recording even without `--inputs`, one `lag <frame>` marker per lagged frame, and the header's `lag total` is the same count.
- The audio ring is drained for a recording without `--hash-audio`; the accumulator is initialised for a recording and finalised once into a local hex string that both the printed `audio sha256` line and the trailer use.
- The three digest computations are factored into `runner_frame_hash_hex`, `runner_audio_hash_hex` and `runner_state_hash_hex`, and the existing hash lines are byte-identical.
- The file is formatted once and written through `schway_host_file_save_atomic` after the loop, on cap, signal, mailbox, hook, fault and hang exits; a write failure prints `cannot write movie` and sets status 1 only while the status is 0.
- `runner.movie.record` proves every mandatory header line, both consumed records in order, byte-identical repeat recordings, an idle recording with no input record, and a no-flag trailer with all three digests.

## Task Commits

Each task was committed atomically:

1. **Task 1: Record an idle run end-to-end** - `3f5ec35b` (feat)
2. **Task 2: Consumed events, lag markers, stop reason and finalisation** - `cd24f116` (feat)
3. **Task 3: `runner.movie.record` integration case** - `b03b7691` (test)

## Files Created/Modified

- `runner/main.c` - the option, validation, header and identity capture, digest helpers, record-aware drain and lag, stop vocabulary, and the atomic movie write
- `tests/runner/tests.cmake` - the `movie_record` case and the `runner.movie.record` registration
- `tests/runner/inventory.txt` - the sorted `runner.movie.record` row

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Idle-body assertion adapted to the lag-marker requirement**
- **Found during:** Task 3
- **Issue:** The plan asked the idle movie's line after `---` to be the trailer, but Task 2's must-have requires one `lag <frame>` marker per lagged frame even without `--inputs`. Every fixture run lags every frame because its guest never completes a pad poll, so the separator is always followed by lag markers.
- **Fix:** The case asserts that the idle body contains no `p1=`, `p2=`, `lid=` or `disc=` record and that a trailer follows the separator. The no-input body guarantee is preserved; only the impossible "immediately the trailer" check changed.
- **Files modified:** `tests/runner/tests.cmake`
- **Commit:** `b03b7691`

## Decisions Made

- The body is borrowed from the loaded input movie rather than copied; the cursor only advances and the events live until after the movie write, so a dense script is not duplicated in memory.
- The idle case runs one recording through the empty-script path and one with no `--inputs` at all, so both entry paths to an empty body are covered.
- The recording refuses `--cheat`, `--load-state` and `--patch` at parse time as a usage error, matching the replay refusal set.

## Issues Encountered

None beyond the plan inconsistency above. The existing anchored outputs (`runner.stop`, `runner.bench.format`, the hash lines) stayed byte-identical because every new line is gated behind a movie option and the digest helpers print exactly what the old printers did.

## Known Stubs

None.

## Self-Check: PASSED

All three task commits are ancestors of HEAD, and `runner/movie.h`, `runner/movie.c`, `runner/main.c`, `tests/runner/tests.cmake` and `tests/runner/inventory.txt` exist.
