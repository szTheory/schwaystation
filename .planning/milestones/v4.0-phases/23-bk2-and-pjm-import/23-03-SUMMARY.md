---
phase: 23-bk2-and-pjm-import
plan: 03
subsystem: runner
tags: [pjm, bk2, movie-import, refusals, cli, runner]
requires:
  - phase: 23-bk2-and-pjm-import
    provides: schway__import_pjm, schway__import_bk2 and the import-as-input-source seam
provides:
  - "A named refusal for every savestate, unsupported, malformed, truncated and oversized import"
  - "One input source per run: --inputs, --import-pjm, --import-bk2 and --replay-movie are mutually exclusive"
  - "runner.import.refusals, runner.import.cli and expanded runner.import.unit coverage"
affects: [23-04]
actuals:
  tokens: 6479
  tasks: 3
  commits: 3
tech-stack:
  added: []
  patterns:
    - "Refusals are proven through the runner: exit status, a tolerant name fragment, no frame line and no out-of-memory text."
    - "Input sources are counted in one place and refused before any file loads; --record-movie stays an output outside the count."
key-files:
  created: []
  modified:
    - runner/import.c
    - runner/main.c
    - tests/runner/test_import.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "The savestate refusal was already authoritative and first in both readers from waves 1-2; this plan proves all four routes end to end rather than moving the check."
  - "One count of --inputs, --import-pjm, --import-bk2 and --replay-movie replaces five pairwise checks; the replay-specific refusals for --bench, --load-state, --patch, --cheat, --boot and --stop-on remain."
  - "Both importers name a NULL path as 'invalid importer argument' rather than a format-specific message."
requirements-completed: [MOVIE-03, MOVIE-04]
coverage:
  - id: D1
    description: "A PJM savestate flag or offset and a BK2 StartsFromSavestate header or Core savestate entry each refuse before frame one with exit 9 and a message naming savestate."
    requirement: MOVIE-04
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.refusals"
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.import\\.refusals$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D2
    description: "Unsupported PJM controller codes, the text flag, a non-zero control byte, unknown BK2 tokens, an active console control, a non-PSX platform and hostile zip metadata each refuse by name, never as a generic parse error."
    requirement: MOVIE-04
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.refusals"
        status: pass
      - kind: unit
        ref: "tests/runner/test_import.c#runner.import.unit"
        status: pass
    human_judgment: false
  - id: D3
    description: "Every pair of --inputs, --import-pjm, --import-bk2 and --replay-movie refuses at exit 2; --record-movie is allowed with an import and --frames above the movie's length runs."
    requirement: MOVIE-03
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.cli"
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.import\\.cli$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D4
    description: "A NULL path returns INVALID and allocates nothing; empty, zero-frame, overflow, width-overrun, empty-zip, group-count-mismatch and above-maximum inputs refuse; a one-frame movie emits exactly one frame-1 event."
    requirement: MOVIE-03
    verification:
      - kind: unit
        ref: "tests/runner/test_import.c#runner.import.unit"
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.import\\.unit$' --output-on-failure"
        status: pass
    human_judgment: false
duration: 15min
completed: 2026-12-15
status: complete
plan_head_before: 492075a39438f6f142a8f866921b64fd0037e011
plan_head_after: e1fbc850755bed1bf2021a9242002d2098b8f326
---

# Phase 23 Plan 03: Import refusals and the CLI contract Summary

**Both importers now refuse every savestate-anchored, unsupported, malformed, truncated or oversized movie by name before frame one, and the runner accepts exactly one input source per run.**

## Performance

- **Duration:** 15 min
- **Tasks:** 3
- **Files modified:** 5

## Accomplishments

- Registered `runner.import.refusals`: all four savestate routes (PJM flag, PJM offset, BK2 `Core.bin.zst`, BK2 `StartsFromSavestate true`), every unsupported PJM controller code, the text flag, a control byte naming `Reset`, truncated and zero-byte inputs, an unreadable path, an unknown BK2 token, an active console control, `Platform GB`, a group-count mismatch, a malformed axis, ZIP64, encryption, method 12 and an oversized declared log.
- Replaced the five pairwise import/replay checks in `runner/main.c` with one count of `--inputs`, `--import-pjm`, `--import-bk2` and `--replay-movie`, refusing any pair at exit 2; the replay-specific refusals for `--bench`, `--load-state`, `--patch`, `--cheat`, `--boot` and `--stop-on` remain.
- Registered `runner.import.cli`: every source pair, each import twice, each import with no value, with `--probe`, and without `--frames`/`--exe`/`--bios`; `--record-movie` with an import writes `schway-movie 1`, and `--frames` above the imported movie's length runs.
- Added the NULL-path guard message `invalid importer argument` to both readers and unit cases for empty, zero-frame, overflow, width-overrun, empty-zip, group-count and above-maximum inputs, plus one-frame event counts for both formats.
- Kept `tests/runner/inventory.txt` bytewise sorted with the two new rows.

## Task Commits

Each task was committed atomically:

1. **Task 1: Prove savestate-anchored and malformed movies refuse by name** - `4ea81b87` (test)
2. **Task 2: One input source per run and the import CLI case** - `e6b9a923` (feat)
3. **Task 3: NULL guard message and edge/encoding unit coverage** - `e1fbc850` (fix)

## Files Created/Modified

- `runner/import.c` - the shared `invalid importer argument` NULL guard for both readers
- `runner/main.c` - the single input-source count and the narrowed replay-specific refusals
- `tests/runner/tests.cmake` - the `import_refusals` and `import_cli` cases and their registrations
- `tests/runner/test_import.c` - NULL, zero-frame, overflow, width, empty-zip, group-count and axis-maximum cases
- `tests/runner/inventory.txt` - the sorted `runner.import.cli` and `runner.import.refusals` rows

## Decisions Made

- The savestate check was already first in both readers after waves 1-2; this plan leaves the check where it is and proves all four detection routes end to end.
- The input-source count treats a replay exactly like the other sources, so one message covers every pair; the replay block keeps only the options that would replace or cut short the movie body.
- The movie-replay helper now accepts either refusal message for `--replay-movie` with `--inputs`, because the single count fires before the replay block.
- A record-width overrun is proven to stay a truncation naming the record data, never a different controller type.

## Deviations from Plan

None - plan executed as written. The plan's Task 1 source change was already satisfied by waves 1-2, so its delta is the end-to-end proof.

## Issues Encountered

- The first generated one-frame BK2 record carried two console values for a one-control console group, so the reader correctly refused it as a shifted record with trailing text. The generated record now matches the LogKey group widths.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- `runner.import.refusals`, `runner.import.cli` and `runner.import.unit` pass under the `ci` preset; the sibling `runner.import.pjm`, `runner.import.bk2` and `runner.movie.replay` cases still pass after the CLI refactor.
- 23-04 can document the refusal list and the one-input-source rule against the behaviour these tests pin.

## Self-Check: PASSED
