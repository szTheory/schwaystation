# Phase 17 delivery evidence

This is the review handoff for TUNE-07 through TUNE-11. Results are limited to the named producer, run, fixture,
configuration, or policy check. This document does not claim final phase verification, code review, publication, or
a retail playability result.

## Requirement outcomes

| Requirement | Evidence and exact producer | Outcome | Remaining evidence or blocker |
| --- | --- | --- | --- |
| TUNE-07 | `sh /private/tmp/schwaystation-plan17-02/collect.sh` — exit 0; the exact-attempt validation and run/job integrity checks — exit 0. See [`17-CI-EFFICIENCY.md`](17-CI-EFFICIENCY.md), including [Main run 45949888885](https://github.com/szTheory/schwaystation/actions/runs/45949888885). | The bounded 40-run cohort, routes, fingerprints, job times, queue observations, duplicate-work review, failures, retries, and runner labels are recorded. The latest full Main route reached `CI required` 4,199 seconds after run creation; BE32 took 4,113 seconds. | No repeated exact full-CI workload exists in the cohort; PR execution SHAs are unavailable. Do not claim a current CI speedup or use the old `ci.critical_path_s` interval as a current changed-route result. |
| TUNE-08 | `gh api 'repos/szTheory/schwaystation/actions/runs?per_page=40' --jq '.workflow_runs | length'` — exit 0; read-only failed-job log review for the four failed runs and Windows DLL job review — exit 0. Exact cases and URLs are in [`17-RELIABILITY.md`](17-RELIABILITY.md). BE32 selector and preservation analysis are in [`17-BE32-REVIEW.md`](17-BE32-REVIEW.md). | No reproduced flaky product test was found. Existing timeouts remain. TODO-022 has seven clean DLL-consumer signals out of ten. Local BE32 selector and JUnit-union controls passed; the production BE32 job stays monolithic. | TODO-022 is short by three clean signals; the original silent Windows DLL-consumer failure remains unexplained. TODO-051 and TODO-052 remain pending. No hosted shard candidate or comparable critical-path reduction exists. |
| TUNE-09 | The seven linked dimension scores and selection rationale are in [`17-QUALITY-REVIEW.md`](17-QUALITY-REVIEW.md). `build/ci/schwaystation-run --exe build/ci/fixtures/gpu_motion.exe --frames 120 --hash` — exit 0; frame-120 hash `f92191242105428b4345519f237979aaf0b50b33431ce945f209f03b1d47257d`. `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^fixtures[.]gpu_motion[.]hash[.](60|120|self_test)$'` — exit 0, 3/3; the compatibility rows/transitions/protected-controls and doc-freshness selector — exit 0, 9/9. | The selected compatibility-breadth improvement is one fresh `gpu_motion` NTSC-U EXE frame-120 predicate. Its source identity, before/after reproduction, scope, and limits are in [`17-IMPROVEMENT-EVIDENCE.md`](17-IMPROVEMENT-EVIDENCE.md). It is distinct from mandatory documentation freshness and metric reconciliation. No hosted run was required for this fixture and ledger change. | It is not boot-to-play, audio, input-driven control, a complete session, a retail-title result, another profile, or broad library compatibility. Final phase verification remains for the orchestrator. |
| TUNE-10 | Existing exact Cachegrind values: [run 45902643250, job 140191914798](https://github.com/szTheory/schwaystation/actions/runs/45902643250/job/140191914798). Exact state bytes: [run 45923003995, job 140258044481](https://github.com/szTheory/schwaystation/actions/runs/45923003995/job/140258044481). Three exact hosted WASI values: [run 46165917340, job 141043516845](https://github.com/szTheory/schwaystation/actions/runs/46165917340/job/141043516845), [run 46170139230, job 141056653305](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141056653305), and [run 46176626003, job 141076918857](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857). Prior exact PR timing: [run 46170139230, CI required job 141069205674](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141069205674); [run 46176626003 attempt 1, CI required job 141103021591](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591); and [run 46176626003 attempt 3, CI required job 141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988). Attempt 2 emitted no timing after [CI required job 141438781508](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438781508) failed following the [macOS x64 job 141420143897](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897) failure. Focused comparator/control and budget commands are in [`17-MEASUREMENT.md`](17-MEASUREMENT.md); producer limits are in [`17-BASELINES.md`](17-BASELINES.md). | Existing Cachegrind and stable-state values still match their bounds. All three WASI jobs measured 1,014,665 bytes; the active WASI bound is that exact point, with the local 1,014,617-byte CMake 4.2.3 observation attributed separately. The prior exact PR measurement was 2,761 seconds at fingerprint `453c9901…`, within the interval. Current-fingerprint full-route measurements are 5,787 seconds (attempt 1) and 5,048 seconds (attempt 3), both at `2d055afd…`; the attempt-3 route completed successfully and exact comparator exit 1 rejected it 1,755 seconds above the ceiling. Attempt 2 had no full-route timing. `quality.json` retains the 2,249–3,293 bounds and stored `453c9901…` fingerprint. | TUNE-10 remains open: same-fingerprint BE32 job/test timings vary materially across attempts, while runner logs expose no CPU model/load data to establish a cause. The evidence does not support a bound change, speedup claim, or source fix. A focused investigation of BE32 timing variance is the next scoped action before another CI request or source change. Low-power rates remain assumptions; browser speed and named-device performance remain unmeasured. |
| TUNE-11 | `sh scripts/apply-repo-settings.sh --check` — exit 0; vulnerability alerts enabled, zero open Dependabot alerts, and `.github/dependabot.yml` absent. Exact action, runner-image, pin, and policy sources are in [`17-UPGRADE-AUDIT.md`](17-UPGRADE-AUDIT.md). Final compatibility freshness check `sh scripts/compat-doc.sh tests/compat/ledger.csv docs/compatibility.md --check` — exit 0. Roadmap and prompt coverage were refreshed. | Existing install, maintenance, testing, and compatibility claim limits are reconciled. No unrelated pin, cache, workflow, or auto-merge policy changed. [`17-LESSONS-EXPORT.md`](17-LESSONS-EXPORT.md) records evidence-backed none; `.planning/LESSONS.md` is unchanged. | Wasmtime v48.0.10 remains the audit's bounded pin-update candidate for a later authorized `ci:` step. No Phase 18/19 implementation or release claim is made here. |

## Compatibility source-to-output identity

`sh scripts/compat-doc.sh tests/compat/ledger.csv docs/compatibility.md --check` exited 0; the generated report was
already current, so regeneration was unnecessary. Current Git blobs match the Plan 17-08 audit snapshot:

| Input/output | Git blob |
| --- | --- |
| `tests/compat/ledger.csv` | `a8ce81781888fe2c7dedb80ee2f61e85a2ff5ccf` |
| `tests/compat/features.csv` | `fc35b20972c1239c9d88622aa9c7bc2362773ce2` |
| `tests/compat/required-capabilities.csv` | `5efa0ebf0b8a96653be7b2d5aa2b77d37354fab8` |
| `scripts/compat-doc.sh` | `5c046e1d938669d353fc93682e4b86b9b6e9a891` |
| `docs/compatibility.md` | `493da6834801a42e64948e79c43c3967a5966f75` |

The output remains five measured fixture predicates, 13,407 unknown Redump entries, 27 unknown required profile
rows, and experimental libretro metadata. No generated claim, ledger row, feature row, capability result, or source
identity changed in this plan.

## Preserved unresolved edge assumptions and prohibition flags

All seven serialized source-audit items remain unresolved with their original category and handling:

| Requirement | Category | Still unresolved; handling carried to review/verification |
| --- | --- | --- |
| TUNE-07 | unclassified | Manually review the actual report and comparability claims. |
| TUNE-08 | empty | The generic empty/single/null-input probe remains unresolved. The concrete no-comparable-evidence policy comes from D-02; no parser product requirement is inferred. |
| TUNE-08 | encoding | Byte/code-point/grapheme/normalization semantics remain unresolved; no text-length API is inferred. |
| TUNE-09 | unclassified | Manually check the scores, tie-break, and one-improvement contract against the measured outcome. |
| TUNE-10 | boundary | The generic min/max/threshold-and-neighbor probe remains unresolved. Existing producer comparator controls are reused without claiming the generic probe is resolved. |
| TUNE-10 | precision | The generic precision/overflow/rounding probe remains unresolved. Only explicit source contracts are applied, including integer producer values and timeout ceiling arithmetic. |
| TUNE-11 | unclassified | Manually inspect maintenance, documentation, direction, and lesson coverage. |

The original serialized input is preserved here without resolving or dismissing any item:

```json
{"edge_probe":{"items":[{"requirement_id":"TUNE-07","category":"unclassified","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"unclassified — review manually"},{"requirement_id":"TUNE-08","category":"empty","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"What is the result for empty, single-element, or null input?"},{"requirement_id":"TUNE-08","category":"encoding","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"Whose definition of length/equality applies — bytes, code points, grapheme clusters, or normalized form?"},{"requirement_id":"TUNE-09","category":"unclassified","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"unclassified — review manually"},{"requirement_id":"TUNE-10","category":"boundary","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"What happens exactly at each min/max/threshold — and one step either side?"},{"requirement_id":"TUNE-10","category":"precision","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"Where can precision loss, overflow, or rounding/tie-breaking occur — and what is the exact contract (e.g. half-up vs half-to-even, ceil/floor/truncate)?"},{"requirement_id":"TUNE-11","category":"unclassified","status":"unresolved","verification":null,"resolution":null,"reason":null,"probe":"unclassified — review manually"}],"coverage":{"applicable":7,"resolved":0,"unresolved":7,"unclassified":3,"byVerification":{"explicit":0,"backstop":0}}},"prohibition_probe":{"items":[],"coverage":{"applicable":0,"resolved":0,"unresolved":0,"byVerification":{"test":0,"judgment":0}}}}
```

The source audit retained no additional bespoke prohibitions: `prohibition_probe.items` is empty with zero coverage.
This plan adds no prohibition flag and does not treat the empty probe as a resolved test result.

## Final light checks and handoff

All commands ran from the repository root; each exited 0. The two line budgets are exactly at their existing
ceilings. These are local checks and have no run URL.

| Command | Exit | Result |
| --- | ---: | --- |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Quality registry and active bounds pass; no bound or fingerprint changed. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | 4,694 counted lines against the 4,694-line ceiling. |
| `cmake -DROOT=. '-DPATTERNS=tests/retroarch/*' -DLIMIT=300 -P tests/cmake/line_budget.cmake` | 0 | 300 counted lines against the 300-line ceiling. |
| `sh scripts/compat-doc.sh tests/compat/ledger.csv docs/compatibility.md --check` | 0 | Generated compatibility report is fresh; no regeneration was needed. |
| `git diff --check origin/main` | 0 | No whitespace errors. |

Plan 17-09 itself did not run a full build, broad test suite, hosted workflow, or code review. The phase
orchestrator completed the review and final checks below.

Code review found no findings before the earlier final verification. At that time, automated goal-backward
verification completed at 19/20 truths with `gaps_found`, because TUNE-10's current WASI bytes and comparable PR
timing were missing. Plan 17-11 below supplies that evidence and supersedes the missing-measurement finding.
Fresh phase verification remains with the orchestrator; no ship or later phase has started.

## Final orchestrator checks (2026-11-28)

| Command | Exit | Result |
| --- | ---: | --- |
| `cmake --workflow --preset ci` | 0 | Local CI configure, all 273 build targets, 742/742 CI tests, packaging, and all 8 release-labeled tests passed. |
| `gh workflow run ci.yml --repo szTheory/schwaystation --ref phase/17-a-measured-and-trustworthy-playability-baseline` | 0 | [Hosted run 46112240653](https://github.com/szTheory/schwaystation/actions/runs/46112240653), `workflow_dispatch`, head `a61d25944125fe42a0f6f59065812c399379fd18`; the `CI required` job succeeded. |
| `ctest --preset be32-chd --output-on-failure` | 0 | The [BE32 job](https://github.com/szTheory/schwaystation/actions/runs/46112240653/job/140878327107) passed 694/694 tests. CTest reported 4,881.32 seconds total test time; the job took 5,033 seconds. |

The hosted run completed 18 jobs successfully; the four event-inapplicable `title`, `perf`, `cleanup`, and
`rehearsal` jobs were skipped. All six platform builds, ASan, WASI, BE32, RetroArch, GPU references, OpenBIOS,
hygiene, both no-floating-point lanes, hash equality, and `CI required` passed. Run wall time was 5,094 seconds
(84m54s). Successful jobs occupied 10,218 aggregate runner-seconds (2h50m18s), an unweighted runner-time
measure rather than a billing amount. Within the hosted route, no duplicate full-suite run was found: the
OpenBIOS artifact was shared, and the six platform builds cover distinct required targets.

BE32 was the critical path at 5,033 seconds. Its five slowest recorded tests were `libretro.host` (1,713.72s),
`libretro.input.movies` (1,179.31s), `runner.disc.legacy` (1,069.36s), `runner.hashes_file` (879.38s), and
`spu.fixture` (790.68s). The existing 109-minute timeout remains intact. The WASI job's quality-bound check
passed, but its log still does not expose the exact module bytes. This run was a manual dispatch on the
phase branch; the latest full Main observation in [`17-CI-EFFICIENCY.md`](17-CI-EFFICIENCY.md) was a push on
`main`. They are different workflow-event fingerprints, so this result does not establish a comparable PR
critical path, a speedup, or a reason to change the timeout or shard layout. `ci.critical_path_s` and the exact
current hosted WASI module size remain pending as described above.

## Plan 17-11 current measurement disposition

The preceding orchestrator-check section records the earlier dispatch state and is superseded for WASI size and
PR timing by Plan 17-11. Three exact-head WASI producer jobs measured 1,014,665 linked bytes; the exact point
bound is retained, with the local 1,014,617-byte CMake 4.2.3 result documented as a separate toolchain sample.
Run 2's successful full, uncalled, non-main PR attempt measured 2,761 seconds with fingerprint
`453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`, inside the unchanged 2,249–3,293-second
interval. Run 3's successful exact-head attempt measured 5,787 seconds and fingerprint
`2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37`; the producer reported this workload
unbaselined against stored `453c9901…`, and it is 2,494 seconds above the ceiling. Keep the existing interval
and fingerprint, and leave TUNE-10 open pending scoped follow-up. The same 694 BE32 tests ran on the same
Ubuntu 26.04 image/compiler, but total CTest time more than doubled and slow CPU-heavy tests broadly regressed;
runner IDs and logged Azure regions differ, while host CPU load is unavailable. Exact evidence and local
comparisons/controls are recorded in `17-MEASUREMENT.md`. Fresh Phase 17 verification remains the orchestrator's
next action.

## Plan 17-12 update (2026-11-29)

The single authorized rerun, [PR run 46176626003 attempt 2](https://github.com/szTheory/schwaystation/actions/runs/46176626003), completed with 17 successful jobs, two failures, and three skips. The [macOS x64 build job](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897) failed when CMake's download of the pinned `libchdman-rs` archive reported curl status 28, “Timeout was reached.” The failed [CI required roll-up job](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438781508) skipped the exact-revision checkout and current-attempt critical-path comparison, so it emitted no timing value, workload fingerprint, comparator result, or merge checkout identity. This observed download timeout does not identify a stable cause.

The successful [BE32 job](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143741) passed 694/694 CTest cases with 3,687.85 seconds total test time. This lane result does not substitute for the skipped CI critical-path producer. The timing interval remains 2,249–3,293 seconds and the stored fingerprint remains `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`; `quality.json` and all reasons are unchanged from the Plan 17-11 registry entry. No attempt-2 comparator was run because no integer was emitted. TUNE-10 remains open; the remaining question is a complete comparable PR attempt with a successful required timing producer. The orchestrator owns focused review and fresh Phase 17 re-verification; no second request or further phase work is authorized here.
