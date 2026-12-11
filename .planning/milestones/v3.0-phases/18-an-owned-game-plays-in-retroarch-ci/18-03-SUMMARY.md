---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "03"
subsystem: testing
tags:
  - ffmpeg
  - psxavenc
  - cmake
  - reproducibility
requires:
  - phase: 18-02
    provides:
      - Playable guest and owned media inputs that join the historical fixture comparison
  - phase: 18-09
    provides:
      - x86_64-targeted FFmpeg and psxavenc host tool route
provides:
  - Immutable 73-row historical media and fixture baseline with authenticated GitHub provenance
  - Independent A/B media and fixture reproduction with a revalidated parity receipt
  - FFmpeg source-cache invalidation when archive or target configuration identity is stale
affects:
  - 18-04
actuals:
  tokens: 5200
  tasks: 2
  commits: 2
commits: 2
plan_head_before: 11efc9c3672d174283cdda90829f39a710268de0
plan_head_after: 6b060b5fb6e904e49693682d53bfcb0f87b142e0
tech-stack:
  added: []
  patterns:
    - Reuse pinned source and build caches only when archive, target and configuration identities all match
    - Keep historical hashes and generated A/B media under separate immutable and task-owned roots
key-files:
  created:
    - tests/built/media-expected.txt
    - tests/fixtures/media_toolchain_controls.cmake
  modified:
    - cmake/FixtureMediaToolchain.cmake
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
key-decisions:
  - Re-extract the verified FFmpeg archive whenever source or configuration identity is stale because FFmpeg keeps architecture-specific object files in its source tree.
  - Preserve the historical hashes exactly; neither candidate output nor newly playable fixture paths can replace a missing or differing historical row.
requirements-completed:
  - PLAY-01
  - PLAY-02
coverage:
  - id: P03-01
    description: "FFmpeg source and install caches are reusable only for the exact pinned archive and host target configuration; stale architecture identity rejects reuse."
    requirement: PLAY-01
    verification:
      - kind: unit
        ref: "ctest --test-dir build/ci -R '^fixtures.media_toolchain.identity_cache$' --output-on-failure"
        status: pass
      - kind: integration
        ref: "cmake -DOUTPUT=build/phase18-media-tools/bin -DBUILD_ROOT=build/phase18-media-tools/encoder -P cmake/Psxavenc.cmake"
        status: pass
    human_judgment: false
  - id: P03-02
    description: "Two independent x86_64 media and fixture builds match all 73 authenticated historical hashes and each other, with a receipt that rechecks provenance and current inputs."
    requirement: PLAY-02
    verification:
      - kind: integration
        ref: "python3 tests/fixtures/media_generator.py tools/gen_disc.py --reproduce --encoder build/phase18-media-tools/bin/psxavenc --baseline tests/built/media-expected.txt --work-root build/phase18-media-parity --receipt build/phase18-media-parity/parity.json"
        status: pass
      - kind: integration
        ref: "python3 tests/fixtures/media_generator.py tools/gen_disc.py --verify-receipt --encoder build/phase18-media-tools/bin/psxavenc --baseline tests/built/media-expected.txt --work-root build/phase18-media-parity --receipt build/phase18-media-parity/parity.json"
        status: pass
      - kind: unit
        ref: "python3 tests/fixtures/media_generator.py tools/gen_disc.py"
        status: pass
    human_judgment: false
duration: 19 min
completed: 2026-12-01
status: complete
---

# Phase 18 Plan 03: Historical Media Parity Summary

**Pinned x86_64 media reconstruction now matches the authenticated historical fixture baseline across independent A/B builds.**

## Performance

- **Runtime/model:** Codex / GPT-6; exact root model ID unavailable. Independent review model ID was not exposed.
- **Duration:** About 19 minutes wall time, including the FFmpeg build and two A/B fixture builds.
- **Started:** 2026-12-01T14:38:36Z.
- **Completed:** 2026-12-01T14:57:01Z.
- **Tasks:** 2.
- **Files modified:** 7 implementation and evidence files.

## Accomplishments

- Imported 73 immutable SHA-256 rows from successful [historical CI run 46444103198](https://github.com/szTheory/schwaystation/actions/runs/46444103198), verifying attempt, head, job and artifact identities. The commit retains text hashes only; the archive, logs, media and generated fixtures remain under build storage.
- Rebuilt the pinned FFmpeg 8.0.3 and `psxavenc` closure for x86_64 on macOS ARM. The first build exposed ARM64 object reuse after a target-identity change; the helper now discards the source tree, install and nested build before re-extracting the verified archive.
- Added a registered CTest control that calls the production cache predicate and rejects a stale ARM64 identity or missing FFmpeg `config.h`.
- Independently generated and built A/B media and fixture trees. All 73 historical rows match A, B and the frozen baseline. The six new playable fixture paths match between A and B and remain outside the historical row count.
- Revalidated the retained receipt after all source changes. The final source fingerprint is `961aa96ec95fc4614ebb352c2895ca172240cd26a8900562a0ee2c5f39c6244b`.

## Verification Evidence

| Command | Result |
| --- | --- |
| Pinned FFmpeg/encoder build, `cmake -DOUTPUT=build/phase18-media-tools/bin -DBUILD_ROOT=build/phase18-media-tools/encoder -P cmake/Psxavenc.cmake` | Exit 0; FFmpeg 8.0.3, x86_64 Rosetta route |
| Historical artifact import command in `18-MEDIA-FLOW.md` | Exit 0; authenticated artifact and 73 baseline rows |
| `cmake --preset ci` | Exit 0; generated CTest inventory includes the cache regression |
| `ctest --test-dir build/ci -R '^fixtures.media_toolchain.identity_cache$' --output-on-failure` | Exit 0; 1/1 |
| `--reproduce` command in the plan and `18-MEDIA-FLOW.md` | Exit 0; A=B=baseline for all 73 rows |
| `--verify-receipt` command in the plan and `18-MEDIA-FLOW.md` | Exit 0; provenance, source, encoder, baseline and A/B checks passed |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` | Exit 0; 9/9 checks |
| `LC_ALL=C sort -c tests/fixtures/inventory.txt` and `git diff --check origin/main` | Exit 0 |

The receipt, historical import and A/B trees remain under `build/phase18-media-parity/` for Plan 04 to revalidate. Hosted cross-platform media production has not run yet; Plan 04 owns that proof.

## Task Commits

1. **Task 1: Reset stale FFmpeg source objects and test cache identity** — `7e3c1d0e` (`fix(18): discard stale FFmpeg source objects`).
2. **Task 2: Freeze the baseline and record parity evidence** — `6b060b5f` (`test(18): freeze historical media parity baseline`).

## Deviations and Issues

- The first FFmpeg build exited 1 because old ARM64 objects remained in the FFmpeg source tree. The cache predicate was tightened and the archive was re-extracted only after its SHA-256 check; the reviewed retry passed.
- The first configure after adding the regression test failed because its sorted inventory row was missing. The row was added, sorted, and the configure and registered CTest then passed.
- No hosted CI or owner hardware was required for this plan.

## Next Plan Readiness

Plan 18-04 can revalidate `build/phase18-media-parity/parity.json` before changing CI routing. No user action is required.

---
*Plan: 18-03*
*Completed: 2026-12-01*
