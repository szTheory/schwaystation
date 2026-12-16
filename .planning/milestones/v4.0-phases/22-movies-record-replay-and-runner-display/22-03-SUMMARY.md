---
phase: 22-movies-record-replay-and-runner-display
plan: 03
subsystem: runner
tags: [movie, replay, identity, lag, sha256, prefix, refusal]
requires:
  - phase: 22
    plan: 01
    provides: the strict movie reader, identity check and exit status 9
  - phase: 22
    plan: 02
    provides: the recorded header, body, lag markers and hash trailer
provides:
  - --replay-movie FILE parsed once and refused with --record-movie
  - replay refusal set for --inputs, --bench, --load-state, --patch, --cheat and --boot
  - whole-file validation and identity gate before the instance runs a frame
  - resolved run length, optional prefix replay and larger --frames refusal
  - recorded profile, multitap ports and body events applied through the shared input applier
  - frame-by-frame lag marker comparison, lag total and trailer digest comparison
  - runner.movie.replay, runner.movie.identity and runner.movie.structure integration cases
affects: [22-04 display, 22-05 docs, 22-06 signal and disc movies]
actuals:
  tokens: 11876
  tasks: 3
  commits: 2
  plan_head_before: 3de36b2b
  plan_head_after: 904e93ec
tech-stack:
  added: []
  patterns:
    - "A replay is a pre-run gate: the whole file is validated and every identity compared before the instance executes a frame"
    - "The movie's resolved profile and multitap ports replace the CLI defaults, and an explicit disagreement is a usage error"
    - "Lag markers are compared as the loop runs; the trailer total is compared only for a full-length replay"
    - "A trailer divergence sets exit 9 only while the status is still 0, so a fault, hang or fixture stop always wins"
key-files:
  created: []
  modified:
    - runner/main.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "The replay struct is loaded beside the input script before the instance exists, so a structural or identity refusal costs no execution."
  - "The movie's recorded profile wins outright; --tty drains text but never re-adds the debug-port flag on replay."
  - "The full-length trailer comparison recomputes the frame and audio digests always and the state digest only when the movie carries one."
metrics:
  duration: ~35min
  completed: 2026-12-14T00:00:00Z
status: complete
requirements-completed: [MOVIE-02]
coverage:
  - id: R1
    description: "A full-length replay reaches the recording's frame, audio and state hashes and reports its own non-zero lag count."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.replay"
        status: pass
    human_judgment: false
  - id: R2
    description: "Replay is the only input source: --inputs, --bench, --load-state, --patch, --cheat and --boot are refused before anything loads, and an explicit machine, region or multitap disagreement is a usage error."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.replay"
        status: pass
    human_judgment: false
  - id: R3
    description: "The whole movie is parsed and its behaviour revision, state format, BIOS identity and disc count and digests are compared before the first frame; each mismatch names expected against found and returns 9."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.identity"
        status: pass
    human_judgment: false
  - id: R4
    description: "An absent --frames replays the movie's length, a smaller value replays a prefix that skips the trailer comparison, and a larger value is a usage error."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.replay"
        status: pass
    human_judgment: false
  - id: R5
    description: "Every structural reader rule is a line-numbered exit 9 and an unreadable path is exit 1."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.structure"
        status: pass
    human_judgment: false
  - id: R6
    description: "Lag markers are compared frame by frame and the total at the end; a mismatch names the frame or field and never masks a fault, hang or fixture status."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.replay, runner.movie.identity"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 03: Replay a movie Summary

**`--replay-movie` validates and identity-checks a recorded movie before any frame, then replays it through the shared input applier to the same frame, audio and state hashes or refuses with a named exit 9.**

## Performance

- **Duration:** ~35 min
- **Completed:** 2026-12-14T00:00:00Z
- **Tasks:** 3
- **Files modified:** 3

## Accomplishments

- `--replay-movie FILE` is parsed once, refused together with `--record-movie`, and refused with `--inputs`, `--bench`, `--load-state`, `--patch`, `--cheat` and `--boot` before any file is read.
- The movie is loaded and strictly validated beside the input script, before the core instance is created; an invalid movie prints `invalid movie <path> at line N: <message>` and returns 9, while an unreadable or out-of-memory file returns 1.
- The run length resolves to an explicit `--frames`, a smaller prefix or the movie's own count; a larger value is a usage error. `--png` and `--state-at-frame` bounds are checked against the resolved length.
- The recorded board (zero maps to PU18), region, flags, disc flags and both multitap ports replace the CLI defaults; `--tty` drains text without re-adding the debug-port flag.
- Body events run through `schway__inputs_apply_frame` on the same cursor the script reader uses; the replay accumulates its own lag count and finalises an audio digest for the trailer.
- Before the loop, `schway__movie_check` compares the actual behaviour revision, state format, BIOS presence and digest, and disc count and per-member digests; a mismatch is named and returns 9. Recorded disc controls are validated against the opened playlist and mapped to the movie error shape, not the script's usage status.
- Lag markers are compared frame by frame as the loop runs; after a full-length replay the header total is compared, and the frame and audio digests always and the state digest only when the movie carries one. A mismatch names expected against found and sets 9 only while the status is 0.
- `runner.movie.replay`, `runner.movie.identity` and `runner.movie.structure` prove hash equality, the refusal set, a prefix replay, every compared identity and every strict-reader rule.

## Task Commits

Each task was committed atomically:

1. **Task 1 and Task 2: Replay end-to-end, refusals, identity gate, prefix and lag comparison** - `90b9d5a6` (feat)
2. **Task 3: Replay, identity and structure integration cases** - `904e93ec` (test)

Tasks 1 and 2 share one translation unit and Task 2 refines the same load, profile and post-loop code Task 1 adds, so they were committed as one coherent change.

## Files Created/Modified

- `runner/main.c` - the option and synopsis, the replay refusal set, movie load and release, resolved length and bounds, profile and multitap application, explicit disagreement checks, the before-loop identity gate and disc-control validation, the loop input source, lag marker comparison, and the trailer comparison
- `tests/runner/tests.cmake` - the `movie_replay`, `movie_identity` and `movie_structure` cases and their registrations
- `tests/runner/inventory.txt` - the three sorted rows

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] The lag-summary assertion was proven through the trailer instead of a summary line**
- **Found during:** Task 3
- **Issue:** Task 3 asks the replay case to extract `lag=<n>` from a `movie frames=... lag=` summary, but that summary line is created by plan 22-04, which depends on this plan.
- **Fix:** The replay case asserts the recorded `lag total` is non-zero and a full-length replay exits 0, which proves the replay accumulated exactly the recorded total (a zero count would fail the trailer comparison with exit 9). The summary-specific assertion stays with plan 22-04.
- **Files modified:** `tests/runner/tests.cmake`
- **Commit:** `904e93ec`

## Decisions Made

- The movie's recorded profile is applied as a whole rather than overlaid on CLI values, so the replay cannot drift from the recording; an explicit disagreement is refused instead.
- The replay struct is released on every early return after the load and once at the end, so a structural refusal never leaks the body or lag arrays.
- Trailer divergence only overrides a still-zero status, keeping fault, hang and fixture statuses authoritative.

## Issues Encountered

None beyond the plan's summary-line inconsistency above. The non-replay profile branch is byte-for-byte the previous behaviour, and `runner.movie.record`, `runner.movie.format`, the hash, input, card, boot and exit-table cases stayed green.

## Known Stubs

None.

## Self-Check: PASSED

All three task commits are ancestors of HEAD, and `runner/main.c`, `tests/runner/tests.cmake` and `tests/runner/inventory.txt` contain the recorded changes.
