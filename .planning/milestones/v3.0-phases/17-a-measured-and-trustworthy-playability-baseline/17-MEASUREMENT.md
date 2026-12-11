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

The current draft PR and its completed Run 3 still match the immutable identities above. The corrected preflight above exited 0: the draft/open PR #50 and attempt-1 run identities matched; the tracked worktree/index were clean; no path outside `.planning` and `quality.json` differed from the PR head; the current registry matched the PR-head registry after deleting only `reasons`, including the exact timing object; local reasons matched the reviewed Plan 17-11 entry; and `quality.cmake` passed. Its command was the corrected preflight block above, from the repository root. The task-owned comparison directory was removed by its trap.

The one authorized request, `gh run rerun 46176626003 --repo szTheory/schwaystation`, exited 0 with no CLI text. Immediate read-only inspection, `gh api repos/szTheory/schwaystation/actions/runs/46176626003 --jq '{id, run_attempt, event, head_sha, status, conclusion, html_url, created_at, run_started_at, updated_at}'`, exited 0 and confirmed existing run 46176626003 attempt 2 on the expected `pull_request` head `e3079fab84d9b6712e93e0745d67f231b229148b`, initially in progress and started `2026-11-29T16:52:18Z`. The request was not repeated. Attempt 2 ended in failure at `2026-11-29T17:57:00Z`; exact result and job evidence follow.

## Plan 17-12 terminal evidence

Attempt 2 is workflow run [#243](https://github.com/szTheory/schwaystation/actions/runs/46176626003), on the unchanged draft PR #50, head `e3079fab84d9b6712e93e0745d67f231b229148b`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, event `pull_request`, workflow `.github/workflows/ci.yml`. GitHub reports the attempt started at `2026-11-29T16:52:18Z` and completed at `2026-11-29T17:57:00Z` (64m42s workflow elapsed time; this is not a `ci.critical_path_s` producer result). The completed attempt/job API audit exited 0: all 22 job IDs and names were unique, all jobs were from attempt 2 on the expected PR head, and all job-label pairs matched attempt 1.

The route completed with 17 successful jobs, two failures, and three skips. `build (macos-x64)` failed while CMake attempted to download the pinned `libchdman-rs` archive. The exact log reports `file DOWNLOAD cannot compute hash on failed download`, URL `https://github.com/danifunker/libchdman-rs/archive/7f71bdf3d4099dc38bded49c6745e453005d6e41.tar.gz`, and curl status 28, `Timeout was reached`; the job exited 1. This records the observed download failure and does not establish whether it was transient or attribute any timing cause. The dependent [CI required job](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438781508) exited 1 at “Every job succeeded or was skipped as allowed”; its “Checkout exact CI revision” and “Compare current-attempt critical path” steps were skipped. The exact log contained no `ci timing: measured=...` output, so attempt 2 produced no timing integer, fingerprint, comparator result, or authoritative merge checkout SHA. The [failed macOS x64 job](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897) and full [run URL](https://github.com/szTheory/schwaystation/actions/runs/46176626003) are retained below. Hash-equality was also skipped after the build failure; `cleanup` and `rehearsal` were event-inapplicable skips.

The summary object records that no timing producer ran. Null fields are unavailable data, not zeroes; no metric is fabricated to resemble a completed timing observation:

Timing attempt 2 evidence: {"run_id":46176626003,"attempt":2,"pr_head":"e3079fab84d9b6712e93e0745d67f231b229148b","base_sha":"7185b7ad9e6078070b8bbcecd9763fc0a497b894","merge_sha":null,"event":"pull_request","heavy":true,"called":false,"release_inputs":false,"seconds":null,"fingerprint":null,"timing_job_id":null,"timing_job_url":null,"producer_exit":null,"producer_disposition":"unavailable-no-timing-job","producer_status":"unavailable-no-timing-job","comparator_exit":null,"comparator_disposition":"not-run-no-measurement","blocking_job_url":"https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897","run_url":"https://github.com/szTheory/schwaystation/actions/runs/46176626003","registry_disposition":"retain-original-fingerprint","tune10_disposition":"open"}

The attempt-2 job identity table includes immutable job links and runner labels:

| Job | Outcome | Requested runner label | Exact job |
| --- | --- | --- | --- |
| `CI required` | failure | `ubuntu-26.04` | [141438781508](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438781508) |
| `asan` | success | `ubuntu-26.04` | [141420143796](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143796) |
| `be32` | success | `ubuntu-26.04` | [141420143741](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143741) |
| `build (linux-arm64)` | success | `ubuntu-26.04-arm` | [141420143878](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143878) |
| `build (linux-x64)` | success | `ubuntu-26.04` | [141420143883](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143883) |
| `build (macos-arm64)` | success | `macos-15` | [141420143906](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143906) |
| `build (macos-x64)` | failure | `macos-15-intel` | [141420143897](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897) |
| `build (windows-arm64)` | success | `windows-11-arm` | [141420143934](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143934) |
| `build (windows-x64)` | success | `windows-2025` | [141420143885](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143885) |
| `changes` | success | `ubuntu-26.04` | [141419945469](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419945469) |
| `cleanup` | skipped | `ubuntu-26.04` | [141423313976](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141423313976) |
| `gpu-reference` | success | `ubuntu-26.04` | [141419995750](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419995750) |
| `hash-equality` | skipped | `ubuntu-26.04` | [141438782530](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438782530) |
| `hygiene` | success | `ubuntu-26.04` | [141419945734](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419945734) |
| `nofp (ubuntu-26.04)` | success | `ubuntu-26.04` | [141419995759](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419995759) |
| `nofp (ubuntu-26.04-arm)` | success | `ubuntu-26.04-arm` | [141419995747](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419995747) |
| `openbios` | success | `ubuntu-26.04` | [141419995732](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419995732) |
| `perf` | success | `ubuntu-26.04` | [141419995771](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419995771) |
| `rehearsal` | skipped | `ubuntu-26.04` | [141423313767](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141423313767) |
| `retroarch` | success | `macos-15` | [141423312396](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141423312396) |
| `title` | success | `ubuntu-26.04` | [141419945707](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141419945707) |
| `wasm32` | success | `ubuntu-26.04` | [141420144036](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420144036) |

Skipped jobs list the requested label recorded by GitHub; no runner was allocated for them. The successful and failed jobs list the allocated runner names separately in the API.

The BE32 job used runner `GitHub Actions 1000257892` with label `ubuntu-26.04`; CMake identified GNU C/C++ 15.2.0. It passed 694/694 CTest cases and reported `Total Test time (real) = 3687.85 sec`. Its longest recorded cases were `libretro.host` (1,299.96s) and `libretro.input.movies` (938.97s). This is a BE32 test observation only; it is not the missing end-to-end critical-path value and is not compared with Runs 2 or 3 because the full route did not complete. The ASan job also passed on `ubuntu-26.04`, runner `GitHub Actions 1000257893`. GitHub job records expose the runner names and labels; the reviewed logs did not expose CPU model/load telemetry.

The successful jobs occupied 8,597 aggregate runner-seconds (2h23m17s), an unweighted duration sum rather than a billing-cost estimate. The 19 allocated jobs' API timestamps show created-to-started waits of 1–17 seconds (median 2 seconds). BE32 and ASan each built a native CHD fixture generator; both consumed the run-local OpenBIOS artifact. This is recorded as current setup behavior only; no workflow was changed. Workflow elapsed time of 64m42s is not the critical-path producer value.

Executed commands and statuses:

| Command | Exit | Evidence |
| --- | ---: | --- |
| Corrected read-only PR/run/path/registry preflight block above | 0 | Exact identities, clean index/worktree, reviewed provenance-only difference and existing registry validation passed. |
| `gh run rerun 46176626003 --repo szTheory/schwaystation` | 0 | One request; existing run advanced to attempt 2. |
| `gh api repos/szTheory/schwaystation/actions/runs/46176626003/attempts/2` and paginated attempt-2/attempt-1 jobs audit with identity, unique-name/ID, route-count and label-pair assertions | 0 | Attempt 2 is terminal failure; all 22 job identities and job-label pairs validated. |
| `gh run view 46176626003 --attempt 2 --job 141438781508 --log --repo szTheory/schwaystation` | 0 | Roll-up failed; critical-path checkout and comparison steps skipped; no timing producer output. |
| `gh run view 46176626003 --attempt 2 --job 141420143897 --log --repo szTheory/schwaystation` | 0 | Pinned archive download timed out; exact error and failed-job URL above. |
| `gh run view 46176626003 --attempt 2 --job 141420143741 --log --repo szTheory/schwaystation` | 0 | BE32 passed 694/694 and reported 3,687.85 CTest seconds. |
| Exact no-measurement JSON contract assertion from the single `Timing attempt 2 evidence:` line | 0 | Run identity, no-producer status, null unavailable fields, run/failure links, retained registry disposition and open TUNE-10 disposition match the terminal APIs. |
| PR-head and immutable plan-entry `quality.json` comparisons using `jq` | 0 | Non-reasons registry content and the complete timing object match PR head; the full current registry, including all reasons, matches commit `11c432d5ca16bd93d68fe1f0970232a873fa3688`. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Existing registry schema and all metric definitions pass without a measurement update. |
| `cmake -DROOT="$PWD" -DBIN=<task-temp>/quality -P tests/cmake/quality_controls.cmake` | 0 | Existing boundary, malformed-input, integer and producer-wiring controls pass. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | Repository checks remain at the 4,694-line limit. |
| `cmake -DROOT=. '-DPATTERNS=tests/retroarch/*' -DLIMIT=300 -P tests/cmake/line_budget.cmake` | 0 | RetroArch test code remains at the 300-line limit. |
| `git diff --check origin/main` | 0 | Updated evidence has no whitespace errors. |

No producer/comparator CMake invocation was made for attempt 2 because no timing integer was emitted. Do not interpret the roll-up failure or download timeout as an out-of-range timing result, a stable cause, or a speedup. The exact full route was incomplete, so the entire timing registry remains at Plan 17-11 entry: floor 2,249, ceiling 3,293, fingerprint `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`, and existing reasons unchanged. TUNE-10 remains open for a complete comparable PR timing observation; no second attempt is authorized.

The single task-owned temporary directory used for API payloads, logs and control output was removed and verified absent. No local build, broad product suite, additional hosted run, source edit, workflow edit, selector change, or quality-registry change was made.

## Plan 17-13 complete attempt 3 evidence

Fresh read-only preflight for the existing PR run passed before the sole request: PR #50 remained open and draft on branch `phase/17-a-measured-and-trustworthy-playability-baseline`, head `e3079fab84d9b6712e93e0745d67f231b229148b`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, with API `merge_commit_sha` `7c04815e2eda52aa5f845b50ff854ad7484e5f59`. Run 46176626003 was completed attempt 2 on that PR head and `.github/workflows/ci.yml`; the exact attempt-2 log recorded the pinned `libchdman-rs` archive download failure (curl status 28, timeout) and no timing output. The plan's NUL-delimited Git preflight passed: only `.planning/**` changes were present. `git diff --exit-code e3079fab84d9b6712e93e0745d67f231b229148b -- . ':!.planning' ':!quality.json'` exited 0. Semantic comparisons confirmed `quality.json` matched the PR-head registry outside `reasons`, the complete timing object matched, and its reasons still matched the reviewed 11c432d entry. `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` exited 0. The documented preflight command and its exact conditions above were rerun from the repository root; no source/workflow change or push occurred.

The single authorized request, `gh run rerun 46176626003 --repo szTheory/schwaystation`, exited 0 without a job selector. Immediate and terminal read-only API checks exited 0. Run 46176626003 attempt 3 started `2026-11-29T21:49:07Z` and completed successfully at `2026-11-29T23:13:34Z` (5,067 seconds workflow elapsed; that duration is not the critical-path producer). The immutable PR head, base and merge SHA remained as above. The paginated attempt-3 job audit exited 0: 22 unique job IDs/names, all terminal on the exact head and attempt, with labels contained in the complete attempt-1 reference set. Twenty jobs succeeded; only `cleanup` and `rehearsal` were skipped. The exact [CI required job 141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988) and its `Checkout exact CI revision` and `Compare current-attempt critical path` steps succeeded. Its log command `XDG_CACHE_HOME=<task-temp>/gh-cache gh run view 46176626003 --attempt 3 --job 141532410988 --log --repo szTheory/schwaystation` exited 0. A first log fetch using the default CLI cache exited 1 because the sandbox could not write there; the cache was redirected to the task-owned temporary directory and the same authoritative log was then retrieved successfully. No raw stderr or log was retained in the repository.

The required log observed `HEAD is now at 7c04815`, matching the exact API merge SHA, `CI_HEAVY=true`, `CI_CALLED=false`, and `CI_RELEASE_INPUTS=false`. It printed exactly one producer result: `ci timing: measured=5048 s fingerprint=2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37`. This matches the current workload fingerprint, so the attempt is a complete supported route. The attempt-3 evidence record is:

Timing follow-up evidence: {"run_id":46176626003,"attempt":3,"pr_head":"e3079fab84d9b6712e93e0745d67f231b229148b","base_sha":"7185b7ad9e6078070b8bbcecd9763fc0a497b894","pr_merge_sha":"7c04815e2eda52aa5f845b50ff854ad7484e5f59","observed_checkout_prefix":"7c04815","merge_sha":"7c04815e2eda52aa5f845b50ff854ad7484e5f59","event":"pull_request","heavy":true,"called":false,"release_inputs":false,"required_job_id":141532410988,"required_job_url":"https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988","required_log_exit":0,"required_log_error_class":null,"required_log_disposition":"available","seconds":5048,"fingerprint":"2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37","route_complete":true,"incomplete_reason":null,"comparator_exit":1,"registry_disposition":"retain-original-fingerprint","tune10_disposition":"open","blocking_job_url":null}

The previous and current complete exact-fingerprint route measurements are 5,787 seconds on attempt 1 and 5,048 seconds on attempt 3. Their full workflow elapsed times were 5,804 and 5,067 seconds. Across 20 allocated jobs, summed runner time was 10,808 and 10,934 seconds, respectively; this is an unweighted occupancy sum, not a billing estimate. API job-created-to-started delay had a 2-second median and 4-second maximum on attempt 1, and a 2-second median and 5-second maximum on attempt 3. Both attempts used 22 jobs with the same name/runner-label set. Attempts 1 and 3 used different runner IDs. Both the BE32 and ASan jobs built the native CHD fixture generator while consuming the run-local OpenBIOS artifact; this repeated setup existed in both attempts. No duplicate full-suite job was found. CPU model/load and billing data are unavailable.

The three BE32 lane logs on this exact PR head each report 694/694 tests and the same `ubuntu-26.04` image version `20261122.9.1` and GNU C/C++ 15.2.0. The incomplete attempt 2 has a valid BE32 lane observation but no full critical-path measurement because macOS x64 failed before the required route. The [attempt-1 BE32 job 141076918746](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918746), [attempt-2 BE32 job 141420143741](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143741), and [attempt-3 BE32 job 141507578540](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141507578540) reported:

| Run attempt | BE32 CTest real time (s) | `libretro.host` (s) | `libretro.input.movies` (s) | `runner.disc.legacy` (s) | `runner.hashes_file` (s) | `spu.fixture` (s) | `libretro.content.legacy` (s) | `runner.audio.hash` (s) | `spu.model` (s) | `fixtures.pad_counter.movies` (s) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 5584.85 | 1961.02 | 1296.14 | 1324.72 | 1017.13 | 947.71 | 645.96 | 544.89 | 449.10 | 376.34 |
| 2 (incomplete route) | 3687.85 | 1299.96 | 938.97 | 772.06 | 622.26 | 584.33 | 397.46 | 328.08 | 268.36 | 236.32 |
| 3 | 4874.64 | 1721.28 | 1180.75 | 1063.30 | 871.16 | 784.72 | 541.19 | 458.36 | 368.99 | 331.70 |

Attempts 1 and 3 are comparable full-route results with identical workload fingerprint, route, job names/labels, runner image and compiler; both exceed the retained 3,293-second ceiling. Their BE32 CTest totals differ by 710.21 seconds while each of these slow cases also changes materially. Attempt 2 provides a third same-head BE32 lane point, not an end-to-end timing result. The evidence confirms meaningful runtime variation within the dominant BE32 path but exposes no CPU model/load data to establish why; it does not support a timing bound change, a speedup claim, or a cause. The single attempt-2 download timeout did not recur on the complete attempt 3, so there is no evidence for a resilience code change. Next supported action: keep the registry unchanged, perform the focused evidence review and fresh Phase 17 verification, and leave TUNE-10 open for an explicitly scoped investigation of BE32 timing variance before any further workflow request or source change. Device-rate and browser-speed assumptions remain as documented under D-08.

Task 1 verification commands and results: corrected exact-identity/workload/registry preflight — exit 0; `gh run rerun 46176626003 --repo szTheory/schwaystation` — exit 0, one request; `gh api` run/PR and paginated attempt-3/attempt-1 job identity and label audit — exit 0; redirected `gh run view ... --attempt 3 --job 141532410988 --log` — exit 0; Plan 17-13 Task 1 embedded `<automated>` evidence assertion, `XDG_CACHE_HOME=<task-temp>/gh-cache sh <task-temp>/task1-verify.sh` — exit 0. The same assertion first exited 1 when the log fetch used the unwritable default CLI cache; rerunning with a task-temporary cache retrieved the exact log and passed all assertions. Run: [46176626003](https://github.com/szTheory/schwaystation/actions/runs/46176626003), attempt 3; authoritative timing job: [141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988).

## Plan 17-13 comparator and registry reconciliation

The exact supported Task 1 value was checked with `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5048 -P tests/cmake/quality.cmake`; it exited 1 with `measured 5048 is above ceiling 3293`. The current full-workload fingerprint `2d055afd…` differs from the registered `453c9901…`; this sample also exceeds the unchanged ceiling by 1,755 seconds. The comparator was not bypassed. `quality.json` remains exactly equal to the reviewed 11c432d registry, including its reasons, five metric definitions, all other values, and the original timing floor 2,249, ceiling 3,293 and fingerprint. The exact attempt-3 evidence JSON now records `comparator_exit=1`, `registry_disposition=retain-original-fingerprint`, and `tune10_disposition=open`.

Same-workload investigation found two complete current-fingerprint full-route measurements, 5,787 seconds on attempt 1 and 5,048 seconds on attempt 3, plus a 694-test BE32 lane at 3,687.85 CTest seconds on incomplete attempt 2. Attempts 1 and 3 used the same 22 job/runner-label set and the same BE32 image/compiler, and both complete values exceed the bound. The BE32 total and slow-case observations vary materially between attempts; the CI APIs/logs provide no CPU model/load telemetry. The observed evidence therefore supports an unresolved BE32 timing-variance investigation, not a changed bound, a speedup, or a causal explanation. The isolated attempt-2 macOS archive timeout did not recur on attempt 3, so no source or resilience change is supported. Next actor: the phase orchestrator performs focused review and fresh Phase 17 verification; TUNE-10 remains open until a separately supported scoped follow-up resolves the current-fingerprint timing gap.

| Command | Exit | Result |
| --- | ---: | --- |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5048 -P tests/cmake/quality.cmake` | 1 (expected) | Exact complete attempt-3 value is rejected above the retained 3,293-second ceiling. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Registry schema and bounds validate unchanged. |
| `sh <task-temp>/task2-verify.sh` | 0 | The exact measured comparator exited 1 as expected; evidence records that exit, the registry remained identical to the reviewed 11c432d version, and both report links are present. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Existing registry schema and bounds remain valid. |
| `git diff --check origin/main` | 0 | Focused planning changes have no whitespace errors. |


## Plan 17-16: exact full-route measurement (2026-11-30)

The one authorized changed-head push measured the reviewed three-shard candidate through draft PR #50's automatic release-input pull-request route. No manual dispatch, rerun, or second measurement request was made.

| Identity | Exact value |
| --- | --- |
| PR and branch | [PR #50](https://github.com/szTheory/schwaystation/pull/50), phase/17-a-measured-and-trustworthy-playability-baseline |
| Run | [CI run 46349887193](https://github.com/szTheory/schwaystation/actions/runs/46349887193), attempt 1, event pull_request |
| Head and base | c988896a3b776645c57aaa37be30dd8931269c25 / 7185b7ad9e6078070b8bbcecd9763fc0a497b894 |
| Merge checkout | 5aa4c506142b8cf5269ef4ef8ab95129158d0a2d |
| Required measurement job | [CI required, job 141636901664](https://github.com/szTheory/schwaystation/actions/runs/46349887193/job/141636901664) |
| Route | heavy=true, CI_CALLED=false, release_inputs=true |
| Producer result | 2,921 seconds; fingerprint dc9898478df100901280f055af50b303cf33a52883e8045c2fd72fd84fa7c6b3 |

The exact-attempt Jobs API returned the expected 24 unique names and runner labels, each completed successfully on the exact head and attempt. All six platform builds, ASan, both no-floating-point lanes, WASI, RetroArch, GPU reference, performance, hygiene, title, OpenBIOS, all three BE32 shards, hash equality, rehearsal, cleanup, and CI required passed; none was skipped. The route logs confirmed one authoritative timing value. Jobs queued 1–7 seconds after their API creation (median 2 seconds). The separate automatic [Nightly run 46349887251](https://github.com/szTheory/schwaystation/actions/runs/46349887251) completed successfully with 1,151 raw runner-seconds; its report job was skipped. Nightly is not part of the CI timing DAG.

### Reports, fixtures, and hash consumers

The three exact-run JUnit artifact digests matched their Actions artifact metadata: broad b9f4c4ca8beadf7b2c04cf984fceb53f9e3f1594a001721ea4a009fcfbf39922, audio 39a2b80a11388cde44ef7ad37c4ebf7c32394d6a5b5c83c09186beba5ad75da6, and movie 4e9b9ee53328b18950450969039c019959e77f7d9d0eb80da7431acede4af8a5. Broad selected 692 cases, audio selected only libretro.host, and movie selected only libretro.input.movies. All reported cases had run status with no failure, error, or skip.

The three intact suites were wrapped under one testsuites root, then the unchanged shipping checker accepted all 694 portable test names exactly once. A one-off comparison of the merged candidate XML names against the historical monolithic job's CTest log names also found 694 unique names with identical sorted-name SHA-256 11773e1d8420e87c9b2b0de2d3c5ec777b97dd21c3bc20b5b3fbe06c20a35a9c. The historical run has no retained JUnit artifact, so this is log-to-report equality, not XML-to-XML equality. The legacy checker does not reject arbitrary injected names; this evidence relies on the exact reviewed CTest registrations, portable selectors, report paths, and same-run artifact bindings.

All three shards downloaded the same run-local OpenBIOS artifact (ID 15345054471, digest acc4417e45e4d32c434372abef8db2ea996e8ebe8f6bacbbfd673f07a5a71457) and media artifact (ID 15346060664, digest 70d4327d2bac8072c57da53b79fcb04cb9d04e70c5f85591b894132038d92e11). Each BE32 log verified 524,288-byte OpenBIOS outputs with matching SHA-256 values 92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8 and 46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78. The downloaded media manifest verified cdda.wav, movie.str, and xa.xa. The broad shard retained hashes-be32 (artifact ID 15347439095, digest 7988c8fc82d17f9ce3a46b4d006441ef209443187a228e01b49635f5cae8f306); the required hash-equality job passed with eight identical files.

Both runs used the ubuntu-26.04 runner family and be32-chd configuration, but the historical image release was 20261116.202 and the candidate image was 20261122.9; the host image and its bundled tools were not identical. Both logs identify host GNU 15.2.0 and install the same PowerPC GCC package 15.2.0-16ubuntu1cross1 and qemu-user package 1:10.2.1+ds-1ubuntu3.3. Product code under src/, runner/, and libretro/, the BE32 fixture files, CMakePresets.json, and pins.txt did not change between the historical source and candidate. The current tests/compat/tests.cmake extends the existing compat.live case to include gpu_motion frame 120; the historical version checked frame 60 only. This is an additive workload difference. These image and test-source differences preclude an identical-workload or matched-fingerprint claim.

### Required-DAG comparison and disposition

The current producer's 2,921-second path is the exact observed candidate DAG. Its longest branch is changes (13 seconds) → OpenBIOS (34) → broad shard (2,859) → hash equality (15). The true-release branch includes the slowest of six platform builds (1,018 seconds), successful rehearsal (370) and cleanup (10), for 1,445 seconds total; it does not exceed the BE32 branch.

For the historical monolith, exact Main CI job durations give the same arithmetic: changes (6 seconds) + OpenBIOS (59) + BE32 (4,113) + hash equality (7) = 4,185 seconds. The observed DAG values differ by 1,264 seconds; end-to-end elapsed times were 2,939 and 4,199 seconds. These are unmatched observations because the image release and one compatibility test differ, and the historical route did not run rehearsal/cleanup. They do not prove that topology caused a reduction. Do not pool the runs into a D-01 cohort or claim a general speedup, billing reduction, or stable host cause.

The candidate occupied 10,781 raw runner-seconds (179.7 runner-minutes), compared with the historical monolith's 8,552 (142.5 minutes): 2,229 more runner-seconds, or 26.1%. This is raw runner occupancy, not CPU utilization or billing. No runner-core or machine-load cause is available.

The exact numeric comparator, cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2921 -P tests/cmake/quality.cmake, exited 0 because the value is inside the 2,249–3,293-second bounds. This does not establish D-03 comparability. quality.json remains unchanged with stored fingerprint 453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de and all existing reasons. TODO-052 remains pending; TUNE-10 remains open.

### Plan 17-16 command evidence

| Command or check | Exit | Result |
| --- | ---: | --- |
| Exact run, PR, paginated jobs, artifact, and job-log API reads | 0 | Exact attempt/head/base/merge, 24 successful jobs, full route, artifact identities, and one timing producer result. |
| Unchanged checker over the three retrieved run artifacts | 0 | 694 portable names passed exactly once. |
| One-off sorted historical CTest-log versus merged-JUnit name comparison | 0 | Both sides contain 694 unique names and share SHA-256 11773e1d8420e87c9b2b0de2d3c5ec777b97dd21c3bc20b5b3fbe06c20a35a9c. |
| Artifact ZIP SHA-256 checks against the exact run artifact metadata | 0 | The three reports, hashes-be32, and media artifact matched their recorded digests. |
| Media manifest SHA-256 checks | 0 | cdda.wav, movie.str, and xa.xa matched. |
| Exact quality comparator for 2,921 seconds | 0 | Within the unchanged inclusive interval. |
| cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake | 0 | Registry schema and bounds pass; no registry content changed. |
| git diff --exit-code from reviewed commit a91e94e4101264e8b5895bcf9ab11ba5a2124ab1 over the reviewed workflow, timing producer, checker, controls, and preset | 0 | Measurement did not modify source or the reviewed candidate. |
| git diff --check | 0 | No whitespace errors. |

The task-owned downloaded reports, fixture files, manifests, and logs remain only in the disposable task directory and are removed after this evidence is integrated. No binary or raw log is committed.

## Plan 17-17 monolithic control (2026-11-30)

The reviewed monolithic control completed the automatic release-input PR route, but the planned D-03 comparison remains incomplete: generated XA media differs between the split and control runs, and the monolithic timing is outside the unchanged bound.

| Identity | Exact value |
| --- | --- |
| PR and branch | [PR #50](https://github.com/szTheory/schwaystation/pull/50), `phase/17-a-measured-and-trustworthy-playability-baseline` |
| Run | [CI run 46364138477](https://github.com/szTheory/schwaystation/actions/runs/46364138477), attempt 1, event `pull_request` |
| Head and base | `d8af5a807433a0c43033f65868002bea7b5d854f` / `7185b7ad9e6078070b8bbcecd9763fc0a497b894` |
| Merge checkout | `4d7c079d453fd72a665aa01a0dde092657bdebcc` |
| Route | `heavy=true`, `CI_CALLED=false`, `release_inputs=true` |
| Required measurement job | [CI required, job 141692445860](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141692445860) |
| Producer result | 4,170 seconds; fingerprint `d8ffdc12692794d128e4904b496a65d75962cc1e37fbfe8b577d5f66a0a45e71` |

The exact-attempt Jobs API contained the 22 expected unique names and runner labels. All succeeded on the exact head and attempt, including the BE32 report and hash consumers, RetroArch, rehearsal, cleanup, and `CI required`.

| Job | Exact job link |
| --- | --- |
| title | [141665778779](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665778779) |
| hygiene | [141665778851](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665778851) |
| changes | [141665778954](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665778954) |
| openbios | [141665826985](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665826985) |
| perf | [141665827008](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665827008) |
| nofp (ubuntu-26.04-arm) | [141665827011](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665827011) |
| nofp (ubuntu-26.04) | [141665827037](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665827037) |
| gpu-reference | [141665827101](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141665827101) |
| asan | [141666064360](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064360) |
| be32 | [141666064365](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064365) |
| build (windows-arm64) | [141666064441](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064441) |
| build (linux-arm64) | [141666064446](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064446) |
| build (macos-arm64) | [141666064482](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064482) |
| build (macos-x64) | [141666064489](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064489) |
| build (windows-x64) | [141666064502](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064502) |
| build (linux-x64) | [141666064504](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064504) |
| wasm32 | [141666064546](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141666064546) |
| rehearsal | [141672402378](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141672402378) |
| retroarch | [141672402446](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141672402446) |
| cleanup | [141674433747](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141674433747) |
| hash-equality | [141692384891](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141692384891) |
| CI required | [141692445860](https://github.com/szTheory/schwaystation/actions/runs/46364138477/job/141692445860) |

### Test reports and generated artifacts

The monolithic `be32-junit-monolithic` artifact (ID 15354688054, 192,388-byte JUnit file) had ZIP SHA-256 `a69d00776487725eac3275be60421aa1054f4f35a794d59aec58bee1af7734d4`, matching the Actions API digest. The unchanged checker exited 0 and accepted 694 portable tests exactly once. A separately sorted `(classname,name)` tuple comparison against the candidate's three reports also exited 0: both sets have 694 unique names and SHA-256 `7a3e620012e6692d142857a0e2ed7efa4b82c04c5e746f79e5357f284d330481`.

The run-local OpenBIOS artifact (ID 15351523167, ZIP digest `bae93ec7a36bd17be700aadd2c43b65ec790c84d194ed34eee4ec5865f63dce5`) matched the candidate's internal files byte-for-byte: `openbios.bin` SHA-256 `92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8` and `openbios-fast.bin` SHA-256 `46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78`. Different outer ZIP digests do not mean different OpenBIOS bytes.

The run-local media artifact (ID 15351124259, ZIP digest `873f1120ac8784155f16e7bcb0271f7bcdfa0a95e428272631e81bc9593693e8`) differed from candidate artifact ID 15346060664 (digest `70d4327d2bac8072c57da53b79fcb04cb9d04e70c5f85591b894132038d92e11`) only in `xa.xa` and its manifest row. `cdda.wav` was identical (SHA-256 `70c81bf7b244649c2102960faabf1ffe28c1068b8dadb42d9f5cec6ae93ebe24`); `movie.str` was identical (SHA-256 `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`). Both XA files are 7,008 bytes (three 2,336-byte sectors). They differ at 36 byte positions total: 12 positions per sector, all within the Form 2 padding and EDC region `[2312,2336)`; subheaders and ADPCM payloads are equal. Candidate and control XA SHA-256 values are `83a6e937c6c4dae406cb64f49a07f18a5a2a52331f4bf78f819c6a8887594ad5` and `b53a3a87434076cc0550923d838f4ea16d5f0cf91363962e61d437be33a3e45a`.

The `hashes-be32` artifact (ID 15354907550, ZIP digest `3bf4719fa15435b293e64776dbd1e320468f27e94c634afdef8a04c9dedfc04b`) matched its API digest. Same-run hash equality passed all eight files. Across runs, the BE32 manifests differ only for 13 generated disc fixture rows derived from `disc_boot` media and `media/xa.xa`; non-media rows match. This proves run-local integrity, not cross-run fixture equality.

Product, test, preset, pin, and fixture-generator inputs were unchanged from candidate commit `c988896a3b776645c57aaa37be30dd8931269c25` to control head `d8af5a807433a0c43033f65868002bea7b5d854f`; the exact local diff exited 0. Both runs used Ubuntu image 20261122.9.1, host GNU 15.2.0, PowerPC GCC package 15.2.0-16ubuntu1cross1, qemu-user package 1:10.2.1+ds-1ubuntu3.3, libav 7:8.0.1-3ubuntu2, and the same `psxavenc` pin `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. Thus the image/tool portion matches, but generated XA bytes violate the plan's fixture-equality condition. The pinned encoder uses an uninitialized sector buffer; the project-pinned sector reference specifies 20 bytes of XA padding followed by EDC ([encoder source](https://github.com/spicyjpeg/psxavenc/blob/bdc24e897ed09d2fd3d64cdbadc625b0673c76db/psxavenc/filefmt.c), [sector layout](https://github.com/psx-spx/psx-spx.github.io/blob/6d7d1bc106a7e0b616b0330fe58401ab1ba57f0f/docs/cdromformat.md#L486-L503), [XA padding](https://github.com/psx-spx/psx-spx.github.io/blob/6d7d1bc106a7e0b616b0330fe58401ab1ba57f0f/docs/cdromformat.md#L749-L751)).

### Required DAG and disposition

The current producer's 4,170-second path is changes (7) → OpenBIOS (38) → monolithic BE32 (4,118) → hash equality (7). The true-release branch is 1,404 seconds: changes (7) + OpenBIOS (38) + the slowest of six platform builds (macOS x64, 1,027) + rehearsal (320) + cleanup (12). The workflow took 4,188 seconds end-to-end; all 22 queue waits were 1–5 seconds (median 2).

The split candidate's exact path remains 2,921 seconds: changes (13) + OpenBIOS (34) + broad shard (2,859) + hash equality (15). Its true-release branch is 1,445 seconds. The observed path difference is 1,249 seconds, but it is not an accepted topology effect because the generated XA and downstream fixtures differ. Candidate raw runner occupancy was 10,781 seconds; the monolithic control used 9,448 seconds, so the candidate used 1,333 more raw runner-seconds (14.1%). This is not billing or CPU-use evidence.

The monolithic BE32 job took 4,118 seconds, with CTest reporting 4,001.70 seconds over all tests. `libretro.host` took 1,402.57 seconds and `libretro.input.movies` 1,027.29 seconds. The exact comparator `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` exited 1 because 4,170 is 877 seconds above the unchanged 3,293-second ceiling. The timing producer marked its fingerprint unbaselined against stored `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de` and deferred its registry comparison. `quality.json` remains unchanged; TODO-052 remains pending and TUNE-10 remains open. The reviewed monolithic workflow remains in place; do not claim a split speedup or refresh the fingerprint.

### Plan 17-17 command evidence

| Command or check | Exit | Result |
| --- | ---: | --- |
| Exact run, paginated jobs, attempt/head/base/merge, and job-log API reads | 0 | All 22 expected jobs and labels succeeded on the exact head and attempt; full route and one authoritative producer result confirmed. |
| JUnit artifact ZIP digest check against API | 0 | Artifact ID 15354688054 matched digest `a69d0077…`; report has 694 unique passing tests. |
| Unchanged JUnit checker | 0 | All 694 portable tests ran exactly once. |
| Sorted candidate/control JUnit tuple comparison | 0 | Exact 694-name equality; shared SHA-256 `7a3e6200…`. |
| OpenBIOS, media, and hash artifact ZIP digest checks | 0 | Exact downloaded artifacts matched their API digests. |
| Media/OpenBIOS/hash comparison | 0 | OpenBIOS and non-XA media match; exact XA padding/EDC and derived fixture differences recorded; eight-file within-run hash equality passed. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` | 1 | Expected rejection above 3,293 seconds. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Existing registry schema/bounds pass unchanged. |
| Repository-check line budget | 0 | 4,692 lines under the 4,694 cap. |
| Exact candidate-to-control product/test/fixture input diff | 0 | Product, test, preset, pin, and generator sources match. |
| `git diff --check origin/main` | 0 | No whitespace errors. |

The four-file source review was clean with zero findings in `17-17-CONTROL-REVIEW.md`; the independent plan check was PASS with zero blockers or warnings. Task-owned artifacts, API payloads, logs, and comparisons are removed after this evidence is committed. The smallest next step is deterministic XA padding/EDC normalization with a regression in the existing media-normalization test, followed by a fresh matched split/control pair; that pair is not part of Plan 17-17.

## Plan 17-18: deterministic XA padding and EDC (2026-11-30)

The first-party disc producer now canonicalizes the complete raw XA Form 2 padding range to zero and recomputes
the sector EDC only after the existing duplicate coding-byte correction. The implementation is in reviewed
source commit `c5f56e06aaaf00aed5bfd112f9958a446d062f03`; the expanded regression and unchanged CTest registration
comment are in test commit `cf32522b54bad5e3e884995fa50fdee395cce425`. The independent source review is recorded in
[`17-18-XA-REVIEW.md`](./17-18-XA-REVIEW.md) and found no issues.

The regression's expected EDC comes from the existing independent `tools/gen_ecm.py` implementation, not the new
XA helper. It exercises two complete sectors with nontrivial audio, varied values across all 20 padding bytes,
stale EDCs, both EOF-bit states, subheader and payload changes, little-endian storage, idempotence, malformed
lengths, and a coding-byte mismatch in a later sector. No subheader EOF bit or ADPCM payload byte is changed by
normalization. This is source and test evidence; it does not establish hardware-tested padding semantics.

The old producer's TDD RED run failed only the intended normalization assertion (exit 1); the other test, covering
rejection and atomicity, passed. `gsd_run check tdd-red-evidence .gsd/tdd-evidence/17-18/red.json --raw` returned
`RED_EVIDENCE_OK` (exit 0). After the fix, the exact Python regression passed before review and again after review.
The existing configured CTest selector ran `fixtures.disc.media_normalize` 1/1. No full CI workflow, topology
measurement, or hosted timing request was run for this plan.

The already-built local `build/ci/pins/psxavenc-bin/psxavenc` was available; it was not rebuilt or fetched. Two
separate task-temporary runs both passed the existing media coverage validator, and their `cdda.wav`, `movie.str`,
`xa.xa`, and `media.sha256` files were byte-identical. This proves local repeated-output equality for that
available encoder build only. It does not compare either output with hosted artifacts or establish a topology
effect. `quality.json`, TODO-052, the workflow topology, and the 3,293-second quality ceiling remain unchanged;
TUNE-10 remains open for the fresh matched comparison in Plan 17-19.

### Plan 17-18 command evidence

All checks were local, so there is no hosted run URL. Test and encoder commands ran in the background, were waited
to completion, and their task-owned process IDs were confirmed exited. No product build was needed for this Python
producer/test change.

| Command or check | Exit | Result |
| --- | ---: | --- |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` against the old producer | 1 (expected RED) | `test_normalization_canonicalizes_padding_edc_and_preserves_payload` failed on the planned byte equality assertion; the rejection/atomicity test passed. |
| `gsd_run check tdd-red-evidence .gsd/tdd-evidence/17-18/red.json --raw` | 0 | `RED_EVIDENCE_OK`; semantic inspection confirmed the target assertion was the planned failure. |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` after implementation and after review | 0 | Both unittest cases passed on both runs. |
| `ctest --test-dir build/ci -R '^fixtures\.disc\.media_normalize$' --no-tests=error` | 0 | The existing normalization selector passed 1/1. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | Repository-check code measured 4,692 lines under the 4,694-line cap. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Existing quality schema and bounds passed unchanged. |
| `git diff --check origin/main` | 0 | No whitespace errors. |
| `sh -n` over both exact automated verification bodies; Python AST parse of `tests/fixtures/media_generator.py` and `tools/gen_disc.py` | 0 | Both shell bodies and both Python files parsed successfully. |
| `python3 tools/gen_disc.py --output-dir "$TASK_TMP/first" --encoder build/ci/pins/psxavenc-bin/psxavenc`; same command with `second` | 0, 0 | Existing encoder produced both complete media sets. |
| `python3 tools/gen_disc.py --check-media "$TASK_TMP/first"`; same command with `second` | 0, 0 | Both outputs passed XA, CD-DA, and STR coverage validation. |
| Inline Python SHA-256 manifest validation and byte comparison for `cdda.wav`, `movie.str`, `xa.xa`, and `media.sha256` | 0 | Both manifests validated; the three media files and manifests were byte-identical. |
| UNVALIDATABLE: CMake `-P` parse-only validation | not available | These scripts have no sanctioned parse-only mode; the line-budget and quality scripts were executed as behavior checks above and both exited 0. |

The one-off media manifest and byte comparator was invoked as follows (with `TASK_TMP` set to the task directory
shown below):

```sh
python3 -c 'import hashlib,pathlib,sys; a,b=map(pathlib.Path,sys.argv[1:]); names=("cdda.wav","movie.str","xa.xa");
def rows(root):
 data=(root/"media.sha256").read_bytes(); parsed={line.split(b"  ",1)[1].decode("ascii"):line.split(b"  ",1)[0].decode("ascii") for line in data.splitlines()}; assert set(parsed)==set(names); assert all(parsed[name]==hashlib.sha256((root/name).read_bytes()).hexdigest() for name in names); return data
ma,mb=rows(a),rows(b); assert ma==mb; assert all((a/name).read_bytes()==(b/name).read_bytes() for name in names); print("both manifests verified; cdda.wav, movie.str, xa.xa, and media.sha256 are byte-identical")' "$TASK_TMP/first" "$TASK_TMP/second"
```

The task-owned media directory was `/private/tmp/schwaystation-phase17-18-59941`; its generated media and command
outputs are temporary and are removed after recording this evidence. The ignored TDD RED report is also temporary
and is removed at plan closeout. No generated media or raw logs are committed.

## Plan 17-19 exact full monolithic run (2026-11-30)

The reviewed deterministic source was sent through the existing draft [PR #50](https://github.com/szTheory/schwaystation/pull/50), and its automatic `pull_request` CI run completed successfully. The source head was `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, the base was `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and the run checked out the exact merge ref `35db0713604ea41e01d21a0618c796c4d82438b3`. The reviewed producer source remained at `c5f56e06aaaf00aed5bfd112f9958a446d062f03`; `git diff --name-only c5f56e06aaaf00aed5bfd112f9958a446d062f03..HEAD -- src tests tools` exited 0 with no source paths. The existing complete-diff classifier saw 83 PR files and returned `heavy=true`, `release_inputs=true`, `nightly_full=true`, `pbp_only=false`. At push time there were no staged paths; `.planning/config.json` was modified and `.claude/gsd-executor-prompt-wave-17-14-rv55re.txt` was untracked. Both owner paths were preserved, not staged, and not changed.

The exact automatic [CI run 46387041731, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46387041731) used the required 22-job monolithic route. All 22 expected unique job names and runner labels completed successfully on this head and attempt. The full six-platform matrix, monolithic BE32, hash equality, RetroArch, rehearsal, cleanup, and final `CI required` gate all passed.

| Job | Runner label | Duration | Exact job |
| --- | --- | ---: | --- |
| `title` | `ubuntu-26.04` | 12 s | [141739874657](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739874657) |
| `hygiene` | `ubuntu-26.04` | 66 s | [141739874981](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739874981) |
| `changes` | `ubuntu-26.04` | 9 s | [141739875088](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739875088) |
| `perf` | `ubuntu-26.04` | 105 s | [141739966337](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739966337) |
| `gpu-reference` | `ubuntu-26.04` | 39 s | [141739966479](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739966479) |
| `openbios` | `ubuntu-26.04` | 30 s | [141739966509](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739966509) |
| `nofp (ubuntu-26.04)` | `ubuntu-26.04` | 20 s | [141739966512](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739966512) |
| `nofp (ubuntu-26.04-arm)` | `ubuntu-26.04-arm` | 14 s | [141739966520](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141739966520) |
| `wasm32` | `ubuntu-26.04` | 308 s | [141740226963](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740226963) |
| `asan` | `ubuntu-26.04` | 1,297 s | [141740226988](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740226988) |
| `be32` | `ubuntu-26.04` | 4,124 s | [141740227001](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227001) |
| `build (macos-x64)` | `macos-15-intel` | 1,167 s | [141740227022](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227022) |
| `build (linux-arm64)` | `ubuntu-26.04-arm` | 316 s | [141740227056](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227056) |
| `build (windows-arm64)` | `windows-11-arm` | 532 s | [141740227063](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227063) |
| `build (macos-arm64)` | `macos-15` | 424 s | [141740227142](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227142) |
| `build (linux-x64)` | `ubuntu-26.04` | 489 s | [141740227264](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227264) |
| `build (windows-x64)` | `windows-2025` | 616 s | [141740227433](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141740227433) |
| `rehearsal` | `ubuntu-26.04` | 323 s | [141750199423](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141750199423) |
| `retroarch` | `macos-15` | 120 s | [141750199578](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141750199578) |
| `cleanup` | `ubuntu-26.04` | 19 s | [141753056798](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141753056798) |
| `hash-equality` | `ubuntu-26.04` | 7 s | [141776566585](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141776566585) |
| `CI required` | `ubuntu-26.04` | 8 s | [141776649115](https://github.com/szTheory/schwaystation/actions/runs/46387041731/job/141776649115) |

The exact `CI required` producer recorded **4,170 seconds** and fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`, with route inputs `CI_HEAVY=true`, `CI_CALLED=false`, and `CI_RELEASE_INPUTS=true`. The existing fingerprint was `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de`, so the producer reported this workload unbaselined and did not apply a bound. The exact local comparator `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` exited 1 because 4,170 is above the unchanged 3,293-second ceiling. The value is retained as a control result; `quality.json` is unchanged and TODO-052 remains pending.

The producer's complete DAG arithmetic from this run's exact Jobs API data is: changes 9 s + OpenBIOS 30 s + monolithic BE32 4,124 s = 4,163 s; hash equality adds 7 s, yielding the 4,170-second critical path. For the release branch, the slowest of six platform builds was macOS x64 at 1,167 s: changes + OpenBIOS + max platform build + rehearsal 323 s + cleanup 19 s = 1,548 s. Other producer branches were shorter: ASan 1,336 s, RetroArch 1,326 s, WASI 347 s, no-float 29 s, perf 114 s, GPU-reference 48 s, hygiene 66 s, and title 12 s. The BE32 job included artifact/setup, native CHD generator, PowerPC toolchain, configure/build, test and report upload; CTest itself reported 4,011.60 s real time over 694 portable tests. Its `10,814.80 sec*proc` statistic is aggregate process time, not wall time.

The run started at `2026-11-30T09:03:43Z` and completed at `2026-11-30T10:13:31Z` (4,188 s workflow elapsed). Across 22 jobs, raw runner occupancy summed to 10,045 s (167.4 runner-minutes); API queue waits summed to 45 s, with a 5 s maximum and 2 s median. These are observed wall durations, not billed cost or CPU usage; runner CPU/load and billing data are unavailable. The exact producer integer, not workflow elapsed, is the measurement.

### Plan 17-19 exact run and preflight commands

| Command/check | Exit | Result |
| --- | ---: | --- |
| PR #50 file-list API plus exact changed-source classifier | 0 | 83 paths; `heavy=true`, `release_inputs=true`, `nightly_full=true`, `pbp_only=false`. |
| `ctest --preset ci --show-only=json-v1` and sorted portable inventory comparison | 0 | 694 unique expected portable names; the run report was independently checked against this set. |
| `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | 0 | Workflow pin checks passed. |
| `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | 0 | Workflow timeout checks passed. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | 0 | 4,692 lines under the 4,694-line cap. |
| `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` | 0 | Disc workflow registration control passed. |
| `cmake -DROOT=. -P tests/cmake/budgets.cmake` | 0 | Documentation/testing byte budget passed at 61,439 / 61,440. |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` | 0 | Deterministic media normalization tests passed. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Registry schema and existing bounds passed. |
| `git diff --check origin/main` | 0 | No whitespace errors. |
| `sh -n scripts/classify-changes.sh && sh -n scripts/ci-critical-path.sh` | 0 | Both shell scripts parsed. |
| `act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase17-plan15-act-cache-20261129 --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan15-preflight-20261129-0320/pull_request.json --workflows .github/workflows/ci.yml --json pull_request` | 0 | Pull-request route parsed with the established sanitized payload; this proves routing only. |
| `git push origin phase/17-a-measured-and-trustworthy-playability-baseline` | 0 | One existing-PR source push; it generated the automatic run above. No workflow dispatch or retry was sent. |
| `gh api repos/szTheory/schwaystation/actions/runs/46387041731` | 0 | Exact run/head/base/attempt status and URL. |
| `gh api repos/szTheory/schwaystation/actions/runs/46387041731/jobs?per_page=100` | 0 | Exact 22 jobs, names, labels, timestamps and conclusions. |
| `gh api repos/szTheory/schwaystation/actions/runs/46387041731/artifacts?per_page=100` | 0 | Exact artifact IDs and API digests; detailed preserved outputs follow in the input contract below. |
| `cmake -DJUNIT=<exact-run>/be32-junit-monolithic/junit.xml -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake` | 0 | Unchanged checker reported all 694 portable tests exactly once. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` | 1 (expected) | Exact observed integer is 877 s above the unchanged ceiling. |

`act --dryrun` cannot establish hosted PowerPC/QEMU behavior, actual runner image, GitHub permissions, exact artifact transport, RetroArch, release rehearsal or hosted timing; those hosted checks all passed in this run. The automatic [Nightly run 46387042004](https://github.com/szTheory/schwaystation/actions/runs/46387042004) also completed successfully: seven workload jobs passed and the pull-request-only `report` job was correctly skipped. Its longest path was `changes` 8 s → `fuzz` 894 s = 902 s; summed runner occupancy was 1,190 s and summed queue wait 16 s (maximum 4 s). It is separate from the CI metric and is not included in the 4,170-second DAG.

This is the complete monolithic input control for Plan 17-20. The historic 4,170/2,921-second pair remains unmatched, and this new 4,170-second result has a different exact fingerprint from Plan 17-17. No topology comparison or quality-bound change is inferred. Plan 17-20 may proceed with its reviewed candidate only after matching its raw inputs and observed image/tool versions against the contract recorded next.

### Plan 17-19 preserved original-input contract

The run's exact source identity is PR head `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and merge checkout `35db0713604ea41e01d21a0618c796c4d82438b3`. The current product/test/media-normalizer input is reviewed source commit `c5f56e06aaaf00aed5bfd112f9958a446d062f03`; the exact diff from that source revision through the PR head contains no `src`, `tests`, or `tools` paths. Plan 17-20 must carry this deterministic input and compare only the declared workflow/timing topology patch against this control.

| Exact-attempt artifact | ID | Actions API SHA-256 digest | ZIP verified |
| --- | ---: | --- | --- |
| `openbios-handoff` | 15361520801 | `abff0ab955791f85f162377e9ce3bc8b2bf1c62ab1526365bb705fa13201e840` | yes |
| `disc-media-handoff` | 15361835296 | `9aff48564701ecd09339643059ada6cf02be96d07bc0109865f0a9315937e4c4` | yes |
| `be32-junit-monolithic` | 15368776131 | `dc578b486fef9ca64c43a88c9b0b288c48684bead336dabfd9852a31b8ffb7bd` | yes |
| `hashes-be32` | 15369575763 | `9e21f97563e3db3bca320423a13b2e579601d370a259310cea6b3ac85cec19eb` | yes |
| `hashes-linux-x64` | 15361158495 | `796f545806630dd98b505ac22f8b55969e0474db3b64a2162624c241114e250a` | yes |
| `hashes-linux-arm64` | 15361307355 | `f5ce8d22a8bfd16c9bb20357b23b42f72115e9c3b8f505a49b4a0d63d07d4a06` | yes |
| `hashes-macos-arm64` | 15360574433 | `f60fcad106ab05ce9c82eba0a600418bc99341b40cf3210fc2c099d76d9d2457` | yes |
| `hashes-macos-x64` | 15362471518 | `9a15d7dca739747ad04c4ea427f797042d135cb46c6973f36176d13b72f2b578` | yes |
| `hashes-windows-x64` | 15362275986 | `7f3673ba0fe20753aac0ea41b84cd7cba5b3ead74f485d6030ea5e3638d557e8` | yes |
| `hashes-windows-arm64` | 15360844804 | `d4ee7edd2cd807a2aae98eee8ff2127202de0d70667feeeb2381d6d013e5a13c` | yes |
| `hashes-wasm32` | 15362160090 | `3963ad5d52c7ee36d7221a8330b065df993d994bc109a74e8c7922f49f7aa8f8` | yes |

All eight exact-run hash artifacts contain the same 124-line `hashes.txt` payload with SHA-256 `964aaf2c1032d9a4f4a1b984cc98d0d818bdfba7f77381b5fee109f3f525ef16`. The 694 JUnit testcase names are unique, have no failures/errors/skips, and exactly equal the sorted 694-name `^portable$` CTest inventory; both saved sorted-name lists have SHA-256 `3c5bdbd106893367dd75699d89370a6a18b354a95710cced5e6b2e79505da73c`. The unchanged `check_junit.cmake` exited 0 and reported 694 tests exactly once.

The preserved run-local media payloads are `cdda.wav` (17,684 bytes; SHA-256 `70c81bf7b244649c2102960faabf1ffe28c1068b8dadb42d9f5cec6ae93ebe24`), `movie.str` (20,480 bytes; `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`), and canonical `xa.xa` (7,008 bytes; `760e14b268cb4aa38055d9f49d5486af8ab25f31b9d164d32ca8284e836a4e28`). `media.sha256` is `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8` and its three rows validate against those exact bytes. The run-local 524,288-byte `openbios.bin` SHA-256 is `92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8`; `openbios-fast.bin` is `46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78`.

Observed hosted environment: runner image `ubuntu-26.04`, version `20261122.9.1`, runner-images release `ubuntu26/20261122.9`; host C/C++ compiler GNU 15.2.0; PowerPC GCC/G++ packages `15.2.0-16ubuntu1cross1` (wrapper package `4:15.2.0-5ubuntu1`); `qemu-user` package `1:10.2.1+ds-1ubuntu3.3`; libav package `7:8.0.1-3ubuntu2` with pkg-config modules libavformat 62.3.100, libavcodec 62.11.100, libavutil 60.8.100, libswresample 6.1.100, and libswscale 9.1.100; `pkg-config` 2.5.1; pinned `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. Plan 17-20 must observe these versions on its candidate route and compare them with this control, not infer equivalence from the `ubuntu-26.04` label.

The exact downloaded/extracted API payloads, all eight manifest files, `junit.xml`, expected/observed portable-name lists, exact run logs, and metadata are retained at `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731`. This is the shared control/candidate handoff owned by Plans 17-19 and 17-20; preserve it until Plan 17-20 completes and the orchestrator verifies cleanup. The control satisfies Plan 17-20's completeness, raw-input, source-revision, scratch, and observed-image/tool precondition. It is numerically outside the current interval; that is recorded without relaxing bounds and does not make the complete control an ineligible reference.

## Plan 17-20 controlled split candidate (2026-11-30)

### Identity, review and complete route

The candidate was frozen from `c988896a3b776645c57aaa37be30dd8931269c25` by restoring only `.github/workflows/ci.yml`, `scripts/ci-critical-path.sh`, `tests/cmake/quality_controls.cmake`, and `tests/cmake/workflows.cmake`. Independent focused review against the normalized inputs and full release-input route was clean, with no blockers, warnings, or information findings; see [17-20-SPLIT-REVIEW.md](17-20-SPLIT-REVIEW.md).

Candidate [PR 50 CI run 46406715785, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46406715785) used head `c536bdfef69d3bb1930c889b36a933d4c0bc1314`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and hosted merge checkout `10f1a9800899b74abc5c12469d04367ff004879f`. The deterministic product/test/media source remained `c5f56e06aaaf00aed5bfd112f9958a446d062f03`; there were no `src`, `tests`, or `tools` changes. The route was `CI_HEAVY=true`, `CI_CALLED=false`, `CI_RELEASE_INPUTS=true`. All 24 expected unique jobs completed successfully, including the three shards, six platform builds, WASI, ASan, both no-float jobs, hash equality, RetroArch, release rehearsal, cleanup, and `CI required`. The separately auto-triggered [Nightly run 46406716018](https://github.com/szTheory/schwaystation/actions/runs/46406716018) passed all seven workload jobs; its PR-only report job was correctly skipped. It completed in 911 s, with 1,252 s raw runner occupancy and 17 s total queue wait (maximum 4 s, median 2 s). Its longest path was changes (8 s) → fuzz (899 s) = 907 s. The Actions timing API reported 0 billable milliseconds for this run.

The three JUnit artifacts represent exactly the control's 694 portable cases, with unchanged name, classname, and status fields, no duplicate, missing, extra, failed, errored, or skipped case, and required 692/1/1 broad/audio/movie ownership. A merged report passed the unchanged checker:

```sh
cmake -DJUNIT=/private/tmp/schwaystation-phase17-plan20-task2.ZP14D7/merged-candidate-junit.xml -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake
```

Exit 0; `check_junit: 694 tests ran once each`. The reports are [broad job 141807323434](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141807323434), [audio job 141807323276](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141807323276), and [movie job 141807323518](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141807323518).

### Exact-attempt artifacts and raw-input equality

The [run's Actions artifacts API](https://github.com/szTheory/schwaystation/actions/runs/46406715785) returned the 13 relevant exact-attempt artifacts below. Each ZIP was downloaded with `gh api 'repos/szTheory/schwaystation/actions/artifacts/<ID>/zip' > <task-temp>/<name>.zip`; `shasum -a 256` matched the digest in the same run's API artifact record for every row (exit 0 each).

| Artifact | ID | Actions API ZIP SHA-256 |
| --- | ---: | --- |
| `be32-junit-broad` | 15375281441 | `c67e0c4ce9b29f81d2545766769c37b55cfe2e69f0e8de28a7ad916c85a865cd` |
| `be32-junit-audio` | 15372619813 | `67fffd828b204b9ea4e24a3b1ccfa434638c4ab1a438e9e26b0bc3172223e7af` |
| `be32-junit-movie` | 15372879387 | `b9c36a2a8ad33c997d88d18833272818f94006555a936aa4a61e150504b1a376` |
| `hashes-be32` | 15374971707 | `42cc41764cda4142b6614018da1ece87d2aea05deca749bec57c47be3279b955` |
| `hashes-linux-arm64` | 15373556310 | `7d80c73b4e5d11e9520af50c3f5de3d0bb158ef0d58a011d30fb0aec3006f158` |
| `hashes-linux-x64` | 15373112034 | `5b53186c78ae8dc5c6e038c65d71fe8244b6416d4ca3c0319e2d03d7f812a675` |
| `hashes-macos-arm64` | 15372632080 | `8ccc35914cddbf71d50625501092cdcf701db59e421e76e9bcb0b54fda3061cc` |
| `hashes-macos-x64` | 15373407075 | `33fc43f85aa863735c04cd38e34d20198bb63faae14bc8f21efa0bb6cb847844` |
| `hashes-wasm32` | 15372237598 | `b3099e1d23a4659aab8ecc07d3861a3bbb9c5267bb07b6969adc5fc5056c0ed9` |
| `hashes-windows-arm64` | 15373596892 | `c04ea8eb0527d6bcee444428934d88df913697cd37e018a0ddd9a63937865170` |
| `hashes-windows-x64` | 15372327023 | `7ce7a3f019d1d719b6f0b622ca18fea8490ba3f9669b754ce67b7ae12ee86aa1` |
| `openbios-handoff` | 15372990933 | `1e059f9d169945605d5e6f943ad6c96c843a5cee8cd2c31b85e6f680563daf8d` |
| `disc-media-handoff` | 15372796106 | `898f9103cd342a7bc7765cf40cc330b7d4a0b7158bc5ba4788b56104934d324e` |

The extracted candidate `cdda.wav`, `movie.str`, `xa.xa`, `media.sha256`, `openbios.bin`, and `openbios-fast.bin` are byte-identical to the preserved control files; their SHA-256 values are exactly those listed for the control above. Each of the eight candidate `hashes.txt` files is byte-identical to its control counterpart and to every other candidate hash file: 124 rows and SHA-256 `964aaf2c1032d9a4f4a1b984cc98d0d818bdfba7f77381b5fee109f3f525ef16`.

The exact hosted image and tools match the control, not just the runner label: image `ubuntu-26.04`, version `20261122.9.1`, release `ubuntu26/20261122.9`; GNU C/C++ 15.2.0; PowerPC GCC/G++ `15.2.0-16ubuntu1cross1`; `qemu-user` `1:10.2.1+ds-1ubuntu3.3`; libav `7:8.0.1-3ubuntu2), with detected modules libavformat 62.3.100, libavcodec 62.11.100, libavutil 60.8.100, libswresample 6.1.100, and libswscale 9.1.100; pkg-config 2.5.1; and pinned psxavenc `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. The candidate shard runner labels exactly match the control's BE32 label, and all other common job labels match. Evidence is in [OpenBIOS job 141807047921](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141807047921) and the three BE32 logs.

### Candidate complete-DAG measurement and decision

The exact [CI required job 141825774086](https://github.com/szTheory/schwaystation/actions/runs/46406715785/job/141825774086) ran `scripts/ci-critical-path.sh` and printed:

```text
ci timing: measured=2128 s fingerprint=cfcca04a3094b68b71fd3f5485608ec91f02b3a30257df39f396dfdf3af0be4c
ci timing: unbaselined workload (recorded=453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de); comparison deferred until the fingerprint is refreshed
```

The exact producer was reproduced locally from the complete terminal Jobs API page, normalizing only its own `CI required` row back to `in_progress` with the recorded start time (the state when the producer ran). This command exited 0 and returned the same integer and fingerprint:

```sh
env GITHUB_SHA=c536bdfef69d3bb1930c889b36a933d4c0bc1314 GITHUB_PR_HEAD_SHA=c536bdfef69d3bb1930c889b36a933d4c0bc1314 GITHUB_RUN_ID=46406715785 GITHUB_RUN_ATTEMPT=1 GITHUB_EVENT_NAME=pull_request GITHUB_HEAD_REF=phase/17-a-measured-and-trustworthy-playability-baseline CI_HEAVY=true CI_CALLED=false CI_RELEASE_INPUTS=true CI_JOBS_FILE=/private/tmp/schwaystation-phase17-plan20-task2.ZP14D7/jobs-producer-snapshot.json scripts/ci-critical-path.sh
```

The producer's DAG arithmetic is 18 s changes + 28 s OpenBIOS + max(2,070 s broad, 1,232 s audio, 1,460 s movie) = 2,116 s through BE32; hash equality adds 12 s, so the critical path is 2,128 s. That is 2,042 s shorter than the 4,170-second control. The authoritative numeric comparator nevertheless exited 1:

```sh
cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2128 -P tests/cmake/quality.cmake
```

Output: `quality: ci.critical_path_s: measured 2128 is below floor 2249`. The candidate misses the unchanged floor by 121 seconds. The run started at `2026-11-30T11:09:51Z` and completed at `2026-11-30T11:45:39Z` (2,148 s workflow elapsed). Across 24 jobs, raw runner occupancy was 9,752 s, queue waits summed to 74 s (maximum 23 s, median 2 s). The Actions timing API reported 0 billable milliseconds; runner CPU/load are unavailable. The three shard jobs consumed 4,762 runner-seconds versus 4,124 for the monolithic control. Their test-step start offsets totaled 312 s versus 77 s for the one control setup, demonstrating repeated setup work. Full-route raw occupancy was 293 s lower than the control's 10,045 s; this is separate from the critical-path metric.

**Disposition:** Do not retain the split. The pair preserves all input, image/tool, test, and route requirements and proves a shorter complete DAG, but the candidate producer is outside the unchanged quality interval. Task 3 restored the reviewed monolithic four-file source byte-for-byte from control head `b0acf015ab14dce612af0dbed8ff90167c6b22bf`; leave TODO-052 pending and keep `quality.json` and its `453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de` fingerprint unchanged. Do not widen the interval, refresh the fingerprint, or request another candidate run. Fresh Phase 17 verification and the normal changed-head route remain required.

## Plan 17-22 exact matched two-lane result (2026-11-30)

### Preflight and identity

The retained monolithic control is [PR run 46387041731, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46387041731), source `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, producer 4,170 seconds, fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`. Its ten-file handoff remains at `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731`.

The reviewed broad/media candidate was pushed once to existing draft [PR #50](https://github.com/szTheory/schwaystation/pull/50), with no force push, workflow dispatch or rerun. The exact automatic [CI run 46444103198, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46444103198) used PR head `18b6ba0eb98f6a478a7b5035abf7f78b0bd78fb5`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and tested merge `72cb17e3eb43caf7f1157a1a9798e9b429296ac1`. Immediately before the push, the live PR was open on the expected prior head `c536bdfef69d3bb1930c889b36a933d4c0bc1314` and same base; the test-merge matched that identity and no CI run was active. The candidate's five reviewed files still matched their frozen SHA-256 values: workflow `32d77d30dc38ae50b75ba03548d3e581363da9b2b8bd694a2954e0141111f5dd`, producer `d1336dd0d564264ef63a7c6b2b6b2cb28767a38dd489908cbb012566c2cb0dd8ec`, quality controls `b95f84dc8bd1530d4210b16b00f2f4cc0c352e4ec779199524f06f70543ccc16`, workflow controls `e654a59eefab6594760edfc438d6ffe919155f6b0bfee0c6b4757953fde258cd`, and guide `4ab9cdf2413db71371a5398f4374a90c99e0deb441ee0ab4756301a2beb1fc0d`. Only the already reviewed Markdown hard-break cleanup changed in the Plan 17-21 review file; its current digest is `86fec0dc9432441251fa7a73e4f0aa9511b63213e7f7aa3c5061777c1bcaf97d`.

The exact PR changed-file classifier returned `heavy=true`, `release_inputs=true`, `nightly_full=true`, `pbp_only=false`. The portable selector preflight reported 694 unique cases: broad owns 692, media owns exactly `libretro.host` and `libretro.input.movies` (2); the sets are disjoint and their union equals the inventory. No product source or fixture-generator input changed from the normalized matched control.

### Complete CI route and timing

All 23 expected unique jobs succeeded on the exact head and attempt. Job IDs link to the exact run attempt:

| Job | ID | Job | ID |
| --- | ---: | --- | ---: |
| `title` | [141936728354](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936728354) | `hygiene` | [141936728728](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936728728) |
| `changes` | [141936728802](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936728802) | `openbios` | [141936832542](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832542) |
| `gpu-reference` | [141936832522](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832522) | `perf` | [141936832719](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832719) |
| `nofp (ubuntu-26.04)` | [141936832668](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832668) | `nofp (ubuntu-26.04-arm)` | [141936832509](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832509) |
| `be32 (broad)` | [141938222438](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222438) | `be32 (media)` | [141938222391](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222391) |
| `wasm32` | [141938221809](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938221809) | `asan` | [141938221877](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938221877) |
| `build (linux-x64)` | [141938222607](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222607) | `build (linux-arm64)` | [141938222440](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222440) |
| `build (macos-x64)` | [141938222507](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222507) | `build (macos-arm64)` | [141938222452](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222452) |
| `build (windows-x64)` | [141938222471](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222471) | `build (windows-arm64)` | [141938222502](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222502) |
| `retroarch` | [141947717620](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141947717620) | `rehearsal` | [141947717843](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141947717843) |
| `cleanup` | [141951554968](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141951554968) | `hash-equality` | [141964965191](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141964965191) |
| `CI required` | [141965110541](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141965110541) | | |

The exact `CI required` producer log printed `ci timing: measured=2485 s fingerprint=316ea0b45c7636b9d567d125e91a1de787fb7e3f0c5f4ebd84ae8333a19df13e`. Its exact Jobs API snapshot reproduces the integer and fingerprint locally with `scripts/ci-critical-path.sh` (exit 0); the only normalization resets that producer's own job row to its actual in-progress state at `2026-11-30T15:35:42Z`. The producer arithmetic is changes 8 s + OpenBIOS 123 s + max(broad 1,590 s, media 2,343 s) + hash equality 11 s = 2,485 s. The longest other required branch is shorter; the six-platform build route, rehearsal and cleanup are included in the complete Jobs API graph.

The unchanged comparator command `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=2485 -P tests/cmake/quality.cmake` exited 0 and reported the measurement within the existing inclusive 2,249–3,293-second interval. The candidate is 1,685 seconds below the exact matched 4,170-second control and is strictly above the floor; neither bound changed. This pair is a controlled, complete-route topology comparison, not a general CI speedup or billing claim.

Run 46444103198 started at `2026-11-30T14:54:07Z` and completed at `2026-11-30T15:35:50Z` (2,503 seconds elapsed). Across 23 jobs, summed runner occupancy was 10,050 seconds, total queue wait 55 seconds, median 2 seconds, maximum 4 seconds. The prior control used 10,045 raw runner-seconds and 45 seconds queue wait; candidate raw occupancy is 5 seconds higher (0.05%). The critical route's wall time fell 1,685 seconds; concurrent raw occupancy did not. Actions timing API returned 0 billable milliseconds for all jobs; this is not a dollar-cost measurement. Automatic companion [Nightly run 46444103062](https://github.com/szTheory/schwaystation/actions/runs/46444103062), attempt 1, completed its seven workload jobs successfully and correctly skipped its PR-only report job; its elapsed duration was 916 seconds, raw occupancy 1,193 seconds, total queue wait 14 seconds, and longest path 911 seconds (changes 5 s → fuzz 906 s). It is separate from the CI producer.

### Exact attempt artifacts, JUnit, raw inputs and tools

Actions API ZIP digests were checked against each exact-attempt download before extraction. The retained control comparison used the ten-file handoff at `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731`; candidate downloads and logs were kept in disposable Plan 17-22 task scratch during comparison and removed after review. The run URL, artifact IDs/digests, exact outputs and comparison results above remain the durable evidence.

| Artifact | ID | API ZIP SHA-256 |
| --- | ---: | --- |
| `openbios-handoff` | 15389643913 | `6668ab8c1f9ddc5f1b9a33eb9715fdb6e60b0698990e7d8ad1cd938e2c02a230` |
| `disc-media-handoff` | 15389514219 | `282b48142131fbbb689e93d41e9ec9fb02cf3739dd31665e8bfb01fa701d30c3` |
| `be32-junit-broad` | 15393297059 | `480ee47eb73c7b632e2920d3afd2145b07f423c77ea4b6e1d406174dac660795` |
| `be32-junit-media` | 15393444159 | `1d6127f7778c50c976b709cc47d639e2e36d43a6c7ec7a6d23c6bc4f4e54b55a` |
| `hashes-be32` | 15393112438 | `7e2ce91c1cd641643a720dfbc9e84051c85fd2072a8f8426765d9db0543c18a3` |
| `hashes-linux-x64` | 15392130194 | `7b9b431d77169972d3bb0b9e9ece867bc6f5f9f195ff2c2ab3adb21e92c75b7d` |
| `hashes-linux-arm64` | 15391900557 | `841e361f22d42756417a07fc23388e827c3125a0ac32f8c5f91734b38ce34e98` |
| `hashes-macos-arm64` | 15391312990 | `7d58bfc83c72c27d511e5e9de7c5085cc022e84c34900d4788f0fb9a50ec0174` |
| `hashes-macos-x64` | 15391434026 | `f86ff8a185dc0ba50c4f354bd788294a93d0244ea14ff922be3d44c6900bfaee` |
| `hashes-wasm32` | 15391802296 | `6d1bdfde7f81f921745aacda41f2dc28ef67957fd671121593e4d2f94fe0b2ea` |
| `hashes-windows-arm64` | 15390614942 | `9fd74ee8d8fb8358a69a5879b7fb90563b76718d534773e93beb94cbaab2d81a` |
| `hashes-windows-x64` | 15392455356 | `aa088cfa84b6b5f7c10ed9394cde77ee1bd8856ec16ec04a84e194cbc52a0edf` |

The unchanged merged JUnit checker ran against broad/media reports and `tests/inventory/ci.txt`; it exited 0 and found 694 tests exactly once. Broad contained 692 passes; media contained the two expected names only. Their classname/name/status multiset equals the monolithic control's 694 testcases, with no overlap, omissions, extras, duplicates, failures, errors or skips. The raw media outputs `cdda.wav`, `movie.str`, `xa.xa`, `media.sha256`, both OpenBIOS outputs and all eight 124-row `hashes.txt` outputs were byte-identical to control; the eight hashes also matched one another. Candidate derived SHA-256 values equal control: `cdda.wav` `70c81bf7b244649c2102960faabf1ffe28c1068b8dadb42d9f5cec6ae93ebe24`; `movie.str` `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`; `xa.xa` `760e14b268cb4aa38055d9f49d5486af8ab25f31b9d164d32ca8284e836a4e28`; `media.sha256` `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8`; `openbios.bin` `92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8`; `openbios-fast.bin` `46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78`; each `hashes.txt` `964aaf2c1032d9a4f4a1b984cc98d0d818bdfba7f77381b5fee109f3f525ef16`.

Actual candidate setup logs were read from OpenBIOS [job 141936832542](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141936832542), broad [job 141938222438](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222438), and media [job 141938222391](https://github.com/szTheory/schwaystation/actions/runs/46444103198/job/141938222391). They match the control values exactly: image version `20261122.9.1`, release `ubuntu26/20261122.9`; host GNU C/C++ 15.2.0; PowerPC GCC/G++ `15.2.0-16ubuntu1cross1` (wrapper package `4:15.2.0-5ubuntu1`); binutils `2.46-3ubuntu2.1`; qemu-user `1:10.2.1+ds-1ubuntu3.3`; libav package `7:8.0.1-3ubuntu2`, with libavformat 62.3.100, libavcodec 62.11.100, libavutil 60.8.100, libswresample 6.1.100 and libswscale 9.1.100; pkg-config 2.5.1-4; and pinned psxavenc `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. These are observed versions from setup logs, not inferred from runner labels.

The exact candidate producer was reproduced locally from the completed exact-attempt Jobs API snapshot, with only its own row reset to in-progress at the observed start time. The local replay, merged JUnit check, and unchanged comparator all exited 0. The stored workflow fingerprint projection excludes `quality.json` and planning evidence; later registry/TODO edits therefore cannot change this producer fingerprint. Tooling establishes this hosted-runner result and preserved fixtures only; it does not establish owner-hardware performance or billing savings.

**Selection evidence:** all Plan 17-22 preconditions and completeness checks pass, the exact integer is strictly below 4,170 and inside the unchanged interval, and the preserved bytes/JUnit identity match. The two-lane candidate remains selected pending fresh Phase 17 verification. No phase requirement is closed by this selection alone. The current requirement disposition and phase handoff are summarized in [`17-DELIVERY-EVIDENCE.md`](17-DELIVERY-EVIDENCE.md), which links back to this exact measurement record.

### Independent final review and cleanup (2026-11-30)

An independent static review of the final selected source, prior candidate review, exact measurement/baseline evidence, guide, registry projection proof and completed TODO returned **no blocking findings**. It verified that the source matches the previously reviewed selector correction, all 23 jobs succeeded, the 2,485-second exact result and fingerprint are consistent with the 4,170-second control and unchanged bounds, and the recorded artifact/JUnit/input/tool comparisons agree. It confirmed that `quality.json` changes only the workload fingerprint and that TODO-052 is in the completed state. The review ran no tests and queried no hosted service; the automated and hosted evidence remains the separately recorded evidence above.

The review's only informational note asked that disposable scratch paths not remain as live locations in the committed record. The candidate artifact downloads, logs, local clone and check outputs were verified as belonging only to Plan 17-22, with no active task child process, then removed. The shared ten-file control handoff at `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731` was preserved unchanged. Remote run/artifact links and exact ZIP digests above are the retained evidence references.
