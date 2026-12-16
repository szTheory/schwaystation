---
phase: 23-bk2-and-pjm-import
plan: 01
subsystem: runner
tags: [pjm, movie-import, runner, input-schedule, deterministic]
requires:
  - phase: 22-movies-record-replay-and-runner-display
    provides: schway-movie 1 recording and replay, and the schway__input_movie schedule
provides:
  - "--import-pjm FILE as an ordinary validated input source"
  - "schway__import_pjm, a pure pre-instance PJM reader with named refusals"
  - "schwaystation-test-import, the direct PJM unit target"
affects: [23-02, 23-04]
actuals:
  tokens: 15089
  tasks: 3
  commits: 3
tech-stack:
  added: []
  patterns:
    - "A foreign movie is translated to canonical input-script lines and re-parsed with schway__inputs_parse_line, so glyph validation and the RX,RY,LX,LY reorder have one owner."
    - "An importer validates the whole file before schway_create and emits only changed snapshots, matching the native input-script schedule."
key-files:
  created:
    - runner/import.h
    - runner/import.c
    - tests/runner/test_import.c
  modified:
    - runner/main.c
    - runner/CMakeLists.txt
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "The PJM header is read as 0x34 plus the author length, with the controller-data offset at 0x02C authoritative, never a fixed 0x38."
  - "Source record i is applied before our frame i+1; identical consecutive snapshots collapse to one delta event, and frame 1 is always emitted."
  - "The button mask is not inverted: the documented active-high bits match the shared parser's glyph bits, and byte-0 bits 1 and 2 are refused as undefined."
  - "A savestate flag, non-zero savestate offset, text-format flag, unsupported controller type and non-zero control byte each refuse with a message naming the reason before frame one."
  - "Recordings borrow the consumed prefix through input_source->events and input_cursor, so an imported run records the schedule it applied."
  - "schwaystation_pbp_miniz is linked into the runner now, keeping the vendored inflater's include dirs and symbol aliases in place for the BK2 importer in 23-02."
patterns-established:
  - "Import as input source: load and validate before the instance, then run the unchanged frame loop, lag accounting, hashing and recording."
  - "Named refusals at exit status 9 with the offending field or function in the message."
requirements-completed: [MOVIE-04]
coverage:
  - id: D1
    description: "A PSXjin PJM movie runs as the runner's input schedule and records a replayable schway-movie 1 file."
    requirement: MOVIE-04
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.pjm"
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.import\\.pjm$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D2
    description: "The PJM reader rejects every malformed or unsupported field with a named message and maps records to frames and axes correctly."
    requirement: MOVIE-04
    verification:
      - kind: unit
        ref: "tests/runner/test_import.c#runner.import.unit"
        status: pass
    human_judgment: false
  - id: D3
    description: "The +1 record-to-frame retiming and the analog lx,ly,rx,ry to RX,RY,LX,LY reorder are proven by state hashes at each boundary."
    requirement: MOVIE-04
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.pjm"
        status: pass
    human_judgment: false
duration: 25min
completed: 2026-12-15
status: complete
---

# Phase 23 Plan 01: PJM import as an input source Summary

**A PSXjin PJM movie now drives an ordinary runner run, syncing the first-party playable fixture to the native `--inputs` frame, audio and state hashes and recording a replayable `schway-movie 1` file.**

## Performance

- **Duration:** 25 min
- **Started:** 2026-12-15T19:45:00Z (approximate)
- **Completed:** 2026-12-15T20:11:51-05:00
- **Tasks:** 3
- **Files modified:** 7

## Accomplishments

- Added `runner/import.h` and `runner/import.c`: a pure, bounded PJM reader that validates the signature, version, flags, author length, controller-data offset, frame count, controller types, button masks, control bytes and record area before any core instance exists.
- Wired `--import-pjm FILE` through `runner/main.c` as an input source beside `--inputs`, mutually exclusive with it and with `--replay-movie`, with the load before `schway_create` and exit status 9 for a refused movie.
- Made recording borrow the applied `input_source` prefix, so an imported run records its consumed schedule and replays to the same three hashes.
- Registered `runner.import.pjm` (the whole-fixture sync plus record and replay) and `runner.import.unit` (direct reader coverage), with sorted inventory rows.

## Task Commits

Each task was committed atomically:

1. **Task 1: End-to-end "a PJM movie drives a run"** - `ddb2d843` (feat)
2. **Task 2: Direct PJM unit coverage and the unit test target** - `36a67f74` (test)
3. **Task 3: Prove the +1 retiming and the analog reorder end to end** - `f4e3214f` (test)

**Plan metadata:** committed after this summary (docs: complete plan)

## Files Created/Modified

- `runner/import.h` - the import status, error struct and `schway__import_pjm` declaration
- `runner/import.c` - the bounded PJM reader and canonical-line emitter
- `runner/main.c` - the option row, exclusivity, pre-instance load, input-source selection and recording borrow
- `runner/CMakeLists.txt` - `import.c` in the runner list, `schwaystation_pbp_miniz` linked into both runner targets
- `tests/runner/test_import.c` - direct header, flag, type, bit, control and record-refusal cases
- `tests/runner/tests.cmake` - the `runner.import.pjm` and `runner.import.unit` registrations and the unit target
- `tests/runner/inventory.txt` - the two sorted rows

## Decisions Made

- The importer emits one canonical input-script line per changed snapshot and re-parses it with `schway__inputs_parse_line`, so the axis reorder and glyph validation cannot drift from the native script path.
- The reader treats the `0x02C` controller-data offset as authoritative after checking it against `0x34 + authorLength`; it never assumes the common `0x38` header.
- A non-zero per-frame control byte names the first set function (Reset, lid, SIO-IRQ, SPU-IRQ, cheats, RE2/3, Parasite-Eve-2); the first implementation refuses all of them, as research resolved.
- All records are validated even beyond `--frames`; only the events the loop consumes are applied.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- The first test generator wrote the author string after a 0x38-byte header, so the reader started records at 0x38 and read the author bytes as a control byte. Fixed in the generated fixture; the reader correctly refused it as a named Reset control, which is the behaviour the unit cases pin.
- The linker emits `ignoring duplicate libraries: libschwaystation_pbp_miniz.a` because the runner links the vendored inflater directly and `schwaystation_disc_image` links it privately. It is a benign linker note; the direct link is what keeps the include dirs and `tinfl_*` aliases visible for the BK2 importer.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- 23-02 can add `schway__import_bk2` beside `schway__import_pjm` and reuse the same input-source, recording-borrow and refusal seams; the vendored inflater is already linked with its aliases.
- `runner.import.pjm` and `runner.import.unit` pass under the `ci` preset, and the sibling movie and input-script cases still pass after the recording-borrow change.

## Self-Check: PASSED

---
*Phase: 23-bk2-and-pjm-import*
*Completed: 2026-12-15*
