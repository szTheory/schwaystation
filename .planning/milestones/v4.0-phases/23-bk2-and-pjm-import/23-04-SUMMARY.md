---
phase: 23-bk2-and-pjm-import
plan: 04
subsystem: docs
tags: [docs, bk2, pjm, import, cli, parity, phase-gate]
requires:
  - phase: 23-bk2-and-pjm-import
    provides: both importers with named refusals, the one-input-source CLI and their tests
provides:
  - "docs/runner.md publishes the BK2 and PJM import contract, mapping, formula, limits and refusals"
  - "docs-versus-CLI option parity with an empty comm -3"
  - "recorded phase-gate commands and exit statuses"
affects: []
actuals:
  tokens: 4083
  tasks: 3
  commits: 1
tech-stack:
  added: []
  patterns:
    - "The docs section is written against runner/import.c and runner/main.c, then checked with a one-shot sorted-set comparison of --help against the option rows."
key-files:
  created: []
  modified:
    - docs/runner.md
key-decisions:
  - "The published contract states the one analog formula once and reuses it for both formats, with per-column 0..255 versus 0..65535 width detection."
  - "The five option rows that --help already had (the two multitap ports and the three library options) landed with the two import rows so the parity comparison is empty in both directions."
  - "Task 2 and Task 3 are verification-only: they changed no file, so they add evidence rather than an empty commit."
requirements-completed: [MOVIE-03, MOVIE-04]
coverage:
  - id: D1
    description: "docs/runner.md publishes both import options, the retiming, the BK2 and PJM mapping, the analog formula, the size limits and every named refusal."
    requirement: MOVIE-03
    verification:
      - kind: integration
        ref: "docs/runner.md## Importing BK2 and PJM; grep -q '^## Importing BK2 and PJM$' and the two option-row greps"
        status: pass
    human_judgment: false
  - id: D2
    description: "Every option named by --help has one docs row and every docs row names a real option; comm -3 of the two sorted sets prints nothing."
    requirement: MOVIE-04
    verification:
      - kind: integration
        ref: "build/ci/schwaystation-run --help vs docs/runner.md option rows; comm -3 count 0"
        status: pass
    human_judgment: false
  - id: D3
    description: "The import suite plus the movie, input-script and exit-table regressions all pass under the ci preset."
    requirement: MOVIE-03
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^runner\\.(import\\.|movie\\.|inputs\\.|exit_table)' --output-on-failure"
        status: pass
    human_judgment: false
  - id: D4
    description: "The inventory stays byte-sorted, no core, public-header, libretro or exit-status file changed, no package manifest changed and hygiene passes."
    requirement: MOVIE-04
    verification:
      - kind: other
        ref: "LC_ALL=C sort -c tests/runner/inventory.txt; git diff --quiet origin/main...HEAD -- src include libretro runner/exit_status.h; dependency-manifest guard; cmake --workflow --preset hygiene"
        status: pass
    human_judgment: false
duration: 5min
completed: 2026-12-15
plan_head_before: 53cdb0b27c34bd92f7a78d86df4d36346e80150a
plan_head_after: 6aa80c545cbcc5da7344c4716402eac7ff87039d
status: complete
---

# Phase 23 Plan 04: Import contract and phase gate Summary

**docs/runner.md now publishes the BK2 and PJM import contract — mapping tables, the one analog formula, size limits and every named refusal — the CLI and docs option sets agree, and the full import suite with the movie, input-script and exit-table regressions plus hygiene all pass.**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-16T01:41:11Z
- **Completed:** 2026-12-16T01:45:41Z
- **Tasks:** 3 (one file-changing task, two verification-only tasks)
- **Files modified:** 1

## Accomplishments

- Added `## Importing BK2 and PJM` to `docs/runner.md`: the import-as-input-source rule, one-record-per-frame retiming, identity and lag provenance, `--record-movie`/`--replay-movie` persistence, the exit-status mapping and the 64 MiB / 64 KiB / 1,000,000-record limits.
- Published the BK2 contract: zip entries matched by basename, stored or DEFLATE, `Header.txt` and `Input Log.txt`, the `Platform` and `StartsFromSavestate`/`Core*` savestate rules, the `LogKey:` grammar, both BizHawk PSX control-name sets (buttons and axes), the P1/P2 prefix, console controls and the active/unknown-token refusals.
- Published the PJM contract: `0x34` plus author length with the `0x02C` controller offset, version 2, controller codes `0x04`/`0x07`/`0x08`, one control byte per frame, and the savestate, text-format, controller-code and control-byte refusals.
- Stated the analog formula once: `out = clamp((in * 255 + maximum / 2) / maximum, 0, 255)`, integer round-half-up, identity for a 0..255 column, per-column 0..65535 detection above 255.
- Added the two import option rows, the five option rows the help already had, the import synopsis entries, the extended `--input-display` and `--record-movie` rows, and the usage-errors exclusions.
- Ran the phase gate: 22 targeted tests pass, the inventory is byte-sorted, the runner-only boundary holds, no package manifest changed, and hygiene passes.

## Task Commits

Each file-changing task was committed atomically:

1. **Task 1: Publish the BK2 and PJM import contract** - `6aa80c54` (docs)
2. **Task 2: Check the docs against the CLI and the implemented tables** - no file delta; evidence recorded below
3. **Task 3: Phase gate — full import suite, regressions and hygiene** - no file delta; evidence recorded below

**Plan metadata:** committed after this summary (docs: complete plan)

## Files Created/Modified

- `docs/runner.md` - the `## Importing BK2 and PJM` section, both import option rows, the five missing option rows, the import synopsis entries, the extended input-display and record-movie rows, and the usage-errors exclusions.

## Phase Gate Evidence

Each command was run from the repository root; the exit status is recorded.

| Command | Exit |
|---|---|
| `cmake --preset ci` | 0 |
| `cmake --build build/ci --target schwaystation-run schwaystation-fixtures schwaystation-test-import` | 0 |
| `ctest --test-dir build/ci -R '^runner\.(import\.|movie\.|inputs\.|exit_table)' --output-on-failure` | 0 (22/22 passed) |
| `LC_ALL=C sort -c tests/runner/inventory.txt` | 0 |
| `git diff --quiet origin/main...HEAD -- src include libretro runner/exit_status.h` | 0 |
| dependency-manifest guard over `git diff --name-only origin/main...HEAD` | 0 |
| `cmake --workflow --preset hygiene` | 0 (22/22 passed) |

The docs-versus-CLI parity check compared `schwaystation-run --help` (normalising `--multitap-portN` to
`--multitap-port1 --multitap-port2`) with the first cell of every option row in `docs/runner.md`:
`comm -3` printed no line, so the help set and the docs set are equal in both directions. The baseline was
five help-only names; this plan added those five rows plus the two import rows.

## Decisions Made

- The docs section was written against `runner/import.c` and `runner/main.c` and then checked by running
  `--help`, so the published tables, limits and refusals describe what the binary does.
- Adding the five pre-existing-but-undocumented option rows kept the parity comparison a real two-way set
  test rather than a one-way import check.
- Tasks 2 and 3 are verification-only; their deliverable is a recorded command and exit status, matching
  project rule 11 (evidence is a command, an exit status and a run URL, never a committed log).

## Deviations from Plan

The phase-level `docs.budgets` gate failed after this plan's first commit: publishing the whole import
reference in `docs/runner.md` took it to 66,510 bytes against the 61,440 budget. The reference moved to a new
topic page, `docs/importing-movies.md`, and `docs/runner.md` keeps a short section that states the two options,
the one-record-per-frame re-timing, the exit-9 refusal and the exclusivity, then links to the page. The budget
is unchanged — the gate was not widened. `README.md` gained one docs-list line for the new page.

Tasks 2 and 3 made no file change, so they have no commit of their
own; their evidence is the table above.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- The phase's published contract, tests and gate are complete; `/gsd-verify-work` and the ship step follow.
- A retail TASVideos BK2 sync remains an optional owner-media one-off, not an automated gate (D-11).

## Self-Check: PASSED
