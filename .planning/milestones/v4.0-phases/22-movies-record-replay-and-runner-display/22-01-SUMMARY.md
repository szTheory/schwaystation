---
phase: 22-movies-record-replay-and-runner-display
plan: 01
subsystem: runner
tags: [movie, text-format, parser, sha256, exit-status]
requires:
  - phase: 21
    provides: atomic temp-fsync-rename writer reused later; the runner's input-script loader and record grammar
provides:
  - version-1 movie text format (header, separator, body, lag markers, hash trailer)
  - exported shared input grammar: schway__inputs_parse_line, schway__inputs_same, schway__inputs_format_line
  - strict movie reader with line-numbered expected-against-found refusals
  - identity check over behaviour revision, state format, BIOS and disc digests
  - runner.movie.format unit target
  - exit status 9 named movie in the table, --help and docs/runner.md
affects: [22-02 recording, 22-03 replay and identity wiring, 22-04 display, 22-06 signal and disc movies]
actuals:
  tokens: 19660
  tasks: 3
  commits: 3
plan_head_before: c33590c14bc5bf6c61ca1e3d524ab461e31b45e4
plan_head_after: eebca022ddde80a3fc3c16ef34de3cffef228579
tech-stack:
  added: []
  patterns:
    - "Pure text module: no core instance, disc image, clock or environment; all values are plain data"
    - "One shared record grammar exported from inputs.c so the script and movie readers cannot drift"
    - "Header parsed with a seen-key bitmask: any order accepted, presence, uniqueness and the first version line enforced"
key-files:
  created:
    - runner/movie.h
    - runner/movie.c
    - tests/runner/test_movie.c
  modified:
    - runner/inputs.h
    - runner/inputs.c
    - runner/CMakeLists.txt
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
    - runner/exit_status.h
    - docs/runner.md
key-decisions:
  - "The movie module takes no instance and no disc image, so it is unit-testable with no core and no fixture."
  - "Lag markers are stored as a growable uint32 array, not events, bounding a one-million-frame movie to 4 MB."
  - "The reader caps a file at 64 MiB, refuses non-ASCII and a bare CR, and enforces body-before-lag and one trailer."
  - "Exit status 9 is added with its docs row in one plan because runner.exit_table runs in every CI lane."
metrics:
  duration: 9min
  completed: 2026-12-14T20:21:49Z
status: complete
requirements-completed: [MOVIE-01, MOVIE-02]
coverage:
  - id: D1
    description: "A version-1 movie round-trips through one pure text module: header, separator, body, lag markers and trailer format and parse back byte-identically and field-for-field."
    requirement: MOVIE-01
    verification:
      - kind: unit
        ref: "runner.movie.format (tests/runner/test_movie.c, build/ci/tests/schwaystation-test-movie)"
        status: pass
    human_judgment: false
  - id: D2
    description: "The strict reader refuses a bad version, missing/unknown/duplicate header keys, unknown body keywords, decreasing or out-of-range frames, conflicting input records, duplicate or out-of-range lag markers, non-ASCII, bare CR, wrong trailer state form and bytes after the trailer, each line-numbered naming expected against found."
    requirement: MOVIE-02
    verification:
      - kind: unit
        ref: "runner.movie.format (tests/runner/test_movie.c strict_refusals)"
        status: pass
    human_judgment: false
  - id: D3
    description: "The identity check compares behaviour revision, state format, BIOS presence and digest, disc count and per-member digests, naming expected against found for each mismatch."
    requirement: MOVIE-02
    verification:
      - kind: unit
        ref: "runner.movie.format (tests/runner/test_movie.c identity_checks)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Exit status 9 named movie is published consistently in runner/exit_status.h, --help and docs/runner.md."
    verification:
      - kind: integration
        ref: "runner.exit_table and runner.exit_table.self_test"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 01: Movies record, replay and runner display Summary

**A pure version-1 movie text module with an exported shared input grammar, strict line-numbered reader, identity check, unit target and exit status 9.**

## Performance

- **Duration:** ~9 min
- **Started:** 2026-12-14T20:12:00Z (approx; plan base commit time)
- **Completed:** 2026-12-14T20:21:49Z
- **Tasks:** 3
- **Files modified:** 10

## Accomplishments

- `runner/movie.c` and `runner/movie.h` implement the published contract: `schway-movie 1`, the closed header key set (including `multitap port1=... port2=...` carried in `schway__movie_profile.multitap[2]`), `---`, body records on the shared grammar, `lag <frame>` markers and one `hash frame=... audio=... [state=...]` trailer.
- `runner/inputs.c` now exports `schway__inputs_parse_line`, `schway__inputs_same` and the inverse `schway__inputs_format_line`, so the movie reader and writer accept and emit exactly the input-script grammar.
- The strict reader caps input at 64 MiB, scans printable ASCII and CR/LF pairing, and returns a line-numbered message naming expected against found for every structural fault. The identity check names each compared behaviour, state-format, BIOS and disc mismatch.
- Exit status 9 named `movie` sits in the enum and table between `hang` and `unsupported`, with the matching docs row; `runner.exit_table` and its self test pass.
- The `runner.movie.format` unit target links the movie module and the shared grammar with no instance; it covers the positive round trip, the glyph/axis-order golden line, the empty idle body, every refusal rule and every identity field.

## Task Commits

Each task was committed atomically:

1. **Task 1: Pure movie module and shared grammar round-trip** - `2ffbd615` (feat)
2. **Task 2: Strict reader and identity check** - `dfa08b91` (test)
3. **Task 3: Publish exit status 9** - `eebca022` (feat)

## Files Created/Modified

- `runner/movie.h` - format constants, identity/profile/error/movie structs and the reader/writer/check API
- `runner/movie.c` - formatter, strict reader, identity check, release
- `runner/inputs.h` - exported grammar declarations
- `runner/inputs.c` - renamed the parser and comparator to exported names; added the inverse formatter
- `runner/CMakeLists.txt` - `movie.c` in `SCHWAYSTATION_RUNNER_SOURCES`
- `tests/runner/test_movie.c` - self-checking unit test, no arguments, no fixture
- `tests/runner/tests.cmake` - `schwaystation-test-movie` target and `runner.movie.format` registration
- `tests/runner/inventory.txt` - `runner.movie.format` row
- `runner/exit_status.h` - `SCHWAY__EXIT_MOVIE = 9` and its table row
- `docs/runner.md` - the status 9 line in the exit table

## Decisions Made

- The reader's strictness was completed with the module rather than split across tasks; Task 2's commit adds the negative and identity test coverage over the already-implemented refusals.
- The writer refuses only on overflow (returns NULL) and leaves the caller to choose the atomic writer in a later plan.
- No integration case is registered here; each later plan registers and inventories its own `-DCASE=` token when it gives that case a passing body.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None. The exported grammar rename kept every existing `runner.inputs.*` test green.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Plan 22-02 can wire recording into the frame loop: the formatted header, body and trailer are ready.
- Plan 22-03 can parse and identity-check before running: `schway__movie_load` and `schway__movie_check` are tested independently of any instance.
- No stubs and no committed movie fixture; each test generates its own file in the build directory.

## Self-Check: PASSED

All created files exist and all three task commits are ancestors of HEAD.
