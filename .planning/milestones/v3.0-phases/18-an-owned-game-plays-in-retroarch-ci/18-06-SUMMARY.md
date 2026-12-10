---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "06"
subsystem: testing
tags:
  - retroarch
  - bsv
  - inputs
  - cmake
requires:
  - phase: 18-05
    provides:
      - Pinned RetroArch and finalized Matroska audio/video capture route
provides:
  - Bounded variable-length RetroArch BSV parser and canonical schedule transform
  - Gating input mapping controls and normal-disc MODE=game capture path
affects:
  - 18-07
  - 18-08
actuals:
  tokens: not measured
  tasks: 2
  commits: 1
tech-stack:
  added: []
  patterns:
    - Canonical runner input snapshots transformed only into validated BSV value fields
    - Synthetic parser and mapping controls for malformed, shifted, incomplete and legacy movies
key-files:
  created:
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-06-SUMMARY.md
  modified:
    - tests/retroarch/verify.py
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/config_controls.cmake
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CAPTURE-EVIDENCE.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
key-decisions:
  - Keep the canonical .inputs file as the only schedule authority and require a full expected BSV frame count.
  - Compare actual host and runner frames on both sides of the scheduled Cross edge; reject a one-frame-shifted host replay.
patterns-established:
  - BSV event IDs are mapped explicitly from runner symbols and normalized per port and frame
requirements-completed: []
coverage:
  - id: D1
    description: "Bounded BSV parsing and canonical schedule round trips reject malformed, shifted, incomplete, short and extra-edge movies."
    requirement: PLAY-01
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.]parsers|fixtures[.]playable[.]input_mapping)$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: D2
    description: "Normal-disc host frame and sample alignment is wired for exact capture and runner comparison; measured values await the pinned hosted run."
    requirement: PLAY-02
    verification:
      kind: integration
      ref: "Hosted pinned RetroArch MODE=game run in Plans 18-07/08; no exact-head run yet"
      status: unknown
    human_judgment: false
duration: Not measured
completed: 2026-12-03
status: complete
---

# Phase 18 Plan 06 Summary

**Canonical runner input schedules now transform into bounded RetroArch replay records with exact snapshot checks.**

## Performance

- **Duration:** Not measured across the saved and resumed work.
- **Completed:** 2026-12-03.
- **Tasks:** 2 implementation tasks.
- **Files changed:** 9, including the summary, evidence, review and state records.

## Task Commits

1. **Plan 18-06: BSV schedule transformation and host mapping path** — `1ed3108f`.

## Accomplishments

- Generalized the BSV parser to bounded variable frame counts and checkpoint sizes while retaining record, event, back-reference, completeness and terminator checks.
- Added the explicit 16-button runner-to-RetroArch mapping, canonical schedule transform and normalization commands. The transform changes only validated event-value bytes.
- Added `fixtures.playable.input_mapping` with coverage for all buttons, held and released states, wrong offsets, extra and missing edges, incomplete and truncated movies, invalid checkpoints, duplicate/unknown IDs, and the existing one-byte final-Cross control.
- Added `MODE=game`: it records a neutral normal-disc seed, derives the replay from `playable.inputs`, requires exact frame counts, captures the canonical run, compares adjacent edge frames against runner output, and rejects a one-frame-shifted host replay.

## Verification

| Command | Result |
| --- | --- |
| `LC_ALL=C sort -c tests/fixtures/inventory.txt` | Exit 0 |
| `python3 -I tests/retroarch/verify.py self-test` | Exit 0; parser and PCM controls passed |
| `cmake --preset ci` using the existing `build/ci/disc-media` | Exit 0; configure and generate completed in about 0.9 seconds |
| `ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.]parsers|fixtures[.]playable[.]input_mapping)$' --output-on-failure --no-tests=error` | Exit 0; 2/2 passed in 0.26 seconds |
| `git diff --check origin/main` | Exit 0 |

The local pinned RetroArch app could not initialize on this machine: `build/phase18-06-local/RetroArch.app/Contents/MacOS/RetroArch --version` exited 134 with SIGABRT in LaunchServices before core startup. The task-owned 519 MiB scratch directory was removed after the probe. This does not establish or invalidate the host mapping; the pinned macOS runner in CI remains the measurement environment.

## Review disposition

- WR-P06-01 is addressed by requiring the exact expected BSV frame count and testing a short movie that ends after the final scheduled event.
- WR-P06-03 is addressed by deleting the neutral screenshot before the seed run.
- WR-P06-02 now has a host-side frame comparison at the scheduled edge and a one-frame-shifted RetroArch replay control. Its actual mapping remains unproven until the combined hosted run succeeds; no numeric frame or sample offset is claimed here.

## Deviations and Issues

- Extended `tests/retroarch/config_controls.cmake` so its existing digital-device assertion covers the new `MODE=game` path as well as `game-av-capture`.
- The hosted capture and measured frame/sample mapping are intentionally carried into Plans 18-07/08. This plan does not complete PLAY-01 or PLAY-02 at phase level.

## Next Phase Readiness

Plan 18-07 can wire two isolated `MODE=game` runs into the RetroArch job and add the exact result comparator. Keep the numeric host mapping pending until the selected hosted head proves both adjacent runner frames and rejects the shifted replay.

---
*Phase: 18-an-owned-game-plays-in-retroarch-ci*
*Completed: 2026-12-03*
