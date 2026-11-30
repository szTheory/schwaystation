---
title: "Evaluate BE32 shards for long libretro host tests"
status: completed
priority: P2
resolves_phase: 16
source: "Phase 14 and Phase 15 final Main CI runs 45442543076 and 45685800743; CI efficiency review"
created: 2026-11-24
theme: ci
audit_acknowledged:
  milestone: v2.0
  at: 2026-11-26
---

## Goal

Shorten the BE32 Main CI critical path while preserving every registered portable test, assertion, timeout, fixture, and downstream hash artifact.

## Context

On final-head Main CI run [45442543076](https://github.com/szTheory/schwaystation/actions/runs/45442543076), the BE32 job took 64m09s and ran 657 tests. `libretro.input.movies` is marked `RUN_SERIAL`; it took 1,106.63 seconds after the other 656 tests completed. A dedicated movie-test job is estimated to save about 18 minutes from the critical path, with roughly 115 seconds of repeated setup/build. The estimate is based on observed runtimes and is not a billing estimate: the timing API reported zero billable milliseconds.

On the final Phase 15 Main CI run [45685800743](https://github.com/szTheory/schwaystation/actions/runs/45685800743), the BE32 job ran 669 tests for 4,150.08 seconds. `libretro.host` ran for 1,456.53 seconds and `libretro.input.movies` for 1,041.84 seconds after the other tests completed. Evaluate both long tests together; the movie-only estimate above is incomplete.

Phase 16 may implement a small shard only after the feature and test scope is stable and the exact selectors, full test/JUnit union, fixture outputs, and workflow routing are proven. Keep the existing full CI gates if local evidence cannot show a complete contract and a measured gain after repeated setup. A larger implementation remains a separate follow-up.

## Acceptance Criteria

- The broad BE32 shard and dedicated audio and movie shards use private, same-configuration build and fixture workspaces.
- The exact shard selectors are disjoint, cover the registered portable test inventory, and run every test exactly once. A cheap preflight proves the set before the long job runs.
- The JUnit validator proves the union of shard reports represents the complete test inventory; it does not rely on one report or tolerant total counts alone.
- Existing assertions, timeouts, fixture dependencies, `runner.hashes_file`, the `hashes-be32` artifact and downstream hash-equality checks remain intact.
- Local selector, fixture, JUnit-union and workflow-routing checks pass before hosted CI; `act --dryrun` checks routing only. Hosted Linux/BE32 runner and QEMU behavior remain required hosted evidence.
- Compare the before/after exact-head Main CI critical path. Keep the split only if all required tests, artifacts, hashes and quality bounds pass and measured wall time improves.

## Phase 17 measured review

The latest successful heavy Main CI run in the bounded 40-run inventory is [run 45949888885](https://github.com/szTheory/schwaystation/actions/runs/45949888885) on source `53f542a8fa222919f82c5db64b37b312c60361be`. Its BE32 job [140343426896](https://github.com/szTheory/schwaystation/actions/runs/45949888885/job/140343426896) passed all 694 portable tests. The current read-only selector proof confirms the three exact disjoint partitions: audio `^libretro[.]host$` (1), movie `^libretro[.]input[.]movies$` (1), and broad exclusion `^libretro[.](host|input[.]movies)$` (692), all under portable label selection.

The job log measured `libretro.host` at 1,406.60 seconds and `libretro.input.movies` at 1,018.94 seconds; CTest total was 3,974.74 seconds and the BE32 job was 4,113 seconds. The serial movie test began after the other test work completed. The 2,955.80-second pre-movie portion includes the host test running alongside the broad suite, so it is not an isolated broad-shard measurement.

Across 22 active jobs, this run used 8,552 raw runner-seconds (142.5 runner-minutes), not a billing measure. Its required path was `changes` → `openbios` → `be32` → `hash-equality` → `CI required`, completing 4,199 seconds after run creation. The BE32 job repeated 100 seconds of checkout, artifact, CHD-tool, compiler, and fixture setup. Two added shard jobs would repeat roughly 200 seconds of that measured setup before their separate build costs; isolated compile costs and queue behavior under three jobs remain unmeasured.

Run 45949888885 is a singleton full-Main fingerprint in the current 40-run set. The other recent full-Main run, 45923003995, differs in selected workflow inputs; light/metadata runs do not execute the same matrix. Thus there is no comparable hosted before/after candidate result. The local one-off JUnit union proof accepted the complete 694-name synthetic reports and rejected missing, duplicate, extra, wrong-shard, failed, and skipped variants. It adds no permanent harness. Candidate build roots must remain private per job and retain the same `be32-chd` values, OpenBIOS hashes, run-local `media.sha256` identity, `runner.hashes_file`, `hashes-be32` artifact, eight-file equality check, timeouts, and required CI dependencies; see [17-BE32-REVIEW.md](../phases/17-a-measured-and-trustworthy-playability-baseline/17-BE32-REVIEW.md).

Plan 17-06's conditional CI/CD routes are limited to a proved duplicate or evidence-derived timeout; the full BE32 rewrite is not a selected bounded candidate. If a later score selects the full three-shard rewrite, surface it as a larger scope with missing hosted equivalence evidence and plan it separately. Keep this todo pending and preserve the current monolithic BE32 production gate until a comparable exact-head run proves a strict total required-DAG critical-path reduction after repeated setup.

## Phase 16 evidence

[Phase 15 final PR](https://github.com/szTheory/schwaystation/actions/runs/45685800743) and its
[post-merge Main CI](https://github.com/szTheory/schwaystation/actions/runs/45697774644) each ran all 669 portable
tests. The latest release metadata run skipped BE32 and supplies no comparison.
`gh run view <run> --json status,conclusion,url,jobs` and the job-log API for both BE32 jobs exited 0.

| Run | BE32 job wall | CTest wall | Audio host test | Movie test |
| --- | ---: | ---: | ---: | ---: |
| Phase 15 PR | 72m 24s | 4,150.08s | 1,456.53s | 1,041.84s |
| Post-merge Main CI | 72m 40s | 4,248.00s | 1,569.57s | 1,046.08s |

The two tests were the final completions on both runs. After the last other test finished, the remaining tail
took 30m 38s on the PR and 32m 33s after merge. This is observed wall time. Repeating the complete existing
pre-build setup in two extra jobs would add about 158–316 runner-seconds across both jobs before compilation,
estimated from 79–158 seconds of setup on each existing job. Queueing, isolated compilation and fixture reuse
would change the outcome. Billing for the proposed jobs has not been measured.

A read-only comparison of four `ctest --preset ci --show-only=json-v1 -L '^portable$'` enumerations exited 0.
The current CI inventory has 694 unique portable tests. The exact audio selector `^libretro[.]host$`, movie
selector `^libretro[.]input[.]movies$`, and broad exclusion `^libretro[.](host|input[.]movies)$` form a disjoint
union of 1, 1 and 692 tests. The local graph matches the declared CI inventory. The hosted BE32 runtime and
JUnit union were measured on PR run 46349887193; its exact evidence and image/test-source caveat are recorded
in `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md`.

The audio shard would build the existing `spu_tone.exe` fixture, runner test executable and libretro host/module.
The movie shard would build `pad_counter.exe` and the same host/module. Neither CTest test has an inter-test
fixture dependency. The broad shard retains `runner.hashes_file`, its OpenBIOS and disc fixture dependencies,
and the existing `hashes-be32` artifact consumed by hash equality. All three jobs would use the same CHD-on
PowerPC configuration and individual build paths.

## Phase 16 binding

Evaluate this after the phase's feature and test scope is stable. Do not block patch, cheat, or compatibility implementation to pursue an unmeasured CI redesign. Preserve every gate if the split cannot be validated with a small, exact shard contract.

Phase 16 left the production job intact; Phase 17 tested a candidate split. Its 2,921-second release-input run
passed the numeric quality bound and the full JUnit/artifact/hash route, but used a different hosted image release
and an additive frame-120 compatibility test than the historical monolith. This does not prove that sharding
caused a critical-path reduction. Keep this todo pending until a controlled same-source, same-image monolithic
comparison includes duplicate setup, the complete required DAG, report/hash consumers, rehearsal and cleanup.

## Phase 17 controlled comparison (2026-11-30)

The fresh monolithic control [run 46387041731](https://github.com/szTheory/schwaystation/actions/runs/46387041731)
measured 4,170 seconds. The exact matched split candidate [run 46406715785](https://github.com/szTheory/schwaystation/actions/runs/46406715785)
preserved the same product/test/media inputs, hosted image and tools, all 694 tests, and the complete 24-job
release route. Its authoritative complete DAG was 2,128 seconds, but the unchanged numeric comparator exited 1:
the candidate is 121 seconds below the 2,249-second floor. The shorter DAG does not satisfy the required
in-range criterion. The monolithic topology is restored; quality bounds and fingerprint stay unchanged, and this
todo remains pending. Plan 17-20 permits no repeat candidate attempt.

## Phase 17 matched two-lane completion (2026-11-30)

The controlled comparison in [PR run 46444103198, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46444103198) is bound to head `18b6ba0eb98f6a478a7b5035abf7f78b0bd78fb5`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and tested merge `72cb17e3eb43caf7f1157a1a9798e9b429296ac1`. Its 23 expected required jobs all passed. Exact broad/media selector and JUnit evidence covers all 694 portable cases exactly once (692 broad + the two intended long cases), with matching testcase identities against the monolithic control. API-digest-verified candidate artifacts and byte comparisons show all media and OpenBIOS inputs and all eight 124-row hash outputs equal the control. Actual setup logs match its runner image, compiler, PowerPC compiler, binutils, QEMU, all libav modules, pkg-config and pinned encoder versions.

The exact required-job producer measured 2,485 seconds with fingerprint `316ea0b45c7636b9d567d125e91a1de787fb7e3f0c5f4ebd84ae8333a19df13e`; the unchanged numeric comparator exited 0 within the unchanged 2,249–3,293 interval. The exact matched monolithic result is 4,170 seconds, so the selected complete producer DAG is 1,685 seconds shorter. All setup, artifact, report/hash consumer, six-platform, RetroArch, rehearsal and cleanup jobs remain included. The topology improves measured critical-path time, but the run used 10,050 raw runner-seconds versus the control's 10,045 (+5 seconds, about 0.05%); this is not a measured runner-cost reduction. Actions timing API reported 0 billable milliseconds, which is not a dollar estimate. Queue wait was 55 seconds total (median 2, maximum 4). The unrelated automatic Nightly completed its seven workload jobs; its PR-only report was skipped.

Only the exact workload fingerprint is updated in `quality.json`; the interval and unrelated registry fields are unchanged. The retained measurement and baseline reports contain the full job/artifact digest tables, producer command and output, comparison, local reproduction commands, and resource timing. This resolves the scoped CI topology measurement question; fresh Phase 17 verification must still decide whether TUNE-10 and the phase are complete.
