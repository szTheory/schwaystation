---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "19"
subsystem: ci-measurement
tags: [github-actions, be32, junit, artifacts, quality]
requires:
  - phase: 17-18
    provides:
      - Reviewed deterministic XA padding and EDC normalization
provides:
  - Fresh full-route monolithic control with preserved raw inputs and exact hosted tool identity for Plan 17-20
affects:
  - Phase 17 Plan 17-20
  - TUNE-10 controlled comparison
actuals:
  tokens: 5126
  tasks: 2
  commits: 2
plan_head_before: b0acf015ab14dce612af0dbed8ff90167c6b22bf
plan_head_after: 4933aa7cb7a8a0aa04975c51b41ea6e0a8c57841
tech-stack:
  added: []
  patterns:
    - Preserve exact hosted producer inputs, API artifact digests, test-name set, image and tool versions as a controlled-run handoff.
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-19-SUMMARY.md
  modified:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BE32-REVIEW.md
key-decisions:
  - Keep the 2,249–3,293 second range, stored fingerprint and TODO-052 unchanged; record the 4,170-second observation as an out-of-range control only.
  - A complete control outside the numeric range remains eligible as Plan 17-20's exact input reference when route, artifacts, coverage and image/tool metadata are complete.
patterns-established: []
requirements-completed: []
coverage:
  - id: monolithic-control
    description: The full 22-job monolithic pull-request run and its original inputs, image/tools, test names and producer result are captured for a controlled comparison.
    requirement: TUNE-10
    verification:
      - kind: integration
        ref: https://github.com/szTheory/schwaystation/actions/runs/46387041731
        status: pass
    human_judgment: false
  - id: control-quality-range
    description: The exact 4,170-second result is recorded and remains outside the unchanged 3,293-second ceiling; TUNE-10 stays open.
    requirement: TUNE-10
    verification:
      - kind: other
        ref: cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake
        status: fail
    human_judgment: false
runtime: Codex/OpenGSD 1.23.0; executor model gpt-6-luna
duration: 33min
completed: 2026-11-30
status: complete
---

# Phase 17 Plan 19: fresh monolithic control summary

**The deterministic monolithic source completed the full hosted PR route at 4,170 seconds, with its exact media, OpenBIOS, JUnit, hashes, runner image and tools retained for Plan 17-20.**

## Performance

- **Duration:** about 33 minutes active/non-hosted (plan estimate 25 min); the required hosted CI run waited 69 minutes 48 seconds and total elapsed time was about 103 minutes. The automatic Nightly run overlapped.
- **Started:** approximately 2026-11-30T08:53:45Z, nearest persisted source revision timestamp; a separate executor start marker was not retained.
- **Completed:** 2026-11-30T10:36:33Z.
- **Tasks:** 2.
- **Files modified:** 2 evidence reports.
- **Runtime/model:** Codex/OpenGSD 1.23.0; executor model gpt-6-luna.

## Accomplishments

- Pushed the already-reviewed source once to existing draft [PR #50](https://github.com/szTheory/schwaystation/pull/50); its automatic [CI run 46387041731, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46387041731) completed successfully. It used head `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and merge checkout `35db0713604ea41e01d21a0618c796c4d82438b3`.
- All 22 required unique job names and runner labels succeeded, including the full 4,124-second BE32 job, all six platform builds, hash equality, [RetroArch job 141750199578](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141750199578), [rehearsal job 141750199423](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141750199423), [cleanup job 141753056798](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141753056798), and [CI required job 141776649115](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141776649115). The full job table, labels, timings and URLs are in [17-MEASUREMENT.md](17-MEASUREMENT.md).
- The exact CI producer returned 4,170 seconds with fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`. Its route was `heavy=true`, `CI_CALLED=false`, `release_inputs=true`. The exact quality comparator exited 1 because the value is above the unchanged 3,293-second ceiling. This is a complete input control, not a bound pass or topology result.
- Preserved the exact run-local media, both OpenBIOS images, the 694-test JUnit report, and all eight platform/BE32 hash artifacts. Their API digests, per-file hashes, unique sorted test-name digest, and hosted image/compiler/QEMU/libav/encoder versions are recorded in [17-MEASUREMENT.md](17-MEASUREMENT.md) and the candidate contract in [17-BE32-REVIEW.md](17-BE32-REVIEW.md).
- Confirmed Plan 17-20's concrete precondition passes: complete route, exact source revision, raw input and metadata handoff are available. The recorded control value is outside range; Plan 17-20 must still require its candidate to pass the unchanged comparator and all input-equality checks.

The authoritative producer path was `changes` 9 s → `openbios` 30 s → `be32` 4,124 s → `hash-equality` 7 s = **4,170 s**. The other full required route, including all repeated platform-build work, rehearsal and cleanup, measured 1,548 s. The CI run took 4,188 seconds end-to-end, totaled 10,045 raw runner-seconds across 22 jobs, and had 45 seconds summed queue time (5-second maximum, 2-second median). Workflow duration is not the producer metric. Runner load and billing data are unavailable.

The same PR event also started automatic [Nightly run 46387042004](https://github.com/szTheory/schwaystation/actions/runs/46387042004). Seven workload jobs passed and its pull-request-only `report` job was skipped. Its `changes` → `fuzz` path was 902 seconds; raw runner occupancy was 1,190 seconds and summed queue wait was 16 seconds. It is not included in the CI timing metric.

## Task Commits

1. **Task 1: Send the reviewed deterministic source through the complete monolithic PR route** — `07bf403a2232294eff5bbb4b2c3f8e67f55712e1` (docs).
2. **Task 2: Reconcile original control inputs and hand off the candidate contract** — `4933aa7cb7a8a0aa04975c51b41ea6e0a8c57841` (docs).

## Files Created/Modified

- [17-MEASUREMENT.md](17-MEASUREMENT.md) — exact run/job DAG, producer fingerprint/value, numeric comparison, artifact/API digests, all portable names, raw input identity, hosted image/tool versions and scratch handoff.
- [17-BE32-REVIEW.md](17-BE32-REVIEW.md) — current monolithic input/control contract for the controlled topology candidate.
- `17-19-SUMMARY.md` — plan outcome, task evidence and next-plan readiness.

## Decisions Made

- Keep the numeric range, workload fingerprint and TODO-052 unchanged. The control is 877 seconds above the ceiling and remains a reference only.
- Do not compare this new control to the historical 4,170/2,921 pair: those runs have different fingerprints and remain unmatched.
- Preserve `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731` as the shared Plans 17-19/17-20 control and candidate handoff. The orchestrator owns its cleanup after Plan 17-20 verifies that handoff is no longer needed.

## Commands and Outcomes

| Command/check | Exit | Outcome |
| --- | ---: | --- |
| `gh api --paginate --jq '.[].filename' repos/szTheory/schwaystation/pulls/50/files \| sh scripts/classify-changes.sh 83` | 0 | Exact 83-path PR classification: `heavy=true`, `release_inputs=true`, `nightly_full=true`, `pbp_only=false`. The same classification was established before the source push. |
| `ctest --preset ci --show-only=json-v1` and sorted portable inventory check | 0 | 694 unique portable test names. |
| `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | 0 | Workflow pin checks passed. |
| `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | 0 | Workflow timeout checks passed. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | 4,692 lines under the 4,694 cap. |
| `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` | 0 | Disc registration check passed. |
| `cmake -DROOT=. -P tests/cmake/budgets.cmake` | 0 | Documentation/testing budget 61,439 of 61,440 bytes. |
| <code>python3 tests/fixtures/media_generator.py tools/gen_disc.py</code> | 0 | Deterministic media normalization regression passed. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Existing registry schema and bounds passed unchanged. |
| `git diff --check origin/main` | 0 | No whitespace errors. |
| <code>sh -n scripts/classify-changes.sh && sh -n scripts/ci-critical-path.sh</code> | 0 | Both shell scripts parsed. |
| `act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase17-plan15-act-cache-20261129 --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan15-preflight-20261129-0320/pull_request.json --workflows .github/workflows/ci.yml --json pull_request` | 0 | Sanitized pull-request route parsed; routing only. |
| `git push origin phase/17-a-measured-and-trustworthy-playability-baseline` | 0 | One source push to existing PR #50; automatic CI triggered. No workflow dispatch, retry or new PR. |
| `gh api repos/szTheory/schwaystation/actions/runs/46387041731` and `/jobs?per_page=100` | 0 | Exact run attempt/head/base and all 22 successful jobs; run and every job URL are recorded in 17-MEASUREMENT. |
| Exact-run Actions artifacts API and read-only SHA-256/ZIP verification | 0 | OpenBIOS, media, JUnit and all eight hash artifacts matched API digests; hash payloads were byte-identical. |
| <code>cmake -DJUNIT=&lt;exact-run&gt;/be32-junit-monolithic/junit.xml -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake</code> | 0 | Unchanged checker reported 694 tests exactly once; sorted testcase names matched the expected 694-name inventory exactly. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` | 1 (expected) | 4,170 exceeds the existing 3,293-second ceiling; bounds retained. |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py && cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake && git diff --check origin/main` | 0 | Plan 1 tracer verification passed after the first report commit. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake && git diff --check origin/main` | 0 | Plan 2 verification passed after both reports were updated. |

The [CI run](https://github.com/szTheory/schwaystation/actions/runs/46387041731) took the complete hosted path; [BE32](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227001) passed all 694 portable tests; [CI required](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141776649115) emitted the exact producer value and fingerprint. The act dry-run did not establish hosted runners, PPC/QEMU, artifact transport, permissions, RetroArch or rehearsal; the required hosted run established those gates.

## Deviations from Plan

None. The existing independent review of unchanged source at `c5f56e06` satisfied the review requirement; this plan introduced no code changes.

## Issues Encountered

- The initial local PR path count included both sides of a rename and read as 84. The exact GitHub PR file list contains 83 paths; the complete-diff classifier was run against that exact list and returned the required heavy/release-input route before push.
- The source push succeeded, but the sandbox initially denied updating the local remote-tracking ref. A narrow approved fetch restored the local ref; no second push or additional CI request was sent.
- GitHub CLI's default cache path was not writable in the sandbox during log retrieval. Log polling succeeded with `XDG_CACHE_HOME` pointed at the task scratch; exact run logs were retained there.

## User Setup Required

None. No owner hardware action is part of Plan 17-19.

## Next Phase Readiness

Plan 17-20's input-control precondition passes. Its next actor is the phase orchestrator, which dispatches the already-planned candidate comparison. Preserve the shared scratch path until that plan completes; do not push this summary-only bookkeeping. The quality range and TUNE-10 remain unresolved until the controlled candidate comparison and fresh phase verification.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Completed: 2026-11-30*

## Self-Check: PASSED

- Summary file exists.
- Task commits `07bf403a2232294eff5bbb4b2c3f8e67f55712e1` and `4933aa7cb7a8a0aa04975c51b41ea6e0a8c57841` are ancestors of `HEAD`.
- The shared scratch handoff exists and contains the exact run artifacts, extracted inputs, metadata and reports for Plan 17-20.
