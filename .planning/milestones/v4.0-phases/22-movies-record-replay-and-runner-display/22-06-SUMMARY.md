---
phase: 22-movies-record-replay-and-runner-display
plan: 06
subsystem: testing
tags: [movie, signal, disc, replay, lag-markers, trailer, phase-gate]
requires:
  - phase: 22
    plan: 01
    provides: the version-1 movie format, strict reader and exit status 9
  - phase: 22
    plan: 02
    provides: the recorded header, body, lag markers and trailer
  - phase: 22
    plan: 03
    provides: the replay path, its refusals and the identity gate
  - phase: 22
    plan: 04
    provides: the movie summary, --input-display line shapes and disc identity
  - phase: 22
    plan: 05
    provides: the published movie format and CLI contract
provides:
  - runner.movie.signal proving a SIGTERM-cut recording is complete and replays
  - runner.movie.disc proving a disc movie replays with per-member digests and lag markers
  - runner.movie.disc_prefix proving a 300-frame prefix of a 360-frame disc movie replays
  - the phase gate over all nine movie cases, the exit table and the docs budget
affects: [phase 22 verify, phase 23 importers]
actuals:
  tokens: 3264
  tasks: 3
  commits: 2
  plan_head_before: d64e8dfee3e3642eeccf97dd584e7c4ca1e6b2ee
  plan_head_after: 0b9532ce8d7da0045262997816d77179c9beb7df
tech-stack:
  added: []
  patterns:
    - "Every movie case generates its movie inside the case; no movie fixture is committed"
    - "Assert on exit status and tolerant regexes only, never a tool's exact output text"
    - "Disc identity probes a playlist member's own path, never the .m3u that carries no boot record"
key-files:
  created: []
  modified:
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
    - runner/main.c
key-decisions:
  - "The signal case drives the frame-5 SIGTERM runner to record, then replays with the normal runner."
  - "The two-field disc trailer is proven by extracting the hash line and matching it whole, so a trailing state= field cannot pass."
  - "The disc prefix is its own case so neither disc case exceeds the 300 s bound."
  - "The disc identity probe now selects every playlist member by its own path; the previous index-0 branch probed the .m3u."
metrics:
  duration: ~20min
  completed: 2026-12-14T21:11:41Z
status: complete
requirements-completed: [MOVIE-01, MOVIE-02]
coverage:
  - id: D1
    description: "A recording cut by SIGTERM at frame 5 writes frames 5 and stop=signal with a complete trailer, and a replay reaches the same frame, audio and state hashes."
    requirement: MOVIE-01
    verification:
      - kind: integration
        ref: "runner.movie.signal"
        status: pass
    human_judgment: false
  - id: D2
    description: "A disc recording with lid and disc swaps carries two member digests and one lag marker per lagged frame, omits the state digest in a two-field trailer, and replays to the same frame and audio hashes."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.disc"
        status: pass
    human_judgment: false
  - id: D3
    description: "A prefix replay of a 360-frame disc movie runs 300 frames, exits 0 and prints a frame-300 hash without comparing the trailer."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.movie.disc_prefix"
        status: pass
    human_judgment: false
  - id: D4
    description: "All nine runner.movie.* cases, runner.exit_table, its self test and docs.budgets pass together through the full ci workflow, and the runner inventory stays sorted."
    requirement: MOVIE-01
    verification:
      - kind: integration
        ref: "cmake --workflow --preset ci (exit 0; 789/789 non-release and 8/8 release tests)"
        status: pass
      - kind: other
        ref: "sort -c tests/runner/inventory.txt (exit 0)"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 06: Cut and Disc-Backed Movie Cases Summary

**A SIGTERM-truncated recording and a disc movie with lid and disc swaps both replay to the same frame, audio and state hashes, and the full ci workflow is green over all nine movie cases.**

## Performance

- **Duration:** ~20 min
- **Completed:** 2026-12-14
- **Tasks:** 3
- **Files modified:** 3

## Accomplishments

- `runner.movie.signal` records from the frame-5 SIGTERM runner and requires `frames 5 stop=signal`, a complete `hash frame=... audio=... state=...` trailer and a replay whose frame-5, audio and state hash lines equal the recording's. The movie is generated inside the case; nothing is committed.
- `runner.movie.disc` records 360 frames of the two-member `disc_boot_runner.m3u` with the same lid and disc-swap records the disc-control case consumes, then asserts `disc count=2` with two `disc <index> sha256=` lines, one `lag <frame>` marker per lagged frame with `lag total` equal to the marker count, and a two-field trailer. The replay requires the same frame-360 and audio hashes.
- `runner.movie.disc_prefix` records a 360-frame disc movie and replays a 300-frame prefix to its own length, requiring a frame-300 hash and comparing no trailer.
- Task 3's phase gate ran the full `cmake --workflow --preset ci` (configure, build, all non-release tests, package, release tests) and exited 0; `ctest -R '^runner\.movie\.'` runs the nine cases and the two disc fixture helpers and passes, and `sort -c tests/runner/inventory.txt` exits 0.

## Task Commits

Each task that changed files was committed atomically:

1. **Task 1: `runner.movie.signal` cut recording replays** - `0e76c2bb` (test)
2. **Task 2: `runner.movie.disc` and `runner.movie.disc_prefix`** - `0b9532ce` (test)

Task 3 is the phase gate: it confirms the selection and records the workflow result, and changes no file.

## Files Created/Modified

- `tests/runner/tests.cmake` - the three new cases, their registrations and the playlist identity fix's call site
- `tests/runner/inventory.txt` - three sorted rows: `runner.movie.disc`, `runner.movie.disc_prefix`, `runner.movie.signal`
- `runner/main.c` - the disc identity probe selects each playlist member by its own path

## Decisions Made

- The signal case records with the hooked runner and replays with the normal runner, so the movie is cut by a real signal and the replay is the ordinary path.
- The disc trailer check extracts the `hash ` line and matches it whole against `^hash frame=[0-9a-f]+ audio=[0-9a-f]+$`, which proves the state digest is absent rather than merely unreached.
- The disc prefix is a separate case so each case boots the disc twice at most under its 300 s timeout.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Disc identity probed the playlist instead of member 0**
- **Found during:** Task 2 (`runner.movie.disc`)
- **Issue:** For playlist index 0 the recording and replay identity loops used `opt->disc` (the `.m3u`) as the probe path. `schway__disc_probe_region` finds no boot record in an `.m3u`, so recording any movie from a playlist failed with `cannot compute disc identity for the movie` before a frame ran. In-cart single-disc recordings were unaffected because `opt->disc` was then the cue.
- **Fix:** Both loops now call `schway_disc_image_select(image, i, &member)` and `schway_disc_image_path(image, i)` for every index, so each member is probed by its own cue path.
- **Files modified:** `runner/main.c`
- **Verification:** `runner.movie.disc` and `runner.movie.disc_prefix` pass; `runner.movie.identity` (which records a single-cue disc) still passes; the full ci workflow is green.
- **Committed in:** `0b9532ce` (Task 2 commit)

---

**Total deviations:** 1 auto-fixed (Rule 1 bug)
**Impact on plan:** The fix is required for the plan's own disc cases and for the T-22-15 mitigation to hold on a playlist; no scope creep. Zero counted repository-check lines were added.

## Issues Encountered

The first `runner.movie.disc` run exposed the playlist identity bug above; after the fix both disc cases pass in under two seconds each locally.

## Phase Gate Evidence

- `cmake --workflow --preset ci` from the repository root: exit 0. Test step 3 reported `100% tests passed out of 789`; release step 5 reported `100% tests passed out of 8`.
- `ctest --test-dir build/ci -R '^runner\.movie\.'`: 11 selected (nine movie cases plus the two disc fixture helpers), all passed.
- `ctest --test-dir build/ci -R '^(runner\.exit_table|runner\.exit_table\.self_test|docs\.budgets)$'`: 3/3 passed.
- `sort -c tests/runner/inventory.txt`: exit 0.

## Known Stubs

None.

## Threat Flags

None beyond the plan's threat model. The identity-probe fix strengthens T-22-15: a disc movie's per-member digests are now computed from each playlist member rather than a path that cannot describe them.

## Self-Check: PASSED

The two task commits are ancestors of HEAD; all three files carry the described changes; the phase gate and the targeted selections exit 0.
