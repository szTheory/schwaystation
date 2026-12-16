---
phase: 23-bk2-and-pjm-import
plan: 02
subsystem: runner
tags: [bk2, movie-import, zip, runner, input-schedule, deterministic]
requires:
  - phase: 23-bk2-and-pjm-import
    provides: schway__import_pjm and the shared import-as-input-source seam
provides:
  - "--import-bk2 FILE as an ordinary validated input source"
  - "schway__import_bk2, a bounded BK2 zip and Input Log reader with named refusals"
  - "runner.import.bk2 whole-game sync and replay proof"
affects: [23-04]
actuals:
  tokens: 23962
  tasks: 3
  commits: 3
tech-stack:
  added: []
  patterns:
    - "A BK2 zip is read in memory: EOCD, central directory and local headers are bounds-checked, entries are matched by basename, and DEFLATE uses the vendored MIT tinfl."
    - "The Input Log LogKey is the contract: control names map to glyph bits and script-order axes by name, never by column position."
    - "Analog columns are width-detected once over the whole log and rescaled through one documented round-half-up formula."
key-files:
  created: []
  modified:
    - runner/import.h
    - runner/import.c
    - runner/main.c
    - tests/runner/test_import.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
key-decisions:
  - "Stored and DEFLATE entries both decode into a caller-owned buffer of exactly the declared size, using the central-directory sizes as authoritative for data-descriptor archives."
  - "A savestate entry is detected while walking the central directory, so it is named as a savestate before any size or compression refusal."
  - "The axis column is 0..65535 when any value in it exceeds 255, else 0..255; one formula (value * 255 + maximum / 2) / maximum serves both importers."
  - "A port group with an axis control becomes a dualshock port; a group without one becomes digital; an absent or empty group becomes no device."
requirements-completed: [MOVIE-03]
coverage:
  - id: D1
    description: "A stored or DEFLATE BizHawk BK2 movie drives the runner as its input schedule, re-timed to source record i before frame i+1, and records and replays the same frame, audio and state hashes."
    requirement: MOVIE-03
    verification:
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.bk2"
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.import\\.bk2$' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D2
    description: "Both documented BizHawk PSX control-name sets, symbol buttons, comma-bearing stick buttons, optional P1/P2 prefixes and both analog widths map by name and axis, proven against an equivalent native dualshock script."
    requirement: MOVIE-03
    verification:
      - kind: unit
        ref: "tests/runner/test_import.c#runner.import.unit"
        status: pass
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.bk2"
        status: pass
    human_judgment: false
  - id: D3
    description: "A savestate-anchored, encrypted, ZIP64, unsupported-method, oversized, unknown-token or active-console-control BK2 refuses before frame one with exit 9 and a message naming the feature or token."
    requirement: MOVIE-03
    verification:
      - kind: unit
        ref: "tests/runner/test_import.c#runner.import.unit"
        status: pass
      - kind: e2e
        ref: "tests/runner/tests.cmake#runner.import.bk2"
        status: pass
    human_judgment: false
duration: 35min
completed: 2026-12-15
status: complete
plan_head_before: b886873c035a274f64e72c9f4355cc2d7330cfe7
plan_head_after: 49fbc806b9f5fff8a29353128739adf3ceebbadd
---

# Phase 23 Plan 02: BK2 import as an input source Summary

**A BizHawk BK2 zip now drives an ordinary runner run: its name-mapped Input Log syncs the first-party playable fixture to the native `--inputs` frame, audio and state hashes, records a replayable movie, and refuses every unsupported container or control feature before frame one.**

## Performance

- **Duration:** 35 min
- **Started:** 2026-12-15T20:00:00Z (approximate)
- **Completed:** 2026-12-15T20:24:44Z
- **Tasks:** 3
- **Files modified:** 6

## Accomplishments

- Added `schway__import_bk2` to `runner/import.c`/`import.h`: a bounded in-memory zip reader (EOCD, central directory, local headers), stored and DEFLATE entries through the vendored MIT tinfl, savestate-entry detection, and the full named-refusal set.
- Parsed `Header.txt` (`Platform`, `StartsFromSavestate`) and `Input Log.txt` (`LogKey:` groups, `|` frame records), mapping both documented BizHawk PSX control-name sets, the symbol buttons, comma-bearing stick buttons and both analog widths onto the shared canonical input grammar.
- Wired `--import-bk2 FILE` through `runner/main.c` as an input source beside `--inputs` and `--import-pjm`, with pairwise refusals, the `--replay-movie` refusal, the probe and library-inventory guards, and the same pre-instance load and exit-status mapping as the PJM importer.
- Proved the whole path with `runner.import.bk2`: stored and DEFLATE movies, a current-name dualshock movie against an equivalent generated native script, the neutral/Cross/neutral first-edge and one-record-shift checks, record/replay hash equality, and hostile-zip and savestate refusals.
- Added direct unit coverage in `tests/runner/test_import.c` with a small stored-zip writer.

## Task Commits

Each task was committed atomically:

1. **Task 1: End-to-end "a stored BK2 movie drives a run"** - `95bbf83d` (feat)
2. **Task 2: DEFLATE, both control-name sets, analog width and named refusals** - `0c1c98ab` (feat)
3. **Task 3: Direct BK2 unit coverage** - `49fbc806` (test)

**Plan metadata:** committed after this summary (docs: complete plan)

## Files Created/Modified

- `runner/import.h` - the `schway__import_bk2` declaration and the two-format header comment
- `runner/import.c` - the BK2 zip reader, LogKey mapping, record parser, axis rescale and refusals
- `runner/main.c` - the option row, synopsis text, exclusivity, pre-instance load and input-source selection
- `tests/runner/test_import.c` - a stored-zip writer and direct BK2 mapping, axis, retiming and refusal cases
- `tests/runner/tests.cmake` - the `runner.import.bk2` case and registration, plus the miniz link for the hooked runner
- `tests/runner/inventory.txt` - the sorted `runner.import.bk2` row

## Decisions Made

- The reader gathers central-directory metadata first, refusing a savestate basename there so a savestate-anchored movie is named as such rather than as a size or method refusal.
- Stored entries require compressed and uncompressed sizes to agree; DEFLATE entries decode into a caller-owned buffer of exactly the declared uncompressed size and require the produced length to match.
- Deflate and the method allow-list landed with Task 1's decoder rather than being deferred, so Task 2's container delta was only the name tables and the expanded case; the tracer still committed the stored path first.
- The axis column is 0..65535 when any value in it exceeds 255, else 0..255, and `(value * 255 + maximum / 2) / maximum` is the only rescale.
- A test fixture's empty port-2 group (`#|`) produces `p2=.`, which is what makes the imported digital movie match the native `playable.inputs` state hash.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Linked the vendored inflater into the hooked runner target**
- **Found during:** Task 1
- **Issue:** `schwaystation-test-run-stop` compiles the runner sources (including `import.c`) but linked miniz only through `schwaystation_disc_image`'s private dependency, so `miniz_tinfl.h` was not on its include path and the tinfl symbol aliases were not defined for that target.
- **Fix:** Added `schwaystation_pbp_miniz` to that target's `target_link_libraries` in `tests/runner/tests.cmake`.
- **Files modified:** `tests/runner/tests.cmake`
- **Commit:** `95bbf83d`

## Issues Encountered

- The first generated fixture gave the BK2 a connected port-2 gamepad, so the imported state hash differed from the native `p2=.` run even though frame and audio matched. Encoding an empty port-2 group in the fixture made the latched controller state identical; the retiming itself was already correct.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- `runner.import.bk2`, `runner.import.pjm` and `runner.import.unit` pass under the `ci` preset; the runner, hooked runner and unit import targets build with the project warning flags.
- 23-04 can document `--import-bk2`, the two name sets, the axis formula and the refusal list against the behaviour these tests pin.

## Self-Check: PASSED
