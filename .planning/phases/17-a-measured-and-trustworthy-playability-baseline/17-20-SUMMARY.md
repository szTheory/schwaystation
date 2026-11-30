---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "20"
subsystem: ci-measurement
tags: [github-actions, be32, junit, quality, topology]
requires:
  - phase: 17-19
    provides:
      - Fresh monolithic control with original run-local inputs and hosted image/tool identity
provides:
  - Matched full-route BE32 topology comparison and evidence-selected monolithic source
affects:
  - TUNE-10
  - Phase 17 verification
  - CI release route
actuals:
  tokens: 6168.25
  tasks: 3
  commits: 3
plan_head_before: 49d0cc6bc487b89740fcc92ee57657ad50aeba29
plan_head_after: 5fb92515e949de0e95c13ab62a6104cce91a27c8
tech-stack:
  added: []
  patterns:
    - Compare exact original fixture bytes, portable JUnit identity, hosted tools, and complete producer DAG before selecting a CI topology.
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-20-SPLIT-REVIEW.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-20-SUMMARY.md
  modified:
    - .github/workflows/ci.yml
    - scripts/ci-critical-path.sh
    - tests/cmake/quality_controls.cmake
    - tests/cmake/workflows.cmake
    - docs/testing.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BE32-REVIEW.md
    - .planning/todos/pending/052-be32-movie-test-shard.md
key-decisions:
  - Keep the monolithic BE32 job: the matched split completed the full route faster, but its exact 2,128-second producer result failed the unchanged 2,249-second floor.
  - Preserve the quality bounds and fingerprint, leave TODO-052 pending, and do not request another candidate run.
patterns-established: []
requirements-completed: []
coverage:
  - id: matched-topology-selection
    description: The exact matched comparison rejected the split and restored the reviewed monolithic topology while preserving the quality bounds and open TUNE-10 gap.
    requirement: TUNE-10
    verification:
      - kind: integration
        ref: https://github.com/szTheory/schwaystation/actions/runs/46406715785
        status: pass
      - kind: other
        ref: cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2128 -P tests/cmake/quality.cmake
        status: fail
    human_judgment: false
runtime: Codex/OpenGSD 1.23.0; executor model gpt-6-luna
duration: 86min
completed: 2026-11-30
status: complete
---

# Phase 17 Plan 20: matched BE32 topology comparison

**The exact split candidate shortened the complete CI DAG, but its 2,128-second result fell below the unchanged quality floor, so the reviewed monolithic source remains selected.**

## Performance

- **Duration:** Approximately 86 minutes observed from the first plan-owned temporary directory through final evidence preparation; this includes the 36-minute candidate CI wait. The plan did not capture a start marker.
- **Started:** Approximately 2026-11-30T10:58:05Z, inferred from the first plan-owned scratch directory timestamp.
- **Completed:** 2026-11-30.
- **Tasks:** 3.
- **Files modified:** Four workflow/timing files were temporarily selected and then restored; five evidence/documentation files remain changed from the plan baseline.
- **Runtime/model:** Codex/OpenGSD 1.23.0; executor model gpt-6-luna.

## Accomplishments

- Restored the four-file split patch only from the pinned candidate reference and obtained an independent focused review of that frozen patch against the current normalized inputs and full release-input route. Review result: no blockers, warnings, or information findings. The review is recorded in [17-20-SPLIT-REVIEW.md](17-20-SPLIT-REVIEW.md).
- Pushed the reviewed source once to existing PR [#50](https://github.com/szTheory/schwaystation/pull/50). The automatic [CI run 46406715785, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46406715785) completed all 24 expected jobs successfully; no dispatch, retry, or additional candidate request was made.
- Established candidate/control equality: all three media files and manifest, both OpenBIOS images, all eight platform hash files, the exact 694 portable JUnit case names/classnames/statuses, and the observed hosted image and tool versions matched. The three candidate reports had exact 692/1/1 broad/audio/movie ownership with no missing, extra, duplicate, failed, errored, or skipped cases.
- The authoritative candidate producer was 2,128 seconds (`cfcca04a3094b68b71fd3f5485608ec91f02b3a30257df39f396dfdf3af0be4c`), against the 4,170-second fresh control (`2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`). The complete candidate DAG was 2,042 seconds shorter, but the unchanged comparator returned exit 1 because 2,128 is 121 seconds below the 2,249-second floor. The candidate therefore does not meet the plan's keep criterion.
- Restored only the four topology/timing files byte-for-byte to control head `b0acf015ab14dce612af0dbed8ff90167c6b22bf`. Updated the guide and evidence to retain the monolithic topology, kept TODO-052 pending, and left `quality.json` and its workload fingerprint unchanged. The selected source restoration is local; the pushed PR head remains the measured candidate until the orchestrator runs the required final changed-head route.
- The automatic [Nightly run 46406716018](https://github.com/szTheory/schwaystation/actions/runs/46406716018) completed its seven workload jobs successfully. Candidate and Nightly queues, occupancy, complete DAG and workflow elapsed time are recorded separately in [17-MEASUREMENT.md](17-MEASUREMENT.md); no workflow elapsed time was substituted for the producer metric.
- Removed both plan-owned temporary artifact directories after recording the evidence. The shared control directory `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731` remains intact for the orchestrator to verify and remove.

## Task Commits

1. **Task 1: Restore and independently review the exact split** — `c536bdfef69d3bb1930c889b36a933d4c0bc1314` (`chore(17-20): restore reviewed BE32 split candidate`).
2. **Task 2: Measure the fresh candidate and prove original input equality** — `266c92f6` (`docs(17-20): record matched split measurement rejection`).
3. **Task 3: Keep the supported topology and reconcile eligible metadata** — `5fb92515` (`chore(17-20): keep monolithic topology after measurement`).

## Commands and Outcomes

| Command/check | Exit | Outcome |
| --- | ---: | --- |
| Exact sanitized PR `act --dryrun` route and cheap workflow, source, quality, documentation, line-budget, and whitespace preflights | 0 | The candidate route and local controls passed before the single source-bearing push; evidence and command details are in [17-MEASUREMENT.md](17-MEASUREMENT.md). |
| `git diff --exit-code b0acf015ab14dce612af0dbed8ff90167c6b22bf -- .github/workflows/ci.yml scripts/ci-critical-path.sh tests/cmake/quality_controls.cmake tests/cmake/workflows.cmake` | 0 | All four selected files are byte-identical to the monolithic control source. |
| <code>cmake -DJUNIT=/private/tmp/schwaystation-phase17-plan20-task2.ZP14D7/merged-candidate-junit.xml -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake</code> | 0 | The unchanged checker accepted the merged exact-run report: 694 portable cases. Independent comparison confirmed the exact control name/classname/status map. The removed task directory is retained only here as provenance; artifacts are not needed to rerun this check. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2128 -P tests/cmake/quality.cmake` | 1 (expected) | The exact candidate producer is below the unchanged 2,249-second floor; no bound was widened. Candidate producer job [141825774086](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141825774086). |
| `task_tmp=$(mktemp -d /private/tmp/schwaystation-phase17-final-check.XXXXXX) && trap 'rm -rf "$task_tmp"' EXIT HUP INT TERM && cmake "-DROOT=$PWD" "-DBIN=$task_tmp/quality" -P tests/cmake/quality_controls.cmake && cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake && cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake && cmake "-DROOT=$PWD" -P tests/cmake/budgets.cmake && git diff --check origin/main` | 0 | Final selected-source controls passed; repository-check code measured 4,692/4,694 lines, and documentation remained within its byte cap. |
| Read-only Actions API run/job/artifact/log retrieval and artifact ZIP digest checks | 0 | Exact candidate attempt, 24 successful jobs, API artifact digests, and hosted evidence are recorded in [17-MEASUREMENT.md](17-MEASUREMENT.md); CI run [46406715785](https://github.com/szTheory/schwaystation/actions/runs/46406715785). |

The candidate CI workflow took 2,148 seconds end-to-end; it used 9,752 raw runner-seconds and had 74 seconds summed queue wait (23-second maximum, 2-second median). The complete producer DAG was 2,128 seconds. The Nightly route took 911 seconds end-to-end, 1,252 raw runner-seconds and 17 seconds summed queue wait; its producer path was 907 seconds. The Actions timing API reported 0 billable milliseconds for both runs; runner CPU/load is unavailable. These measurements and the matched raw digests are detailed in [17-MEASUREMENT.md](17-MEASUREMENT.md).

## Decisions Made

- Reject the split under the existing quality rule even though its complete DAG is shorter; the exact numeric comparator is binding and its lower bound remains 2,249 seconds.
- Keep the monolithic source, unchanged quality fingerprint and bounds, and pending TODO-052. Do not run another candidate in this plan. Fresh Phase 17 verification and the final changed-head PR route remain for the orchestrator.
- Leave the shared control scratch directory for orchestrator-owned verification and cleanup.

## Deviations from Plan

None. The measured result followed the plan's explicit rejection path. The expected comparator exit 1 is not a test or implementation failure.

## Issues Encountered

- `gh run view --log` could not write its user cache in the sandbox. Exact logs were retrieved through the read-only Actions API instead, with no evidence gap.
- A process-table inspection was denied by the sandbox (`ps: operation not permitted`). All local tool calls had returned, both hosted runs were terminal, no task-owned execution session remained, and task-owned temporary artifact directories were removed and verified absent.

## Next Phase Readiness

The source selection and matched comparison are complete, but TUNE-10 remains open because the fresh monolithic control is above the unchanged ceiling and the candidate is below the unchanged floor. The orchestrator owns the shared scratch cleanup, final selected-head CI route, and fresh Phase 17 verification. No owner hardware action is required.

## Self-Check: PASSED

- This summary file exists and is readable.
- All three task commits are ancestors of the plan head recorded above.
- The four restored topology files match the monolithic control revision.
- `quality.json` has no plan diff.
- Plan-owned candidate artifact directories are absent; shared control scratch remains present.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Completed: 2026-11-30*
