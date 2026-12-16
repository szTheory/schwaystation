---
phase: 22-movies-record-replay-and-runner-display
plan: 05
subsystem: docs
tags: [movie, docs, format-contract, cli, replay, input-display]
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
    provides: the movie summary and --input-display line shapes
provides:
  - docs/runner.md ## Movies publishing the version-1 format contract
  - synopsis, option rows, usage errors and stopping sentence naming the three movie options
  - docs/saves.md power-on note and docs/testing.md runner label-row mention
affects: [phase 23 importers]
actuals:
  tokens: 3258
  tasks: 3
  commits: 3
  plan_head_before: aeac9ada293eac25c177207bbfa0518fd11b5436
  plan_head_after: ccedf53e0449910c53bfbce3074ddb2f8ab2d360
tech-stack:
  added: []
  patterns:
    - "The page owns the format contract; the writer in runner/movie.c is the source of the exact header order"
    - "Docs edits stay within the strict-under 61,440-byte page budget, using a replacement rather than an append"
key-files:
  created: []
  modified:
    - docs/runner.md
    - docs/saves.md
    - docs/testing.md
key-decisions:
  - "The Movies section points at Input scripts for the body grammar instead of restating it, so there is one grammar."
  - "The summary and input-display line shapes copy the runner's printed order, including the display's per-change lid= and disc= fields."
  - "The testing page edit is a replacement that nets 3 bytes smaller, keeping docs/testing.md under its budget at 61,398 bytes."
metrics:
  duration: ~12min
  completed: 2026-12-14T00:00:00Z
status: complete
requirements-completed: [MOVIE-01, MOVIE-02, MOVIE-05]
coverage:
  - id: D1
    description: "docs/runner.md publishes the version-1 movie contract: the mandatory header keys in writer order, the --- separator, the body grammar reference, the lag markers, the trailer and the strict-reader rules."
    requirement: MOVIE-01
    verification:
      - kind: other
        ref: "docs.budgets plus the plan's grep checks on docs/runner.md"
        status: pass
    human_judgment: false
  - id: D2
    description: "The page names the replay refusals, the absent/smaller/larger --frames rule, exit status 9, atomic and signal behaviour, and that library and stop= are informational."
    requirement: MOVIE-02
    verification:
      - kind: integration
        ref: "runner.exit_table"
        status: pass
      - kind: other
        ref: "docs.budgets plus the plan's grep checks on docs/runner.md"
        status: pass
    human_judgment: false
  - id: D3
    description: "The summary and --input-display lines are documented with the integer time rule, and a movie starts at power-on with card naming unrecorded."
    requirement: MOVIE-05
    verification:
      - kind: other
        ref: "docs.budgets plus the plan's grep checks on docs/runner.md"
        status: pass
    human_judgment: false
---

# Phase 22 Plan 05: Publish the movie format and CLI Summary

**The runner guide now publishes the version-1 movie as a hand-editable one-way contract, with the three options, the replay refusals, exit status 9 and the display lines documented to match what the runner prints.**

## Performance

- **Duration:** ~12 min
- **Completed:** 2026-12-14
- **Tasks:** 3
- **Files modified:** 3

## Accomplishments

- `docs/runner.md` gains a `## Movies` section between `## Input scripts` and `## Runner memory cards`: the `schway-movie 1` line, the mandatory header keys in the writer's order (`core`, `library`, `profile`, `frames`, `bios`, `disc count` and members, `lag total`, `multitap`), the `---` separator, the body grammar reference, the `lag <frame>` markers and the single `hash frame=... audio=... [state=...]` trailer.
- The section states `library` and `stop=` are informational, `state=` is absent for a disc movie, the strict-reader refusal list with exit status 9, the atomic temp-fsync-rename write, signal finalisation between whole frames, the power-on start, the card caveat and the integer-time summary and `--input-display` lines.
- The synopsis frames line and the exe line, three option-table rows and the usage-error paragraph name `--record-movie`, `--replay-movie` and `--input-display`, the refusal set, the prefix `--frames` rule and the profile disagreement.
- `## Stopping` says a recording is finalised on the same SIGINT or SIGTERM between whole frames.
- `docs/saves.md` places the movie at power-on and distinguishes it from a continuation; `docs/testing.md`'s runner row names movies, a replacement that leaves the page at 61,398 bytes.

## Task Commits

Each task was committed atomically:

1. **Task 1: Publish the `## Movies` format contract** - `3a702116` (docs)
2. **Task 2: Synopsis, options table, usage errors and stopping** - `a35c98db` (docs)
3. **Task 3: saves and testing notes** - `ccedf53e` (docs)

## Files Created/Modified

- `docs/runner.md` - the `## Movies` section, the synopsis additions, the three option rows, the usage-error additions and the stopping sentence
- `docs/saves.md` - the power-on and own-schedule sentence
- `docs/testing.md` - the runner label row mentioning movies

## Decisions Made

- The body grammar is referenced from `## Input scripts`, not copied, so the published input grammar has one home.
- The display-line documentation mirrors the runner's printed order: `p1`/`p2`, then `lid=`/`disc=` on their change, then `lag=`.
- The testing-page edit replaces the row instead of appending to it, respecting `docs.budgets`' strict-under check.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None. `docs.budgets` and `runner.exit_table` pass, `docs/testing.md` measures 61,398 bytes against its 61,440-byte limit, and no counted repository-check line was added.

## Known Stubs

None.

## Threat Flags

None - documentation only, no new runtime surface.

## Self-Check: PASSED

All three task commits are ancestors of HEAD; `docs/runner.md`, `docs/saves.md` and `docs/testing.md` contain the documented changes; `ctest -R '^(docs\.budgets|runner\.exit_table)$'` exits 0.
