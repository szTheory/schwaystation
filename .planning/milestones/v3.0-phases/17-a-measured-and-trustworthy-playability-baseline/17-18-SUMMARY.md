---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "18"
subsystem: disc-media
tags: [python, xa, form2-edc, fixture-testing]
requires:
  - phase: 17-17
    provides:
      - Exact monolithic control and reproduced XA padding/EDC mismatch
provides:
  - Deterministic raw XA Form 2 padding and EDC normalization with regression coverage
affects:
  - Plan 17-19 fresh matched measurement
  - TODO-052 timing disposition
actuals:
  tokens: 4612.5
  tasks: 2
  commits: 3
plan_head_before: 444a050baf1a163faecef407b27694bfb30c9ac0
plan_head_after: b2f5c4396eefaf61d8054eb8ba13b6d4b498cede
tech-stack:
  added: []
  patterns:
    - Normalize Form 2 padding before recomputing EDC after encoder finalization and coding-byte repair.
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-18-XA-REVIEW.md
  modified:
    - tools/gen_disc.py
    - tests/fixtures/media_generator.py
    - tests/fixtures/tests.cmake
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
key-decisions:
  - Preserve encoder EOF bits and all 2304 audio bytes while zeroing the 20 padding bytes and recalculating EDC.
  - Keep quality.json, TODO-052, workflow topology, and the 3293-second ceiling unchanged pending Plan 17-19.
requirements-completed: []
coverage:
  - id: xa-form2-normalization
    description: Generated XA sectors have deterministic zero padding and recomputed EDC while preserving subheader and audio bytes.
    requirement: TUNE-10
    verification:
      - kind: unit
        ref: tests/fixtures/media_generator.py#test_normalization_canonicalizes_padding_edc_and_preserves_payload
        status: pass
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^fixtures\\.disc\\.media_normalize$' --no-tests=error"
        status: pass
      - kind: integration
        ref: "Two local generations with build/ci/pins/psxavenc-bin/psxavenc; media and manifests byte-identical"
        status: pass
    human_judgment: false
runtime: Codex / OpenGSD; executor model gpt-6-luna
duration: 27min
completed: 2026-11-30
status: complete
---

# Phase 17 Plan 18: deterministic XA padding and EDC normalization

**Generated XA Form 2 sectors now have zeroed padding and independently checked EDCs, while encoder EOF flags and audio bytes remain intact.**

## Performance

- **Duration:** about 27 minutes active; no hosted wait
- **Started:** 2026-11-30T08:25:54Z
- **Completed:** 2026-11-30T08:52:28Z
- **Tasks:** 2
- **Files changed:** 5
- **Runtime/model:** Codex/OpenGSD, executor gpt-6-luna

## Accomplishments

- Expanded the existing `fixtures.disc.media_normalize` regression to cover all 20 padding bytes, stale EDCs, EDC range/order/endian, payload and subheader preservation, EOF bits, idempotence, malformed inputs, and later-sector atomicity.
- Normalized padding and recomputed EDC after the coding-byte correction, after the encoder process has finalized output, and before coverage validation and media manifest creation.
- Independently reviewed the exact implementation revision; the review found no issues.
- Repeated local generation with the available pinned encoder. Both manifests validated, and `cdda.wav`, `movie.str`, `xa.xa`, and `media.sha256` matched byte-for-byte.

## Task Commits

1. **Task 1 RED:** `cf32522b` — failing deterministic XA normalization regression and unchanged CTest name.
2. **Task 1 GREEN:** `c5f56e06` — normalize Form 2 padding and recompute EDC.
3. **Task 2:** `b2f5c439` — record independent review and local verification evidence.

## Files Created/Modified

- `tools/gen_disc.py` — zeroes the 20-byte padding region and stores a recomputed little-endian Form 2 EDC.
- `tests/fixtures/media_generator.py` — adds the independent EDC-oracle regression and malformed-input controls.
- `tests/fixtures/tests.cmake` — keeps the existing selector and updates only its fault-prevented comment.
- `17-18-XA-REVIEW.md` — records the independent source review at the exact source revision.
- `17-MEASUREMENT.md` — records RED/GREEN, review, final focused checks, local encoder equality, and limitations.

## TDD Gate Compliance

- **RED:** `python3 tests/fixtures/media_generator.py tools/gen_disc.py` exited 1 on the planned target assertion against the old producer; the malformed-input/atomicity test passed. `gsd_run check tdd-red-evidence .gsd/tdd-evidence/17-18/red.json --raw` returned `RED_EVIDENCE_OK` (exit 0), and semantic inspection confirmed an assertion failure rather than a setup or load failure.
- **GREEN:** The same command passed after the producer change (exit 0); both tests passed.
- **Commits:** RED `cf32522b` preceded GREEN `c5f56e06`.

## Verification

| Check | Result |
| --- | --- |
| Post-review Python regression | Passed, 2/2 unittest cases. |
| Existing CTest selector with `--no-tests=error` | Passed, 1/1 `fixtures.disc.media_normalize`. |
| Repository-check line budget | 4,692 lines under the 4,694 cap. |
| Quality schema | Passed; bounds unchanged. |
| Diff check against `origin/main` | Passed. |
| Two local encoder generations and media coverage validation | Passed; all three media files and both manifests matched. |
| Shell syntax and Python AST validation | Passed. CMake `-P` has no sanctioned parse-only mode; both scripts were run and passed as behavior checks. |
| Independent source review | Clean; no findings. |

All checks were local; no hosted run URL applies. The local media comparison establishes repeated-output equality for the available encoder build, not a topology win or hardware-tested padding semantics. `quality.json`, TODO-052, the topology, and its ceiling remain unchanged. TUNE-10 remains open for the fresh matched comparison in Plan 17-19.

## Deviations from Plan

None. The existing test name and CTest registration remain unchanged.

## Issues Encountered

The sandbox initially denied GSD staging because `.git` was read-only. The exact guarded GSD commit operation was approved for the listed files; all three commits used `gsd_run query commit`, and no raw Git commit was used.

## User Setup Required

None.

## Next Phase Readiness

Plan 17-18's dependency is satisfied for Plan 17-19. Deterministic generated XA output and focused local evidence are ready for the fresh matched measurement. TUNE-10 remains open until that comparison and Phase 17 verification.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Completed: 2026-11-30*

## Self-Check: PASSED

Summary and review files exist; all five planned source/evidence files exist; RED, GREEN, and evidence commits are ancestors of the current branch head.
