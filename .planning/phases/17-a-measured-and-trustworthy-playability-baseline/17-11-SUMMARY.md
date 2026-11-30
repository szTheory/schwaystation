---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "11"
subsystem: testing-and-documentation
tags: [quality-baselines, hosted-ci, WASI, timing]
requires:
  - phase: 17-a-measured-and-trustworthy-playability-baseline
    provides: Existing quality registry, comparator controls, and Phase 17 measurement baseline
provides:
  - Three exact hosted linked-WASI results and an exact point-bound reconciliation
  - Exact PR critical-path provenance, retained run-2 baseline, and run-3 discrepancy evidence
  - Current measurement handoff with TUNE-10 intentionally unresolved for final phase verification
affects: [phase-17-verification, quality-baselines]
actuals:
  tokens: 13215
  tasks: 2
  commits: 3
tech-stack:
  added: []
  patterns: [preserve existing interval and fingerprint on mismatched out-of-range producer, synthetic fingerprint mismatch uses isolated temporary registry]
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-11-SUMMARY.md
  modified:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-DELIVERY-EVIDENCE.md
    - tests/cmake/quality_controls.cmake
    - quality.json
key-decisions:
  - "Tighten size.wasm to the repeated exact hosted producer result of 1,014,665 bytes; retain the distinct 1,014,617-byte local observation separately."
  - "Keep ci.critical_path_s at 2,249–3,293 seconds with run-2 fingerprint 453c9901… because run 3 is both mismatched and 2,494 seconds above the ceiling."
  - "Leave TUNE-10 open for scoped follow-up and orchestrator phase re-verification."
patterns-established:
  - "Synthetic unbaselined timing tests use a temporary registry with a known mismatched fingerprint, independent of the live baseline."
requirements-completed: []
coverage:
  - id: D1
    description: "The exact hosted linked-WASI producer repeated 1,014,665 bytes and the registry point bound matches it."
    requirement: TUNE-10
    verification:
      - kind: integration
        ref: "https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857"
        status: pass
      - kind: unit
        ref: "cmake -DQUALITY=quality.json -DMETRIC=size.wasm -DMEASURED=1014665 -P tests/cmake/quality.cmake"
        status: pass
    human_judgment: false
  - id: D2
    description: "Run 3 timing remains unresolved: 5,787 seconds is unbaselined against the stored fingerprint and exceeds the retained ceiling."
    requirement: TUNE-10
    verification:
      - kind: integration
        ref: "https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591"
        status: fail
      - kind: unit
        ref: "cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5787 -P tests/cmake/quality.cmake"
        status: fail
    human_judgment: false
duration: 216min
completed: 2026-11-28
status: complete
commits: 3
plan_head_before: 1ab798d398d6317218927b5a6beef5fa692e4b8a
plan_head_after: e3079fab84d9b6712e93e0745d67f231b229148b
---

# Phase 17 Plan 11: Exact quality measurement reconciliation summary

**The hosted WASI byte bound now matches three exact runs; the out-of-range Run 3 timing remains visible without changing its supported interval or Run 2 fingerprint.**

## Performance

- **Duration:** 3h 36m elapsed, including asynchronous hosted CI waits
- **Started:** 2026-11-28T16:54:50Z
- **Completed:** 2026-11-28T20:30:23Z
- **Tasks:** 2
- **Files modified:** 5
- **Runtime/model:** Codex / OpenGSD executor, GPT-6 Luna xhigh

## Accomplishments

- Recorded complete PR run provenance and exact WASI and timing output for three attempt-1 workflow runs.
- Tightened `size.wasm` to the repeated exact hosted measurement 1,014,665 bytes; kept the 1,014,617-byte local result as a separate toolchain observation.
- Preserved the `ci.critical_path_s` interval and Run 2 fingerprint after Run 3 measured 5,787 seconds on a different fingerprint, 2,494 seconds above the ceiling.
- Compared Run 2 and Run 3 CTest counts, total and slow-case times, runner image/compiler, runner IDs/regions, and other job durations. The same 694 tests and compiler/image ran; CPU-heavy tests broadly slowed. Host CPU load is not exposed, so no cause is attributed.
- Fixed the synthetic unbaselined quality-control case so it uses a temporary registry with an explicit mismatched fingerprint instead of depending on the live `quality.json` value.
- Replayed exact local metric comparisons, registry controls, timing controls, line budgets, and whitespace checks. The Run 3 timing comparator rejects the out-of-range result as expected.

## Task Commits

1. **Task 1: Capture the completed supported producer and its actual workload** — `75cb3d28` (`docs(17-11)`).
2. **Task 2: Apply only supported tightening ratchets and reconcile the verification handoff** — `946f15e0` (`chore(17-11)`).
3. **Task 2 follow-up: Keep timing controls baseline-independent** — `e3079fab` (`fix(17-11)`).

The plan commit count is measured from `plan_head_before` and excludes the separate summary/roadmap metadata commit.

## Files Created/Modified

- `quality.json` — exact WASI point bound and dated provenance for the supported Run 2 observation and unresolved Run 3 timing.
- `tests/cmake/quality_controls.cmake` — stable synthetic workload-fingerprint mismatch case.
- `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md` — exact run/job metadata, WASI bytes, timing output, CI occupancy comparison, local checks, and unresolved discrepancy.
- `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md` — updated producer dispositions, retaining timing bounds and stored fingerprint.
- `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-DELIVERY-EVIDENCE.md` — TUNE-10 disposition reflects current exact evidence and remains open.

## Verification Evidence

- `jq -e . quality.json` — exit 0.
- Exact `size.wasm` comparator at 1,014,665 — exit 0.
- Exact Run 2 timing comparator at 2,761 — exit 0.
- Exact Run 3 timing comparator at 5,787 — exit 1 as expected above the 3,293-second ceiling.
- `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` — exit 0.
- `cmake -DROOT=$PWD -DBIN=/private/tmp/schwaystation-phase17-plan11-20261128/quality -P tests/cmake/quality_controls.cmake` — exit 0.
- Repository-check budget — exit 0 at 4,694 lines; RetroArch budget — exit 0 at 300 lines.
- `git diff --check origin/main` — exit 0.
- Run 3 [Actions workflow](https://github.com/szTheory/schwaystation/actions/runs/46176626003) — attempt 1, exact PR head, successful required gates. The exact timing job and run-2/3 CTest comparison are documented in `17-MEASUREMENT.md`.

## Decisions Made

- Keep the exact WASI hosted value as a point bound because it repeated in three current producer jobs; preserve the separate local measurement provenance.
- Keep the Run 2 PR timing fingerprint and interval because Run 3 is out of range and its producer explicitly reports a mismatch. Do not claim the run-2 value is a Run-3 pass.
- Leave TUNE-10 open. The discrepancy and bounded evidence are ready for the orchestrator's final Phase 17 verification and any narrowly scoped follow-up.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking issue] Made the synthetic unbaselined timing control independent of the live registry fingerprint**

- **Found during:** Task 2 local quality-control replay.
- **Issue:** The control copied the current `quality.json` baseline, so after refreshing its fingerprint the purported unbaselined sample was actually matched and rejected below the floor.
- **Fix:** The control now writes a task-temporary registry copy with only the workload fingerprint replaced by a valid, explicitly different 64-hex value.
- **Files modified:** `tests/cmake/quality_controls.cmake`.
- **Verification:** The complete registered quality-control script passed against the current registry; the changed workload input was included in authorized Run 3.
- **Committed in:** `e3079fab`.

**Total deviations:** 1 auto-fixed (Rule 3).
**Impact on plan:** The synthetic mismatch control now preserves its intended case across future baseline updates; Run 3 supplies exact evidence for the changed workload and the full route passed.

## Issues Encountered

Run 1 failed its title gate and skipped the timing producer; the title was corrected after the run completed. Run 2 produced the exact in-range timing value and supported fingerprint. The authorized timing-control repair required one new full current-head run; its Run 3 timing was outside range and used a mismatching fingerprint. The active timing bound was preserved, and the discrepancy is documented with the measured BE32 slowdown and unavailable host-load data.

## User Setup Required

None.

## Next Phase Readiness

The plan artifacts and local controls are complete. TUNE-10 remains open because the latest exact-head timing does not match the stored fingerprint and is above the ceiling. The orchestrator should run final Phase 17 re-verification after its review; no user action, push, merge, release, ship, or later phase is needed for this handoff.

## Self-Check: PASSED

The three task commits are ancestors of HEAD, the summary artifact exists, and all listed local check outcomes were collected. The orchestrator owns the pending `STATE.md` update and final phase verification.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Completed: 2026-11-28*
