# Phase 17 BE32 shard review

**Disposition:** The phase branch carries a frozen three-shard BE32 candidate, locally checked within the unchanged code cap. Keep it unshipped until hosted preservation and critical-path measurements are complete; no speedup is established.

## Current portable selector proof

The existing configured `build/ci` graph was sufficient; no configure, build, or test run was needed. Each command below exited 0 and used `--show-only`, so it enumerated tests without executing them:

```sh
ctest --preset ci --show-only=json-v1 -L '^portable$'
ctest --preset ci --show-only=json-v1 -L '^portable$' -R '^libretro[.]host$'
ctest --preset ci --show-only=json-v1 -L '^portable$' -R '^libretro[.]input[.]movies$'
ctest --preset ci --show-only=json-v1 -L '^portable$' -E '^libretro[.](host|input[.]movies)$'
```

The configured portable set has 694 unique tests. A read-only comparison against the per-directory inventories selected by `tests/inventory/ci.txt` exited 0: every selected inventory was bytewise sorted, names were unique, all selected graph entries had the `portable` label, and the exact partition was audio 1 + movie 1 + broad 692 = 694. The three partitions are pairwise disjoint and their union equals the inventory set. In particular, `libretro.host` and `libretro.input.movies` each appear exactly once.

The existing `tests/cmake/check_junit.cmake` validates expected names in one report and rejects duplicate, missing, failed, errored, or skipped expected tests. It does not reject an unexpected extra testcase and cannot prove ownership or the union across three reports. A candidate therefore needs a one-off union check before any long run:

1. Build the expected name-to-owner map from the portable rows in the directories selected by `tests/inventory/ci.txt`; assign `libretro.host` to audio, `libretro.input.movies` to movie, and all remaining portable names to broad.
2. Parse all three JUnit XML files. For each testcase require a name, `status="run"`, and no `failure`, `error`, or `skipped` child. Reject a name absent from the expected map or present in a report other than its assigned owner.
3. Count names across all reports and require the exact expected set with count one for every name. This catches missing, duplicate, extra, and cross-shard names, including a wrong-shard testcase even when the aggregate count is unchanged.
4. Before a hosted run, generate disposable synthetic reports from the exact current names, accept the complete union, then mutate one case at a time to remove a name, duplicate a name, add an extra name, route a name to the wrong shard, mark a testcase failed, and mark a testcase skipped. Delete the synthetic reports after the proof.

The one-off Python/ElementTree proof used the current CTest JSON names and inventory rows. It exited 0: the complete 694-name union was accepted; each of the six malformed cases was rejected. The synthetic reports and script were task-local under `/private/tmp/schwaystation-phase17-05-20261128` and are removed at closeout. No permanent union harness or shipping gate was added.

## Candidate execution contract

Each matrix job has its own hosted workspace and fixture tree. The candidate reuses the `build/be32` relative path inside those isolated workspaces, with the same `be32-chd` configuration and toolchain; no writable build tree is shared.

| Job | Exact test selection | Private build and fixture roots | Required fixture targets |
| --- | --- | --- | --- |
| broad | `ctest --preset be32-chd -L '^portable$' -E '^libretro[.](host|input[.]movies)$'` | `build/be32/{openbios,disc-media,fixtures,tests}` | `schwaystation-fixtures`, `schwaystation-disc-fixtures`, `schwaystation-legacy-disc-fixtures`, checked CHD fixture generation |
| audio | `ctest --preset be32-chd -L '^portable$' -R '^libretro[.]host$'` | `build/be32/{openbios,disc-media,fixtures,tests}` | `schwaystation-fixtures`; includes `spu_tone.exe`, `schwaystation-run-test`, the libretro host and module |
| movie | `ctest --preset be32-chd -L '^portable$' -R '^libretro[.]input[.]movies$'` | `build/be32/{openbios,disc-media,fixtures,tests}` | `schwaystation-fixtures`; includes `pad_counter.exe`, the libretro host and module |

The derived configuration must preserve `cmake/toolchains/ppc-linux-gnu.cmake`, PowerPC GCC and QEMU, Release mode, warnings-as-errors, `SCHWAYSTATION_TIMEOUT_SCALE=8`, `SCHWAYSTATION_INVENTORY=ci`, `SCHWAYSTATION_CHD=ON`, and `SCHWAYSTATION_BUILD_CHD_TOOL=OFF`. In each job, place the copied native generator at that job's `tests/schwaystation-chd-tool` and set `SCHWAYSTATION_CHD_TOOL_EXECUTABLE` to the matching private path. Keep the current 109-minute job limit and every registered assertion and per-test timeout, including `libretro.host` 360 seconds and `libretro.input.movies` 240 seconds before the configured PowerPC scale. The host test is not a CTest fixture setup; the movie test remains `RUN_SERIAL` within its own job.

All jobs must download the same run-local `openbios-handoff` and `disc-media-handoff`, not regenerate different inputs. Verify both OpenBIOS images against `tests/built/expected.txt` and `tests/built/fast-expected.txt`: the pinned 512 KiB hashes are `92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8` and `46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78`; the source is nugget commit `9db6d88d23c4da7a39b1a4b9729f1e5fff80dec9`. Point each job's `SCHWAYSTATION_DISC_MEDIA_DIR` at its own downloaded media directory. Its `media.sha256` must identify `cdda.wav`, `movie.str`, and `xa.xa`; `cmake/DiscFixtures.cmake` checks those digests before copying them. The shared producer is pinned `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`, archive SHA-256 `622ede1e67d5f3f0228672aa62b8575a2b2d8c745ec7b6c484f31f8f5be3e4b0`.

The broad job retains `runner.hashes_file` and its `disc_fmv_predicates` fixture requirement. Each shard uploads its required `be32-junit-{broad,audio,movie}` report with `if-no-files-found: error`; broad alone uploads `hashes-be32`. `hash-equality` downloads all reports, wraps the unchanged suites without changing their contents, runs the unchanged checker once against the complete portable inventory, then compares exactly eight files byte-for-byte. It depends on the complete BE32 matrix and original build legs; `ci-required` still requires the BE32 matrix and hash comparison. No output is optional.

## Hosted observations and comparison

The latest successful heavy Main CI run in the bounded 40-run inventory is [run 45949888885](https://github.com/szTheory/schwaystation/actions/runs/45949888885), source `53f542a8fa222919f82c5db64b37b312c60361be`, on `ubuntu-26.04`. Its BE32 job [140343426896](https://github.com/szTheory/schwaystation/actions/runs/45949888885/job/140343426896) passed all 694 portable tests. From the job log, `libretro.host` took 1,406.60 seconds, `libretro.input.movies` took 1,018.94 seconds, and total CTest time was 3,974.74 seconds. The movie test started immediately after the host completed; as `RUN_SERIAL`, it began after the other test work had finished. The pre-movie portion was 2,955.80 seconds by subtraction, but that overlaps the host test and is not an isolated broad-shard duration.

The BE32 job wall time was 4,113 seconds. Its pre-test steps for checkout, artifact download and verification, native CHD generator build, cross-toolchain install, and target/fixture configuration totaled 100 seconds. The combined build-and-test step took 4,009 seconds; CTest reports 3,974.74 seconds, leaving about 34 seconds for the build and test startup. A three-job candidate would repeat the measured 100-second setup in the two added workspaces, or about 200 extra runner-seconds before their separate build costs. Those build costs and any isolated shard durations are estimates until a candidate run measures them; this is not a billing estimate.

The same run's required CI dependency path was `changes` (6 s) → `openbios` (59 s) → `be32` (4,113 s) → `hash-equality` (7 s) → `CI required` (3 s). `CI required` passed 4,199 seconds after run creation. The first active job started one second after run creation; the measured transitions from job creation to assignment were one to two seconds on this run. Across 22 active jobs, summed wall durations were 8,552 runner-seconds (142.5 runner-minutes); this is raw occupancy, not billing cost or CPU use. These are one-run observations, not a speedup cohort.

The full Main runs 45949888885 and 45923003995 are separate singleton fingerprints: the selected workflow inputs differ, so they do not form a comparable before/after pair. Other newest runs were light or skipped the full matrix. Those hosted observations include no three-shard candidate run or isolated broad runtime. Plan 17-15 later created a local candidate and ran Act routing validation; neither proves PowerPC/QEMU behavior, artifact transport or hosted timing.

The hosted acceptance remains: identical source, runner, toolchain and workload apart from the declared shard topology; each exact selector produces its required report; the intact reports are merged and accepted by the unchanged full-inventory checker; every fixture, artifact identity, hash, timeout, assertion and required dependency is preserved; the eight-file hash comparison and all required gates pass; and a comparable Main CI run shows a strict reduction in required-DAG critical-path seconds after duplicated setup. The checker still permits unknown extra testcase names, so this does not claim general strict-report behavior. Until the hosted evidence exists, the branch candidate remains unshipped.

## Commands and outcomes

| Command | Result |
| --- | --- |
| `ctest --preset ci --show-only=json-v1 -L '^portable$'` | Exit 0; 694 current portable tests enumerated. |
| Three selector commands above and read-only inventory/label set comparison | Exit 0; disjoint 1/1/692 partition equals the current portable inventory. |
| One-off synthetic JUnit union procedure | Exit 0; positive case accepted and missing/duplicate/extra/wrong-shard/failure/skipped cases rejected. |
| `curl -fsS -H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28' 'https://api.github.com/repos/szTheory/schwaystation/actions/runs/45949888885/jobs?per_page=100'` | Exit 0; exact run/job identities and timestamps. |
| `XDG_CACHE_HOME=/private/tmp/schwaystation-phase17-05-20261128/cache gh run view 45949888885 --repo szTheory/schwaystation --job 140343426896 --log` | Exit 0; exact BE32 test durations and 694/694 result. |
| `git diff --check origin/main` | Exit 0 after the documentation changes. |

No product tests or builds were run. No CI workflow, test inventory, timeout, artifact, or shipping gate was changed.

## Plan 17-14: current graph and lossless report transport

**Runtime/model:** Codex GSD executor, configured model `gpt-6-luna`; runtime instance ID was not exposed. The executor ran in the GSD-created worktree at reviewed base `6d08785563bd24c36df7fb68880f324ae1b447fc`.

The local machine has no `powerpc-linux-gnu-gcc` or `qemu-ppc`, and neither `build/be32` nor `build/ci` existed at task start. Therefore no local PPC graph or PPC execution is claimed. `cmake --preset ci` configured successfully (exit 0, 8.2 seconds). Its actual cache reports Release, warnings-as-errors ON, CHD ON, native CHD tool ON, `SCHWAYSTATION_INVENTORY=ci`, and timeout scale 1. `CMakeLists.txt` defaults to inventory `ci`; `CMakePresets.json` shows `be32-chd` also selects `ci`, Release and warnings-as-errors, but uses the PowerPC toolchain, timeout scale 8, CHD ON, CHD tool OFF, and a copied native generator. The fallback proves name/label registration equivalence only, not compiler, QEMU, command, or execution equivalence.

Compared with the inherited hosted BE32 source `53f542a8fa222919f82c5db64b37b312c60361be`, the current reviewed source is a descendant and the CMake preset, test-registration, inventory-union, selected `ci` inventories and libretro registration files are unchanged. The configure-time `schway_inventory_union` check compares registered names and labels exactly against those inventories. This ties the current graph to the Plan 17-05 evidence without claiming a new BE32 run.

The disposable proof ran with `SCHWAY_PHASE17_GRAPH_PRESET=ci` from the worktree root (exit 0). It compared the complete `^portable$` graph with the sorted selected inventory union and proved 694 unique names partitioned into broad 692, audio 1 (`^libretro[.]host$`), and movie 1 (`^libretro[.]input[.]movies$`); the partitions are disjoint and their union is exact. The current graph also confirms `libretro.host` has timeout 360 and no CTest fixture; `libretro.input.movies` has timeout 240 and `RUN_SERIAL=true`; and `runner.hashes_file` requires both `disc_fmv_predicates` and `openbios_shell` fixtures.

The same one-off command generated three JUnit `testsuite` documents with testcase attributes/status, nested properties, text, `system-out` and `system-err`; it removed only XML declarations and wrapped the untouched suites. Recursive source/merged-child equality passed, including nested text and tails. The unchanged checker accepted the valid union and rejected duplicate-host and missing-movie mutations; a metadata corruption was rejected by the equality check. No checker mode or permanent script was added. The legacy checker permits unknown extra testcase names, so this proof is valid only for the trusted route whose actual graph, static selectors, private outputs and same-run artifact/hash bindings are reviewed before hosted measurement; it does not establish general strict-report behavior.

| Command | Result |
| --- | --- |
| `command -v powerpc-linux-gnu-gcc; command -v qemu-ppc` | No executable path for either PPC prerequisite. |
| `cmake --preset ci` | Exit 0; configured the current ci graph. |
| `ctest --preset ci --show-only=json-v1` plus the plan's inventory/selector/XML proof | Exit 0; exact 694-name graph and 692/1/1 partition; lossless merge passed; duplicate host, missing movie, and metadata corruption rejected. |
| CTest JSON property query for `libretro.host`, `libretro.input.movies`, and `runner.hashes_file` | Exit 0; 360/240-second timeouts, movie serialization, and fixture requirements confirmed. |
| Registration/inventory diff from hosted source `53f542a8fa222919f82c5db64b37b312c60361be` to reviewed base | Exit 0; no relevant CMake or inventory changes. |

The inherited hosted BE32 result remains run `45949888885`, job `140343426896`, 694/694 on Ubuntu 26.04. The local proof enumerates and synthesizes report data only; it does not execute any emulated tests or reproduce PowerPC behavior.

## Plan 17-14: existing-controls budget handoff

At the Plan 17-14 handoff, approved source at `6d08785563bd24c36df7fb68880f324ae1b447fc` measured exactly 4,694 counted lines with the unchanged globs and cap. Its full existing `quality_controls.cmake` exited 0. The checker, workflow, presets and `quality.json` were unchanged at that point.

The only Plan 17-14 candidate was the already-reviewed `compare`/`compare_measured` fold. It was applied to a fresh `git archive HEAD` scratch, preserving the registry call without `METRIC`, all previous comparator inputs and negative regexes, and the exact positive `size.wasm` output assertion (`quality: size.wasm: measured 20;`). The full controls passed (exit 0) and the whole-tree producer measured 4,690/4,694 (exit 0). That exact tested file, SHA-256 `2e4c6019866e88d47e5db7ee9d07276c767e2dee3588c778c99c67ea689c95d8`, was copied into the worktree; `cmp` confirmed byte identity. The integrated full controls passed (exit 0) and the integrated producer again measured 4,690/4,694 (exit 0). Thus the measured Plan 17-14 headroom was **H=4 lines**. Plan 17-15 subsequently tested its complete candidate against that bound; see the next section.

The complete rejected strict-checker/control candidates remain read-only evidence: 4,865 (+171), 4,783 (+89), and the corrected 4,806 (+112). The compare fold is the only retained refactor and saves four lines. The generic subprocess/environment helper was measured at +24 and reverted. The independent audit found no plausible 112-line reduction in the retained existing controls; no generalized refactor hunt or speculative test-control rewrite was attempted. TUNE-10 and TODO-052 remain open.

| Command | Result |
| --- | --- |
| Baseline `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | Exit 0; N=4,694. |
| Baseline `cmake -DROOT=$PWD -DBIN=<task-temp>/baseline-bin -P tests/cmake/quality_controls.cmake` | Exit 0; all existing controls passed. |
| Fresh-archive compare-fold full controls and line-budget producer | Both exit 0; exact tested source gives N=4,690. |
| Integrated-root full controls and line-budget producer | Both exit 0; exact same source gives N=4,690, H=4. |
| `git diff --check` and `git diff --exit-code 50658165539e8ad3c7996da4eafcfe74150586a3 -- tests/cmake/check_junit.cmake .github/workflows/ci.yml CMakePresets.json quality.json` | Exit 0; no checker, workflow, preset or quality-bound change. |

At that Plan 17-14 handoff, no product test, emulated suite, hosted request, selector parser, checker API, workflow edit or quality-bound change had been made. Its configured `build/ci`, archive prototype and test reports were task-owned; the rejected earlier scratch worktrees were not touched.

## Plan 17-15: frozen three-shard candidate

Plan 17-15 source is committed as `a91e94e4101264e8b5895bcf9ab11ba5a2124ab1` (53 insertions, 14 deletions across the workflow, timing producer and two existing controls). The candidate preserves the Plan 17-14 source fold and leaves `quality.json`, `CMakePresets.json`, test registrations, inventories, the JUnit checker, all test assertions/timeouts, pins and the 4,694 cap unchanged. The full counted tree remains **N=4,690** (net delta 0 from Plan 17-14) with **H=4**.

The BE32 matrix has exactly 24 required job identities: `changes`, `hygiene`, `title`, `gpu-reference`, `openbios`, `build (linux-x64)`, `build (linux-arm64)`, `build (macos-arm64)`, `build (macos-x64)`, `build (windows-x64)`, `build (windows-arm64)`, `asan`, `nofp (ubuntu-26.04)`, `nofp (ubuntu-26.04-arm)`, `be32 (broad)`, `be32 (audio)`, `be32 (movie)`, `wasm32`, `hash-equality`, `retroarch`, `perf`, `rehearsal`, `cleanup`, and `CI required`. Each shard gets a private hosted workspace and uses the unchanged `be32-chd` preset, fixture setup, run-local OpenBIOS/media inputs, timeout, warnings and toolchain settings.

| Shard | Exact selector | Required report | Hash ownership |
| --- | --- | --- | --- |
| `be32 (broad)` | `ctest --preset be32-chd --output-on-failure -L '^portable$' -E '^libretro[.](host|input[.]movies)$'` | `be32-junit-broad` from `build/be32/junit.xml` | Uploads `hashes-be32` |
| `be32 (audio)` | `ctest --preset be32-chd --output-on-failure -L '^portable$' -R '^libretro[.]host$'` | `be32-junit-audio` from `build/be32/junit.xml` | None |
| `be32 (movie)` | `ctest --preset be32-chd --output-on-failure -L '^portable$' -R '^libretro[.]input[.]movies$'` | `be32-junit-movie` from `build/be32/junit.xml` | None |

The Plan 17-14 graph proof still gives the exact 692/1/1 partition over 694 portable names. Common artifact identity is retained: the jobs consume the same `openbios-handoff` and `disc-media-handoff`; the pinned 512 KiB OpenBIOS SHA-256 values remain `92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8` and `46a56670f8548d20174b144f8dd8c6898ce7008888e0eec84b2a7d57926c0c78`; `media.sha256` still covers `cdda.wav`, `movie.str`, and `xa.xa`. Each report upload is required with `if-no-files-found: error`. `hash-equality` downloads all three to owner directories, removes only XML declaration lines in a data-only block, wraps the unchanged suites under one `testsuites` element, invokes the unchanged checker once on `tests/inventory/ci.txt` with `LABELS=portable`, then runs the existing exact eight-file hash comparison. Only broad owns `hashes-be32`; the matrix remains a required dependency of hash comparison and `CI required`.

The changed controls keep the previous timing and workflow cases. The timing producer now checks the exact 24 job names, takes the maximum of broad/audio/movie, and adds the measured `hash-equality` duration after that path. The existing timing fixture now supplies all three identities. The workflow assertion statically binds each exact selector to its CTest invocation, report path and matrix artifact, verifies broad-only hash ownership, and checks the three explicit report download paths, merger markers and unchanged checker invocation. A wrong broad selector and a wrong shard artifact-name mutation each made the existing workflow control fail.

The disposable exact-block probe generated the full 694-name owner partition, executed the shell merger block extracted from the workflow, and recursively compared every original suite with its merged child (tags, attributes, text, ordered descendants and nested tails, ignoring only the outer suite tail). It accepted the full report with the unchanged checker, rejected duplicate-host and missing-movie mutations, and rejected a metadata-only corruption in the equality check. It did not add a strict checker or claim that unknown extra names are rejected by the legacy checker; the evidence applies to this trusted exact graph/selector/artifact route.

The timing probes exited 0. Each of the three possible longest shards independently produced the expected synthetic 25-second max-shard path; a true release-input case measured 25 seconds when that shard path dominated and 42 seconds when the rehearsal/cleanup path dominated. The producer rejected each shard when missing, failed, skipped or renamed, and rejected failed or skipped rehearsal and cleanup on the true release-input route. The existing controls also retain the permitted false-route skip cases. These synthetic measurements validate arithmetic only and do not establish an actual runtime reduction.

| Command | Result |
| --- | --- |
| `cmake -DROOT=<scratch> -DBIN=<task-temp>/quality-final -P <scratch>/tests/cmake/quality_controls.cmake` | Exit 0; all existing quality and timing controls passed with the 24-job fixture. |
| `cmake -DROOT=<scratch> -DCASE=disc_registration -P <scratch>/tests/cmake/workflows.cmake` | Exit 0; exact selector/report/hash wiring passed. |
| Unchanged line-budget producer with the original globs and `-DLIMIT=4694` | Exit 0; N=4,690, leaving H=4. |
| One-off extracted merger/equality/checker probe | Exit 0; full report accepted, duplicate-host/missing-movie rejected, metadata corruption detected. |
| One-off 24-job timing and routing probe | Exit 0; all three max-shard paths, both true-route dominating branches, every shard identity failure, and true-route rehearsal/cleanup failure/skip cases behaved as required. |
| One-off workflow-binding mutations | Exit 0; existing control rejected wrong broad selector and wrong matrix report artifact. |
| `WT_ROOT=$(git rev-parse --show-toplevel) && cmake -DROOT="$WT_ROOT" -DBIN=/private/tmp/schwaystation-phase17-plan15-quality-integrated-20261129 -P tests/cmake/quality_controls.cmake` | Exit 0; exact copied patch passed full controls. |
| Integrated workflow controls, line budget, quality registry, `sh -n`, `git diff --check` and unchanged-file comparison | All exit 0; unchanged counted total remains 4,690. One earlier relative-root invocation of `quality_controls.cmake` exited 1; it was corrected by supplying the required absolute root and the rerun exited 0. |
| `gh pr view 50 --json number,isDraft,headRefName,headRefOid,baseRefName,baseRefOid,url` | Exit 0; sanitized routing fixture used draft PR 50 metadata only. |
| `act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase17-plan15-act-cache-20261129 --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan15-preflight-20261129-0320/pull_request.json --workflows .github/workflows/ci.yml --json pull_request` | Exit 0; pull-request workflow routing parsed using the repository's documented local runner mapping. |

Act dry-run does not run jobs or prove GitHub-hosted matrix execution, PowerPC GCC/QEMU, CTest behavior, artifact transport, GitHub permissions, release rehearsal/cleanup or hosted timings. Those gates remain required. The candidate is frozen for source review; no workflow dispatch, push, hosted run, quality-bound change, or speedup/billing claim occurred. The baseline's roughly 100 seconds of repeated per-job setup (about 200 additional runner-seconds for two added workspaces, before their build costs) remains the tradeoff to measure on a comparable hosted run. TUNE-10 and TODO-052 remain open.


## Plan 17-16: hosted measurement; D-03 still open

The exact release-input PR result is recorded in [17-MEASUREMENT.md](17-MEASUREMENT.md). The reviewed three-shard candidate passed all 24 required jobs on run 46349887193 attempt 1, including release rehearsal, cleanup and hash equality. It measured 2,921 seconds; the numeric comparator exited 0 inside the existing interval. The exact 692/1/1 report union passed the unchanged checker, and same-run OpenBIOS/media artifacts and the eight-file hash consumer passed.

The historical monolith used image release 20261116.202 and checked frame 60; the candidate used 20261122.9 and added frame 120. The observed 2,921-versus-4,185-second paths therefore do not prove a topology reduction. Raw runner occupancy was 10,781 versus 8,552 seconds, an unmatched runner-time observation, not billing or CPU use. The checker limitation for arbitrary unknown names remains; evidence relies on reviewed CTest registrations, selectors and artifact provenance.

quality.json remains unchanged and TODO-052 remains pending. The split has not met its keep criterion and must not ship on this evidence. Plan 17-17 must compare the monolithic and split routes on identical test/product source and hosted image, including setup, report/hash consumers, rehearsal and cleanup. If an identical image is no longer available, obtain a fresh split/control pair on one current image. No general speedup or matched-fingerprint trend claim is made.

## Plan 17-19 fresh monolithic control contract (2026-11-30)

Plan 17-19 completed the automatic full-route monolithic run after the deterministic XA padding/EDC fix. The exact source head is `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, the source base is `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, and the CI checkout merge ref is `35db0713604ea41e01d21a0618c796c4d82438b3`. The unchanged product/test/media producer remains reviewed at `c5f56e06aaaf00aed5bfd112f9958a446d062f03`. Run [46387041731 attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46387041731) succeeded on all 22 required names and labels, including the single monolithic BE32 job, all six build legs, `hash-equality`, RetroArch, rehearsal, cleanup and `CI required`.

The exact producer measured 4,170 seconds at fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`; the unchanged numeric comparator exited 1 above the 3,293-second ceiling. This is a complete eligible raw-input/source/image/tool control for the next controlled topology run, while remaining numerically outside the current interval. It is not evidence to widen bounds, refresh the stored fingerprint, close TODO-052, or claim a topology reduction. The older 4,170/2,921 comparison and the 17-17 4,170-second control remain unmatched and have distinct fingerprints.

The raw control contract is captured in [17-MEASUREMENT.md](17-MEASUREMENT.md), including the exact Actions API digests for media, OpenBIOS, monolithic JUnit and all eight platform/BE32 hash artifacts. The 694 JUnit testcase names match the sorted portable CTest inventory exactly, once each, with no failure, error or skipped case. The eight 124-row hash manifests are byte-identical within this run. Original media SHA-256 values are `cdda.wav=70c81bf7b244649c2102960faabf1ffe28c1068b8dadb42d9f5cec6ae93ebe24`, `movie.str=f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, and deterministic `xa.xa=760e14b268cb4aa38055d9f49d5486af8ab25f31b9d164d32ca8284e836a4e28`; both 512 KiB OpenBIOS outputs are also preserved with their exact digests.

The observed control tool identity is image `ubuntu-26.04` version `20261122.9.1` (release `ubuntu26/20261122.9`), GNU 15.2.0, PowerPC GCC 15.2.0-16ubuntu1cross1, qemu-user 1:10.2.1+ds-1ubuntu3.3, libav 7:8.0.1-3ubuntu2 with all five detected module versions, and pinned `psxavenc` `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. The shared original artifact/metadata handoff is `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731`; retain it through Plan 17-20. The next candidate must use identical original raw inputs and observed image/tool versions, preserve the full route, and compare complete DAG integers. The source review for Plan 17-19 is the already-clean independent review of unchanged source at `c5f56e06`; this control adds no new code-review claim.

## Plan 17-20 split candidate disposition (2026-11-30)

Independent focused review of the frozen four-file candidate was clean. Exact PR run [46406715785](https://github.com/szTheory/schwaystation/actions/runs/46406715785) passed all 24 required jobs. Its 694 JUnit cases, 692/1/1 ownership, media, both OpenBIOS files, eight 124-row hash artifacts, runner labels, image release, compilers, qemu-user, libav modules, pkg-config, and psxavenc commit all matched the fresh monolithic control; the full details and digests are in [17-MEASUREMENT.md](17-MEASUREMENT.md). No source-review or cross-run input discrepancy was found.

The exact critical-path producer measured 2,128 seconds, 2,042 seconds shorter than the control's 4,170-second complete DAG. The unchanged numeric comparator exited 1 because 2,128 is 121 seconds below its 2,249-second floor. The full route's raw runner occupancy was 9,752 seconds versus 10,045 on the control; the three shard jobs used 4,762 runner-seconds versus 4,124 for the monolith, including duplicated setup. These observations are not a cost or CPU claim.

The split therefore fails its required in-range producer criterion despite its shorter complete DAG. Task 3 restored the four topology files byte-for-byte to the reviewed monolithic control. TODO-052 remains pending, and the quality bounds and fingerprint are unchanged. No repeat candidate run is permitted by this plan.
