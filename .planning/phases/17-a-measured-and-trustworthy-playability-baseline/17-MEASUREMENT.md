# Phase 17 exact producer handoff

## Linked WASI size output

The existing `quality.cmake` artifact path now prints the exact validated integer after its magic and bound checks. The registered `policy.quality_metrics` control requires the 20-byte Wasm fixture to report `20` while also exiting successfully. The unbounded message and rejection cases remain intact; `quality.json` is unchanged.

### Red/green evidence

- Red command: `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^policy[.]quality_metrics$' --output-junit <task-temp>/red.xml` — exit 8. The registered target failed on the new positive assertion because the bounded comparator returned 0 without reporting `20`. `gsd_run check tdd-red-evidence .gsd/tdd-evidence/17-10/red.json --raw` returned `RED_EVIDENCE_OK`; the intended assertion failed, with no fixture or setup failure.
- Green command: `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^policy[.]quality_metrics$'` — exit 0; the registered quality controls passed.
- Focused preflight command: the plan's Task 1 `<automated>` command — exit 0. It includes the artifact controls, registry check, repository-check budget (4,694 lines), RetroArch budget (300 lines), 61 workflow pins, 26 documented timeouts, and `git diff --check origin/main`.
- Inventory disposition: `tests/policy/tests.cmake` and `tests/policy/inventory.txt` are unchanged; the existing `policy.quality_metrics` registration remains the only test entry for these controls.

## Hosted measurement handoff

Three exact WASI producer jobs completed on the authorized draft PR. Run 1 exposed the exact WASI size early; its title gate failed, which prevented the timing step from running. After that run finished, the PR title was corrected and a current-head full run completed successfully. Updating the test control for the refreshed timing fingerprint required one additional exact-head run; it completed successfully but produced an out-of-range timing discrepancy. No manual dispatch, merge, release, or further retry was used.

### Review and routing

- Focused review of `tests/cmake/quality.cmake` and `tests/cmake/quality_controls.cmake` found no active findings. The value is read from the validated artifact size, reported only after the bound checks, and tested through the existing registered control. Existing malformed, missing, manual-measurement, and over-ceiling cases remain in place; `quality.json` and the test inventory are unchanged.
- `act pull_request --dryrun` with a task-owned event payload and action cache exited 0. It checked the pull-request trigger and initial workflow wiring. Dry-run did not evaluate the dynamic heavy-job output or establish GitHub-hosted runner, artifact-transfer, or permission behavior. No containers were created.
- The PR title check initially failed on numeric scope `17`; `sh scripts/check-title.sh 'feat(17): expose exact linked WASI module size' </dev/null` exited 1, while the corrected `feat(phase17): expose exact linked WASI module size` exited 0. `gh pr edit 50 --title 'feat(phase17): expose exact linked WASI module size'` exited 0 after run 1 was terminal.

### Draft pull request and exact attempt identities

- Draft PR: [#50](https://github.com/szTheory/schwaystation/pull/50), base `main`, branch `phase/17-a-measured-and-trustworthy-playability-baseline`. Corrected title: `feat(phase17): expose exact linked WASI module size`.
- Both runs used PR head `558f207c1229848cd3454243e0a0084ee4a042e3`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and pull-request merge revision `716ba97760db83b881cd374b9f9f2e24255eca1d`. The run API, PR API, and paginated job records agree on the head, event, and attempt identity.
- Run 1: [run 46165917340](https://github.com/szTheory/schwaystation/actions/runs/46165917340), attempt 1, event `pull_request`, created/started `2026-11-28T16:34:56Z`, completed `2026-11-28T17:20:24Z`, conclusion `failure`; exact PR head unchanged. Its WASI job passed; the title job failed because scope `17` is not an allowed lowercase scope. `CI required` failed its rollup and skipped `Compare current-attempt critical path`, so this attempt has no timing result. Job records: 22 total; 18 success, 2 failure, 2 skipped. The failed jobs were `title` and `CI required`; the skipped jobs were `rehearsal` and `cleanup`.
- Run 2: [run 46170139230](https://github.com/szTheory/schwaystation/actions/runs/46170139230), attempt 1, event `pull_request`, created/started `2026-11-28T17:22:33Z`, completed `2026-11-28T18:08:53Z`, conclusion `success`; exact PR head, base, and merge revision match run 1. Paginated Actions API returned all 22 jobs for attempt 1, each with the exact PR head. `title` and `CI required` passed; 20 jobs succeeded and only `rehearsal` and `cleanup` were skipped because release inputs were false.
- Run 3: [run 46176626003](https://github.com/szTheory/schwaystation/actions/runs/46176626003), attempt 1, event `pull_request`, exact head `e3079fab84d9b6712e93e0745d67f231b229148b`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and merge commit `7c04815e2eda52aa5f845b50ff854ad7484e5f59` (parents are that base and head). The run payload and all 22 paginated job records identify the exact head and attempt. The run completed successfully with 20 jobs succeeded and only release-only `rehearsal` and `cleanup` skipped. The title and `CI required` gates passed; `CI required` found the measured workload fingerprint did not match the stored baseline and deferred comparison. The exact WASI and timing jobs are [WASI job 141076918857](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857) and [CI required job 141103021591](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591).
- Source identity commands: the run records and paginated job pages for runs 46165917340, 46170139230 and 46176626003, `gh api repos/szTheory/schwaystation/pulls/50`, and `gh api repos/szTheory/schwaystation/git/commits/7c04815e2eda52aa5f845b50ff854ad7484e5f59` all exited 0. The exact run and job records agree on head, base, event, and attempt identity.

### Exact linked WASI bytes

The existing hosted producer configured `cmake --preset wasm32-chd`, built with `cmake --build --preset wasm32-chd`, ran `ctest --preset wasm32-chd --output-on-failure`, then ran the existing bounded artifact comparator. The preset is Release with tests and CHD enabled and the 256 KiB stack configuration. The job log identifies runner label `ubuntu-26.04`, Clang 21.1.8, `libclang-rt-21-dev-wasm32` 1:21.1.8-6ubuntu1, `wasi-libc` 0.0~git20250726.3f7eb4c-4, and configured `lld-21`. The job log does not expose its runner-image patch or an exact CMake version; no version is inferred here.

Exact artifact command from all three WASI jobs: `cmake "-DQUALITY=${QUALITY_FILE:-quality.json}" -DMETRIC=size.wasm "-DARTIFACT=${WASM_MODULE:-build/wasm32/schwaystation-run}" -P tests/cmake/quality.cmake` — exit 0 in each job.

| Run / attempt | Job | Exact output | Result |
| --- | --- | --- | --- |
| [46165917340 / 1](https://github.com/szTheory/schwaystation/actions/runs/46165917340/job/141043516845) | `wasm32`, `ubuntu-26.04` | `quality: size.wasm: measured 1014665; within configured bounds` | Job exit 0; workflow later failed only the title rollup. |
| [46170139230 / 1](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141056653305) | `wasm32`, `ubuntu-26.04` | `quality: size.wasm: measured 1014665; within configured bounds` | Job exit 0; successful exact-head PR workflow. |
| [46176626003 / 1](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857) | `wasm32`, `ubuntu-26.04` | `quality: size.wasm: measured 1014665; within configured bounds` | Job exit 0; successful exact-head PR workflow. |

These are three repeated exact outputs from the same current hosted producer configuration. The prior local value 1,014,617 bytes used CMake 4.2.3 in an x86_64 Ubuntu 26.04 task container; it remains a distinct local toolchain observation. The three hosted results support the exact hosted point bound. No browser-speed or device-performance result is inferred from module size or Wasmtime tests.

### Exact PR critical-path timing

Run 2's `changes` output recorded `heavy=true`, `release_inputs=false`; the `CI required` log recorded `CI_HEAVY=true`, `CI_CALLED=false`, `CI_RELEASE_INPUTS=false`, and PR head `558f207c1229848cd3454243e0a0084ee4a042e3`. This is the full, uncalled, non-main pull-request route consumed by the timing producer. Its exact-attempt runner labels were:

| Job group | Runner labels |
| --- | --- |
| `changes`, `title`, `hygiene`, `gpu-reference`, `openbios`, `perf`, `nofp (ubuntu-26.04)`, `be32`, `wasm32`, `hash-equality`, `CI required`, skipped `rehearsal` and `cleanup` | `ubuntu-26.04` |
| `nofp (ubuntu-26.04-arm)`, `build (linux-arm64)` | `ubuntu-26.04-arm` |
| `build (windows-arm64)` | `windows-11-arm` |
| `build (macos-arm64)`, `retroarch` | `macos-15` |
| `build (windows-x64)` | `windows-2025` |
| `build (macos-x64)` | `macos-15-intel` |

The exact producer command was `CI_JOBS_FILE="$jobs_file" scripts/ci-critical-path.sh`, from the successful [CI required job](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141069205674). It exited 0 and printed:

```text
ci timing: measured=2761 s fingerprint=453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de
ci timing: unbaselined workload (recorded=316f86729c5129fc618ae0acf71014a5b18784d9e7a4f6c03ff067d0b4326ed8); comparison deferred until the fingerprint is refreshed
```

The exact source DAG and job records identify the critical chain: `changes` 8s → `openbios` 30s → `be32` 2,711s → `hash-equality` 12s = 2,761s. This is the producer's result, not a replacement timing calculation. The current interval before reconciliation was 2,249–3,293 seconds. The measured value is inside it; the old fingerprint represented a push/main route, so the script correctly reported the current PR route as unbaselined. Plan 17-11 updates the fingerprint to the exact current PR route and keeps the interval unchanged.

The full workflow wall intervals were 2,728s for run 1 and 2,780s for run 2. Run 1 used 8,281 aggregate runner-seconds (8,270 successful and 11 failed); run 2 used 7,507 successful runner-seconds. Across both attempts this is 15,777 successful runner-seconds plus 11 seconds from the two failed gates. These are unweighted runner-time totals, not billing estimates. The run API shows creation and workflow start at the same second; the first `changes` job began two seconds later. Per-job queued duration, CPU utilization, and billing-weighted cost are not exposed by these records.

Run 2 was a full workflow repeat required because run 1's title gate made `CI required` fail and skipped the exact timing producer. After the completed run, one title correction triggered one full current-head run. The timing-control repair then triggered one authorized current-head run; no additional full suite was run for bookkeeping. Within the successful route, the six platform builds cover distinct targets and OpenBIOS is supplied as a shared artifact; no other duplicate full-suite job was identified. The title correction and all three successful WASI measurements are recorded above; no bound was loosened and no workflow was manually dispatched.

## Plan 17-11 reconciliation and local checks

All three linked WASI producer jobs returned `quality: size.wasm: measured 1014665; within configured bounds` with exit 0 under the same logged ubuntu-26.04 wasm32-chd toolchain and configuration. `quality.json` tightens `size.wasm` to floor=ceiling=1,014,665. The 1,014,617 local CMake 4.2.3 result remains a separate toolchain observation. Run 2 produced 2,761 seconds with fingerprint `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`, within the existing 2,249–3,293 interval. Run 3 produced 5,787 seconds with fingerprint `2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37`; the producer reported it unbaselined against stored `453c9901…`, and it exceeds the ceiling by 2,494 seconds. Preserve the run-2 fingerprint and existing interval. No speedup or timeout change is claimed, and TUNE-10 remains open.

### Exact timing discrepancy: runs 2 and 3

Run 3 was [workflow run 46176626003](https://github.com/szTheory/schwaystation/actions/runs/46176626003), attempt 1, PR #50, event `pull_request`, head `e3079fab84d9b6712e93e0745d67f231b229148b`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, PR merge commit `7c04815e2eda52aa5f845b50ff854ad7484e5f59`, conclusion success. It started at `2026-11-28T18:34:49Z`, completed at `20:11:33Z`, and lasted 5,804 seconds. All 22 jobs were attempt 1 on that head: 20 passed, and release-only `rehearsal` and `cleanup` were skipped. The title and `CI required` gates passed.

The exact timing command `CI_JOBS_FILE="$jobs_file" scripts/ci-critical-path.sh` exited 0 in [CI required job 141103021591](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591) and printed:

```text
ci timing: measured=5787 s fingerprint=2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37
ci timing: unbaselined workload (recorded=453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de); comparison deferred until the fingerprint is refreshed
```

Run 3 was the full uncalled, non-main PR path (`CI_HEAVY=true`, `CI_CALLED=false`, `CI_RELEASE_INPUTS=false`). The producer's exact chain was `changes` 7s + `openbios` 38s + `be32` 5,733s + `hash-equality` 9s = 5,787s. Run 2 [CI required job 141069205674](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141069205674) measured 2,761s on the same route; the workload source changed in the timing-control fixture repair, so the fingerprints differ. The 5,787s result is 2,494s above the active ceiling. The exact run-3 WASI measurement is [job 141076918857](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857), which again measured 1,014,665 bytes.

The BE32 job used `ctest --preset be32-chd --output-on-failure` and passed 694 tests in both runs. Total CTest time increased from 2,613.50s in run 2 to 5,584.85s in run 3. The same image/compiler were logged: `ubuntu-26.04`, runner image `20261122.9.1`, GNU C/C++ 15.2.0. Runner IDs differ. Exact job setup logs report Azure region `centralus` for run 2 and `northcentralus` for run 3; host CPU load/utilization is not exposed, so the cause of the slowdown is unknown.

| Slow CTest case | Run 2 (s) | Run 3 (s) |
| --- | ---: | ---: |
| `libretro.host` | 930.64 | 1,961.02 |
| `libretro.input.movies` | 657.89 | 1,296.14 |
| `runner.disc.legacy` | 553.25 | 1,324.72 |
| `runner.hashes_file` | 439.08 | 1,017.13 |
| `spu.fixture` | 419.66 | 947.71 |
| `libretro.content.legacy` | 284.43 | 645.96 |
| `runner.audio.hash` | 229.43 | 544.89 |
| `spu.model` | 192.81 | 449.10 |
| `fixtures.pad_counter.movies` | 162.88 | 376.34 |

Other successful job durations varied in both directions (run 2 → run 3, seconds): changes 8→7, hygiene 52→55, title 14→11, nofp Linux 23→21, openbios 30→38, gpu-reference 36→28, perf 105→110, nofp arm 22→22, ASan 1,276→1,292, Linux arm64 306→316, macOS arm64 309→373, Windows arm64 543→537, Linux x64 337→323, macOS x64 840→663, Windows x64 482→667, WASI 284→494, RetroArch 109→102, and hash-equality 12→9. Successful job runner-seconds were 7,507→10,808; run wall time was 2,780→5,804 seconds. These are raw durations, not billing estimates. No duplicate full suite was identified; the platform jobs target distinct builds. CPU-test work broadly slowed, but available evidence does not establish why.

| Command | Exit | Result |
| --- | ---: | --- |
| `cmake -DQUALITY=quality.json -DMETRIC=size.wasm -DMEASURED=1014665 -P tests/cmake/quality.cmake` | 0 | Exact hosted WASI result passes the refreshed point bound. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2761 -P tests/cmake/quality.cmake` | 0 | Exact successful PR timing passes the retained interval. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5787 -P tests/cmake/quality.cmake` | 1 (expected) | The exact latest result is rejected above the unchanged 3,293-second ceiling. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Registry schema and active bound definitions pass. |
| `cmake -DROOT=$PWD -DBIN=<task-temp>/quality -P tests/cmake/quality_controls.cmake` with the current registry | 0 | The synthetic unbaselined case uses a temporary registry with an explicitly mismatched valid fingerprint; boundary, malformed-input, integer, artifact/state producer wiring, and timing-route controls pass. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | 4,694 counted lines at the existing limit. |
| `cmake -DROOT=. '-DPATTERNS=tests/retroarch/*' -DLIMIT=300 -P tests/cmake/line_budget.cmake` | 0 | 300 counted lines at the existing limit. |
| `git diff --check origin/main` | 0 | No whitespace errors. |

The current registry preserves the run-2 fingerprint and 2,249–3,293 interval despite run 3's mismatch and out-of-range result. The refreshed controls no longer depend on the live fingerprint for their synthetic unbaselined case. The direct run-2 comparator, registry checks, registered controls, and both budget checks pass; the run-3 comparator fails as expected above the ceiling. TUNE-10 remains open for scoped follow-up and final phase verification.

## Plan 17-12 preflight correction

The first read-only preflight for the one authorized rerun stopped before the local registry validator or CI request. Command: `gh api repos/szTheory/schwaystation/pulls/50 | jq -e '.state == "open" and .draft == true and .head.ref == "phase/17-a-measured-and-trustworthy-playability-baseline" and .head.sha == "e3079fab84d9b6712e93e0745d67f231b229148b" and .base.sha == "7185b7ad9e6078070b8bbcecd9763fc0a497b894"' && gh api repos/szTheory/schwaystation/actions/runs/46176626003 | jq -e '.event == "pull_request" and .path == ".github/workflows/ci.yml" and .head_sha == "e3079fab84d9b6712e93e0745d67f231b229148b" and .run_attempt == 1 and .status == "completed" and .conclusion == "success"' && git diff --quiet && git diff --cached --quiet && git diff --exit-code e3079fab84d9b6712e93e0745d67f231b229148b -- . ':!.planning' && cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` — exit 1. Its PR/run identity assertions returned true and the worktree/index checks passed; the final path diff stopped the chain because `quality.json` had new Run 3/third-WASI provenance text locally. The registry validator was not reached and no rerun was requested. This refers to draft [PR #50](https://github.com/szTheory/schwaystation/pull/50) and existing [Run 3](https://github.com/szTheory/schwaystation/actions/runs/46176626003).

Diagnostic command: `task_tmp=$(mktemp -d /tmp/schwaystation-phase17-preflight.XXXXXX) && trap 'rm -rf "$task_tmp"' EXIT HUP INT TERM && git show e3079fab84d9b6712e93e0745d67f231b229148b:quality.json > "$task_tmp/original.json" && jq -S 'del(.reasons)' "$task_tmp/original.json" > "$task_tmp/original-effective.json" && jq -S 'del(.reasons)' quality.json > "$task_tmp/current-effective.json" && jq -S '.ci.critical_path_s' "$task_tmp/original.json" && jq -S '.ci.critical_path_s' quality.json && cmp "$task_tmp/original-effective.json" "$task_tmp/current-effective.json" && printf 'only quality.json.reasons differs outside .planning\n' && git diff --name-only e3079fab84d9b6712e93e0745d67f231b229148b -- . ':!.planning' && git diff --quiet && git diff --cached --quiet` — exit 0. It confirmed `quality.json` was the only non-planning path changed, canonical JSON matched after removing only `reasons`, and `ci.critical_path_s` was identical at floor 2249, ceiling 3293 and fingerprint `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`. The failure was a stale preflight exclusion, not a workload or timing-registry change. The task-owned temporary directory was removed by its exit trap; no CI run was started.

Corrected preflight command (exit 0):

```sh
set -eu
task_tmp=$(mktemp -d /tmp/schwaystation-phase17-preflight.XXXXXX)
trap 'rm -rf "$task_tmp"' EXIT HUP INT TERM
gh api repos/szTheory/schwaystation/pulls/50 | jq -e '.state == "open" and .draft == true and .head.ref == "phase/17-a-measured-and-trustworthy-playability-baseline" and .head.sha == "e3079fab84d9b6712e93e0745d67f231b229148b" and .base.sha == "7185b7ad9e6078070b8bbcecd9763fc0a497b894"'
gh api repos/szTheory/schwaystation/actions/runs/46176626003 | jq -e '.event == "pull_request" and .path == ".github/workflows/ci.yml" and .head_sha == "e3079fab84d9b6712e93e0745d67f231b229148b" and .run_attempt == 1 and .status == "completed" and .conclusion == "success"'
git diff --quiet
git diff --cached --quiet
git diff --exit-code e3079fab84d9b6712e93e0745d67f231b229148b -- . ':!.planning' ':!quality.json'
git show e3079fab84d9b6712e93e0745d67f231b229148b:quality.json > "$task_tmp/pr-quality.json"
git show 11c432d5ca16bd93d68fe1f0970232a873fa3688:quality.json > "$task_tmp/plan-entry-quality.json"
jq -e --slurpfile pr "$task_tmp/pr-quality.json" 'del(.reasons) == ($pr[0] | del(.reasons)) and .ci.critical_path_s == $pr[0].ci.critical_path_s' quality.json
jq -e --slurpfile plan_entry "$task_tmp/plan-entry-quality.json" '.reasons == $plan_entry[0].reasons' quality.json
cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake
```

The current draft PR and its completed Run 3 still match the immutable identities above. No hosted run URL was created by this preflight; the single rerun has not yet been requested.
