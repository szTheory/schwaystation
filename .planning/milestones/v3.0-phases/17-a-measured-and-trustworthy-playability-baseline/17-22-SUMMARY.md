---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "22"
subsystem: ci
tags: [BE32, critical-path, quality-registry, junit]
requires:
  - phase: 17
    provides: Matched monolithic control, reviewed two-lane candidate, and exact selector/workflow preflights
provides:
  - Exact matched complete-route two-lane critical-path measurement and preservation evidence
  - Evidence-based candidate selection, exact quality fingerprint, and completed TODO-052
affects: [phase-verification, ci-critical-path]
actuals:
  tokens: 9063
  tasks: 3
  commits: 3
plan_head_before: 57411cc952d7bbe0345eedf99e6bac645a9a1a4f
plan_head_after: d11cd0414ea224e9b48ac90a630e0e194d5bfc71
tech-stack:
  added: []
  patterns: [Exact-attempt CI DAG replay, preserved-input matched topology comparison]
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-22-SUMMARY.md
  modified:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-21-MEDIA-REVIEW.md
    - quality.json
    - .planning/todos/completed/052-be32-movie-test-shard.md
    - .planning/STATE.md
    - .planning/ROADMAP.md
key-decisions:
  - "Retain the broad/media candidate after exact matched inputs and a 2,485-second complete producer passed the unchanged 2,249–3,293 interval, 1,685 seconds below control."
  - "Refresh only the exact workload fingerprint; keep both numeric bounds unchanged and defer Phase 17 requirement closure to fresh verification."
patterns-established:
  - "A topology comparison is eligible only with exact runner/tool/input identity, complete required DAG, preserved reports and bytes, and an in-range unchanged comparator."
requirements-completed: []
coverage:
  - id: D1
    description: "Measured and reconciled the exact complete release-input PR route for the reviewed broad/media topology."
    verification:
      - kind: integration
        ref: "https://github.com/szTheory/schwaystation/actions/runs/46444103198"
        status: pass
      - kind: other
        ref: "scripts/ci-critical-path.sh exact-attempt replay; cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2485 -P tests/cmake/quality.cmake"
        status: pass
    human_judgment: false
  - id: D2
    description: "Independently reviewed the selected source, evidence, registry projection and completed TODO; fresh phase verification remains outstanding."
    verification:
      - kind: other
        ref: ".planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md#independent-final-review-and-cleanup-2026-11-30"
        status: pass
    human_judgment: false
duration: 93min
completed: 2026-11-30
status: complete
---

# Phase 17 Plan 22: Matched BE32 Topology Measurement Summary

**The reviewed broad/media route passed its exact matched comparison at 2,485 seconds, preserving all inputs and cases while improving the complete producer DAG by 1,685 seconds.**

## Performance

- **Duration:** about 93 minutes elapsed: approximately 40 minutes active and 53 minutes waiting. Hosted CI took 41 minutes 43 seconds; review and automation waits made up the remainder. Active/wait split is reconstructed from timestamps, not continuously timed.
- **Started:** 2026-11-30T14:40:37Z
- **Completed:** 2026-11-30T16:13:51Z
- **Tasks:** 3
- **Files modified:** 9 tracked paths, counting the TODO move as two paths.

## Accomplishments

- Rechecked the live PR/base/head/merge and exact reviewed-source digests, then made the one authorized fast-forward push. Automatic PR run [46444103198, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46444103198) completed all 23 required jobs successfully on the exact tested head, base, and merge.
- Confirmed 694 portable cases exactly once, partitioned 692 broad and 2 media; the merged JUnit identities equal the monolithic control. All media/OpenBIOS bytes and eight platform hash payloads matched the control, and actual image/tool logs matched every recorded version.
- Reproduced the exact 2,485-second producer and fingerprint `316ea0b45c7636b9d567d125e91a1de787fb7e3f0c5f4ebd84ae8333a19df13e`. The unchanged comparator passed inside the 2,249–3,293 interval; the matched monolithic control is 4,170 seconds. The bound and unrelated registry fields are unchanged.
- Completed TODO-052 and recorded the independent final review. The review returned no blocking findings. Removed Plan 17-22 scratch after verifying no task process remained; retained the ten-file shared control handoff.
- Refreshed the roadmap and state through this final plan summary. TUNE-10 remains for fresh phase verification to decide; this plan does not declare Phase 17 complete.

## Task Commits

1. **Task 1: Match and record the exact full PR candidate** — `18b6ba0e` (reviewed Markdown formatting correction required by the pre-push diff check), `55a6ea4f` (measurement and baseline evidence).
2. **Task 2: Select only the eligible candidate** — no source changes were needed; the reviewed broad/media files remained unchanged from Plan 17-21.
3. **Task 3: Reconcile the conditional metadata and review** — `d11cd041` (quality fingerprint, completed TODO record, and final review/cleanup evidence).

The pending TODO deletion is recorded with the supported guarded `--files-removed` path in the final metadata commit. The summary, STATE.md, and ROADMAP.md are committed together in that metadata commit.

## Files Created/Modified

- `17-MEASUREMENT.md` and `17-BASELINES.md` — exact preflight, route, producer, comparator, artifact, input, tool, resource and independent-review evidence.
- `quality.json` — only the exact workload fingerprint changed; both bounds remain 2,249 and 3,293.
- `.planning/todos/completed/052-be32-movie-test-shard.md` — preserved acceptance criteria and added matched completion evidence.
- `17-21-MEDIA-REVIEW.md` — replaced four trailing-space Markdown hard breaks with equivalent `<br>` formatting before the authorized push.
- `17-22-SUMMARY.md`, `STATE.md`, and `ROADMAP.md` — plan outcome, progress and next verification boundary.

## Decisions Made

- Keep the candidate because exact input/tool identity, complete route, test/artifact preservation and the unchanged numeric comparison all passed.
- Preserve the quality interval; the selected value is measured evidence, not grounds to widen or recenter a bound.
- Leave TUNE-10 out of `requirements-completed`; the root orchestrator performs fresh Phase 17 verification next.

## Deviations from Plan

**1. [Rule 3 - Blocking issue] Clean reviewed Markdown hard breaks before the required push.**
- **Found during:** Task 1 pre-push `git diff --check`.
- **Issue:** Four trailing-space Markdown hard breaks in the already reviewed Plan 17-21 evidence file made the required full diff check fail.
- **Fix:** Replaced them with equivalent `<br>` formatting without changing text or evidence.
- **Files modified:** `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-21-MEDIA-REVIEW.md`.
- **Verification:** The focused review digest was rechecked and `git diff --check origin/main` passed.
- **Committed in:** `18b6ba0e`.

## Issues Encountered

- The guarded commit helper skipped the deleted TODO path when it was listed under `--files`. No raw staging or commit was used. The final metadata commit uses the helper's supported `--files-removed` declaration.
- The first local producer replay attempt was rejected because the working checkout had advanced beyond the exact hosted head. The exact-head replay in a disposable local clone, with the refreshed registry copied in, exited 0 and reproduced the same producer result and fingerprint.

## Verification

- `cmake -DJUNIT=<merged exact-attempt reports> -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake` — exit 0; 694 tests exactly once.
- Exact-attempt `scripts/ci-critical-path.sh` replay — exit 0; `measured=2485`, fingerprint matched.
- `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2485 -P tests/cmake/quality.cmake` — exit 0, within unchanged bounds.
- Registry/schema, quality-controls, workflow disc-registration, 4,694-line budget, documentation budgets, source digest, and `git diff --check origin/main` checks — all exit 0.
- All 23 required hosted CI jobs passed; the companion Nightly's seven workload jobs passed and its PR-only report job skipped as expected.
- Independent final source/evidence review — no blocking findings.

## Next Phase Readiness

The measurement, candidate selection, quality fingerprint and TODO disposition are ready for fresh Phase 17 verification. The orchestrator owns that verification and the subsequent authorized ship/release flow. No push of this metadata head was made.

## Self-Check: PASSED

The summary file exists, and the recorded task commits `18b6ba0e`, `55a6ea4f`, and `d11cd041` are ancestors of the current HEAD. The shared control handoff and completed TODO path are present; the pending TODO deletion is explicitly included in the guarded metadata commit.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Completed: 2026-11-30*
