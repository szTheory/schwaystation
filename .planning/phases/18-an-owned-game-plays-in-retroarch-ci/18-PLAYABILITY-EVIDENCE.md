# Phase 18 playability evidence

## Current continuation checkpoint (2026-12-04)

Head `7c1b1f018697b572c8c15c88a9df894d8dc9c5fc` ran PR CI
[47313553113](https://github.com/szTheory/schwaystation/actions/runs/47313553113) and Nightly
[47313553364](https://github.com/szTheory/schwaystation/actions/runs/47313553364). The exact-head Mac ARM64 build,
756-test suite, packaging, and 8 release checks passed. The host run parsed the canonical 1,499-frame BSV at
runner offset 1, rejected the shifted schedule, matched replay-only frame 61, and produced a 1,500-frame video.
It then failed the exact selected-frame check at captured global frame 519 versus runner frame 519: first pixel
difference at `(269,140)`, expected `00FF00`, actual `000000`. The mismatch is next to the first Cross input at
frame 520; this observation alone does not establish a one-frame offset or identify whether the cause is replay
timing, capture indexing, or gameplay state. The prior immediate-fail path did not reach the PCM check.

The reviewed local follow-up in `tests/retroarch/run_retroarch.cmake` keeps exact selected-frame equality as a
gate. On mismatch it also compares the captured image to runner frames one before and after, continues through
both Cross-edge checks and the shifted-input control, then reports the exact PCM result in the same failure.
Adjacent intermediates are deleted after comparison. No alignment is accepted, no PCM is trimmed, and
`game-predicates.txt` is still written only when all predicates pass. Independent review found the diagnostic
and cleanup paths sound. `cmake -DPROJECT_ROOT=. -P tests/retroarch/config_controls.cmake` exited 0;
`ctest --test-dir build/ci --output-on-failure --no-tests=error -R '^fixtures[.]retroarch[.]capture_config$'`
exited 0 (1/1). Then `cmake --workflow --preset ci` exited 0: 756/756 tests in 76.52 seconds, all three
packages, and 8/8 release checks in 1.67 seconds. The repository budgets and exact 4,809-line budget passed.
`cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*'
-DLIMIT=4809 -P tests/cmake/line_budget.cmake`, `cmake -DROOT=. -P tests/cmake/budgets.cmake`, and
`git diff --check` each exited 0.

PR CI 47313553113 completed in 56m31s with a failed required aggregate. Mac ARM64 failed at frame 519, and
WASI failed during fixture-media setup: curl exited 28 after a 15.002-second connection timeout fetching
pinned FFmpeg 8.0.3. The same URL returned HTTP 200 locally in 0.58 seconds. No retry or timeout policy was
changed after this single transient. ASan passed in 23m08s. BE32 broad passed 705/705 tests in 50m48s; BE32
media passed 2/2 in 55m56s. Its `libretro.host` test took 1,735.72 seconds (28m56s), and
`libretro.input.movies` took 1,360.91 seconds (22m41s), for 3,096.84 seconds of serial CTest time. Broad CTest
real time was 2,855.82 seconds. The media lane was the run's critical path; `libretro.input.movies` is explicitly
`RUN_SERIAL` after prior timeout failures. It began CTest 4m16s after the BE32 jobs started. The broad shard
finished in 50m48s, only 5m08s before media. Running the two media tests concurrently in one runner risks
reintroducing their prior timeout failures. Splitting them across another BE32 runner would duplicate about
4m16s of toolchain, fixture and test setup to remove at most 5m08s from the run's critical path, before runner
queue or contention effects. That is not a worthwhile or proven cost improvement, so the two disjoint shards
and all their tests remain intact.

The other build lanes passed. Hash equality and release rehearsal were skipped because required matrix
prerequisites failed. Nightly 47313553364 passed vectors, all four benchmark lanes and fuzz in 15m46s; fuzz
took 15m37s. GitHub's timing endpoint reported zero billable milliseconds, which is not a dollar estimate. The
new neighbor/aggregate diagnostic needs an exact-head hosted Mac run before selecting a behavior fix.
PLAY-01/02 remain pending.

## Selected implementation

The reviewed libretro change at 766b2a58d32417a0403b446fe40ccecc99a6d8ab correctly refuses save states when a
disc probe cannot provide the serial required by the settled identity policy. The original playable fixture
used an ISO boot member named PLAY.EXE, so the probe returned no serial. Adding a synthetic serial to the
fixture was a safe identity-policy repair, but the following exact-head host run failed in the same way; it did
not establish that missing identity was the capture root cause.

The attempted generic serialless identity relaxation was rejected after review because its inputs could collide
across different discs. The selected repair leaves libretro identity code unchanged and names this first-party
homebrew boot member SWAY_000.01, a valid synthetic serial under the existing probe format. SYSTEM.CNF
points to that member, while its bytes still come from the unchanged PLAY.EXE source. The fixture manifest
digest is 01b700a5c98054b0749927c00385dea7a9e3060d3dcb3656cb7999abf778b9db.

Independent review of the three selected fixture files found no new findings. Its disposition is in
18-REVIEW-DISC-IDENTITY.md; the earlier identity findings apply only to the discarded source-code approach.

PR: [#52](https://github.com/szTheory/schwaystation/pull/52)

## Local verification

| Command | Result |
| --- | --- |
| shasum -a 256 tests/fixtures/playable.xml | Exit 0; matches the manifest digest above. |
| git diff --check | Exit 0. |
| cmake --build --preset ci --target schwaystation-playable-fixture schwaystation-test-libretro-host | Passed; regenerated the playable disc and rebuilt the state test. |
| ctest --test-dir build/ci -R '^(fixtures\.playable\.(cue_controls\|disc\|repeat\|output_controls\|input_mapping)\|libretro\.content\.boot)$' --output-on-failure | Exit 0; 8/8 including fixture dependencies. |
| cmake --workflow --preset ci | Exit 0; 755/755 tests, all three packages, and 8/8 release checks. CTest reported 82.19 seconds; release checks took 1.69 seconds. |
| cmake --workflow --preset ci (reviewed replay-preflight head) | Exit 0; 755/755 tests, all three packages, and 8/8 release checks. CTest reported 79.29 seconds; release checks took 1.47 seconds. |

The CI workflow and routing were unchanged from the previous Act dry-run. Act cannot execute the pinned
macOS RetroArch host integration; that required hosted gate remains in place. The local RetroArch app is not a
reliable substitute on this machine because its LaunchServices startup previously aborted before core startup.
Independent review approved the replay-only preflight and found one weak cleanup assertion in its static
control. That assertion was tightened, and the final full local workflow then passed on the reviewed files.
The 79.29-second CTest run is the latest result; it has no obvious duplicate work to remove while retaining all
required coverage. No task-owned process or Docker resource remains.

## Exact-head attempts and current diagnosis

PR #52 head 766b2a58d32417a0403b446fe40ccecc99a6d8ab failed in
[CI run 47254202328](https://github.com/szTheory/schwaystation/actions/runs/47254202328). The canonical schedule
was accepted with 1,499 replay frames, runner frame offset 1 and first Cross frame 520; the parser rejected its
one-frame-shifted negative control. FFprobe found only two FFV1/bgr0 video frames and two PCM packets. The
candidate's generated ISO still used PLAY.EXE, which had no recognized serial, but the run did not show whether
RetroArch started replay or restored the BSV checkpoint.

The fixture-only identity repair was reviewed and pushed at
9ef9625770fb03b40ab1b11ec43558639066eba0. It assigns the unchanged homebrew executable the synthetic ISO member
name SWAY_000.01 and updates the generated/checker SYSTEM.CNF path and fixture digest. Its exact-head run
[47260483359](https://github.com/szTheory/schwaystation/actions/runs/47260483359) failed at the same FFprobe
contract with two video frames and two audio packets; the screenshot was 259 bytes. This disproves the earlier
claim that the serial repair fixed the capture cause. The `RetroArch game ran 1500 frames` line in that run was
only a CMake echo of the requested frame limit after process exit and screenshot existence; it did not measure
frame-loop calls. The full RetroArch log remained in the runner directory and was not included in the failure.
No current evidence identifies whether replay startup/checkpoint restore or the replay-plus-recorder path
suppressed output. The current candidate adds a 60-frame replay-only screenshot comparison before FFmpeg
capture and emits filtered replay/state diagnostics if the packet contract fails.

Linux x64 and Linux ARM64 completed successfully. macOS ARM64 failed after 9m47s; the remaining native,
Windows, WASM, ASan and BE32 jobs were canceled after about 11m30s. The required aggregator failed and the run
ended after 12m39s. GitHub's timing endpoint returned zero billable milliseconds for every job, which is not a
dollar estimate. The concurrently triggered
[Nightly run 47254202272](https://github.com/szTheory/schwaystation/actions/runs/47254202272) completed in
16m33s; its fuzz job took 16m22s, and its vector and benchmark jobs passed. This PR head also changed libretro
implementation and test code, so the full Nightly route was reasonable. No recurring CI bottleneck is
established by this failure; inspect the new run before changing workflow behavior.

The failed host runs uploaded ordinary build archives and hash records only; they did not upload the generated
game capture, replay, PCM, screenshot, BIOS or disc. Their runners were cleaned up by the hosted job. The second
CI run ended after 12m18s when the remaining matrix tail was canceled after the macOS capture failure. Its
Nightly run [47260483228](https://github.com/szTheory/schwaystation/actions/runs/47260483228) passed in 16m17s;
the fuzz job took 16m06s and the vector and benchmark jobs passed. The full Nightly route remains justified for
the cumulative libretro source/test changes. GitHub reported 0 billable milliseconds, which is not a cost
estimate. No safe required-coverage reduction or duplicate job was identified.

## Replay-only preflight failure and diagnostic correction

PR #52 head `6d7849ce8136751195563349475df1e81675f052` failed exact-head CI
[47265602824](https://github.com/szTheory/schwaystation/actions/runs/47265602824). The canonical schedule normalized
to 1,499 frames at runner offset 1 with first Cross at movie frame 520; the one-frame-shifted control was rejected.
Before FFmpeg capture began, the 60-frame replay-only screenshot was black at the first compared pixel (`000000`)
while runner frame 61 was `00425A`. This isolates the observed output failure to replay/checkpoint playback before
recorder startup. It does not establish whether RetroArch rejected the BSV checkpoint, replay failed to start, or
the core emitted black after restore: the CMake mismatch path omitted its captured RetroArch log and retained only
the first 8 KiB, which could exclude later state diagnostics.

The selected diagnostic repair retains the bounded 8 KiB log tail, filters replay and state warnings into the
preflight mismatch, and extends `config_controls.cmake` to require the tail slice, filter, summary conversion and
failure interpolation. Independent review found no remaining findings. The focused command
`cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake` exited 0. The final reviewed local command
`cmake --workflow --preset ci` exited 0: 755/755 CTest checks passed in 97.93 seconds, all three packages were
created, and release checks passed 8/8 in 2.36 seconds. The longest observed checks were `policy.quality_metrics`
(58.23s), `libretro.host` (40.24s), and `libretro.input.movies` (29.84s); they cover separate behavior and no
duplicate work or safe coverage-preserving reduction was identified. Workflow routing did not change, so the prior
Act dry-run remains applicable; Act cannot execute the pinned macOS integration.

CI run 47265602824 lasted 715,000 ms (11m55s) and was canceled after the host gate failed; the remaining matrix and
aggregator produced no critical-path measurement. Nightly
[47265602855](https://github.com/szTheory/schwaystation/actions/runs/47265602855) passed in 983,000 ms (16m23s),
including vectors, four benchmark lanes and fuzz (973s). Its full route remains appropriate for the cumulative
libretro implementation and fixture changes. GitHub returned zero billable milliseconds for both runs, which is
not a dollar estimate. No redundant work or quality-preserving cancellation was identified before the outcomes.
No Docker resource or task-owned local process remains. The diagnostic candidate still needs a new exact-head hosted
host probe; all required playability predicates remain pending.

## Required hosted predicates

The next exact-head CI run must pass and its actual RetroArch summaries must be inspected. A green aggregator
alone is insufficient.

| Predicate group | Required evidence | Status |
| --- | --- | --- |
| Existing host contract | No-content pixel equality and pixel/dimension negative controls | pending |
| Existing host contract | Both memory-card runs, sizes and advancing counters | pending |
| Existing host contract | Pad record/replay at frames 59/60, exact runner matches and distinct frames | pending |
| Existing host contract | Tone frames 59/60 and fast-disc frame 900 match the runner | pending |
| Game A and B | Full OpenBIOS disc boot, normalized canonical input, first-Cross edge alignment and shifted-control rejection | pending |
| Game A and B | 1,500-frame FFV1/bgr0 video, native signed-16 stereo PCM, expected counts and nonzero samples | pending |
| Repetition and parity | Same named input/RGB/PCM results for A, B and runner, plus distinct gameplay frames | pending |
| Packaging | No generated capture, PCM, screenshot, replay or BIOS bytes uploaded or committed | pending |

When the repaired exact-head run completes, record its URL, actual predicates, duration, slowest jobs, repeated
work and billing-data availability here. Preserve every required job, platform, case, assertion and quality
bound. Do not retain raw logs or media bytes.

## Checkpoint rejection and diagnostic candidate (2026-12-04)

PR #52 head `cd74006210c9b637ab6810318a7264cac8f8f7cf` reached the new replay-only comparison in
[CI run 47268736920](https://github.com/szTheory/schwaystation/actions/runs/47268736920). The canonical schedule
still normalized to 1,499 frames at runner offset 1, the first Cross edge remained at movie frame 520, and the
one-frame-shifted control was rejected. The replay screenshot remained black. The now-visible RetroArch message
was `[Replay] Failed to deserialize checkpoint`, followed by a core-state load failure. This localizes the
failure to the initial BSV checkpoint restore; capture ordering and the edited joypad schedule are not the cause.
The core log still collapsed all libretro rejection branches to `false`, so it did not identify whether the
host envelope, canonical cheat table, or library state was rejected.

The macOS ARM64 host job failed after 10m05s. The run ended as cancelled after 717 seconds (11m57s) when the
remaining matrix was stopped; `CI required` failed, so there was no valid critical-path result. The timing API
reported zero billable milliseconds for Ubuntu, macOS and Windows, which is not a cost estimate. The failing run
did not upload replay, screenshot, PCM, BIOS or disc bytes.

Nightly [run 47268736997](https://github.com/szTheory/schwaystation/actions/runs/47268736997) was stopped after
144 seconds (2m24s). Its vector and four benchmark jobs had completed; fuzz had run for 132 seconds. A changed-file
check showed this head changed the RetroArch harness and planning evidence but not emulator source, fixtures,
vectors or fuzz inputs, and the unchanged emulator inputs had passed the previous Nightly
[run 47265602855](https://github.com/szTheory/schwaystation/actions/runs/47265602855). Stopping the duplicate
fuzz work preserved the required pull-request host gate. The timing API again reported zero billable milliseconds,
not a cost estimate.

The diagnostic candidate now logs save-state failures with the library's status text, identifies each rejected
host-state envelope condition, and separately reports invalid cheat state or core-state status. The RetroArch
failure includes filtered state/serialization lines from both the seed and replay logs; both logs retain their
last 8 KiB so startup output cannot clip the relevant failure. The host integration now requires a nonempty
rejection reason. This is diagnostic only: disc identity and serialized data validation remain unchanged.

Independent review found and resolved two gaps: seed output originally retained its first 8 KiB, and the host
assertion initially checked only the diagnostic prefix. The final reviewed delta had no findings. Local checks:

| Command | Result |
| --- | --- |
| `cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake` | Exit 0; seed and replay tail retention, filtering and failure ordering checked. |
| `cmake --build --preset ci --target schwaystation-test-libretro-host` | Exit 0; libretro core and rejection test rebuilt. |
| `build/ci/tests/schwaystation-test-libretro-host build/ci/libschwaystation-libretro-card-test.so cheats-state` | Exit 0; state rejection diagnostics and state preservation passed. |
| `cmake --workflow --preset ci` | Exit 0; 755/755 tests in 86.48 seconds, all three packages, and 8/8 release checks in 1.69 seconds. |
| `cmake --workflow --preset hygiene` | Exit 0; 22/22 checks in 56.84 seconds. |

The workflow routing did not change, and the prior Act dry-run still covers it. Act cannot run the pinned macOS
RetroArch host integration; the required hosted check remains. The longest local checks were the quality metric
(50.56s), `libretro.host` (38.82s) and `libretro.input.movies` (26.38s); they cover different behavior, so no
safe duplicate-work removal was found. No task-owned process or Docker resource remains. The next exact-head CI
run must report the specific checkpoint rejection reason before any identity or state-validation change is
considered; the required playability predicates above remain pending.

## Core state field rejection (2026-12-04)

PR #52 head `46ec908cbe16ee1a1d4d0e4a9ec4b432362bc27d` failed in
[CI run 47272610695](https://github.com/szTheory/schwaystation/actions/runs/47272610695). The replay schedule and
negative shifted-input control passed again. Replay-only frame 61 remained black (`000000`, expected `00425A`),
and RetroArch reported `schwaystation: load state rejected: state field out of range` before its checkpoint-load
failure. No seed serialization rejection appeared, and the outer host envelope and checksum checks had passed.
This rules out the prior disc-identity hypothesis but does not name the specific core field or cross-field rule.
Audio initialization errors were independent; RetroArch continued without audio.

The macOS ARM64 host integration failed 62 seconds after starting. The full run ended cancelled after 563 seconds
(9m23s); `CI required` failed and the timing job did not produce a critical-path measurement. The performance gate
passed in 131 seconds and Linux ARM64 passed in 422 seconds; the remaining active matrix jobs were canceled after
the host failure. GitHub reported zero billable milliseconds for every runner class, which is not a cost estimate.
No generated BSV, game image, screenshot, PCM or BIOS was uploaded. The concurrently triggered Nightly
[run 47272610677](https://github.com/szTheory/schwaystation/actions/runs/47272610677) was canceled after 538 seconds
(8m58s): vectors and all four benchmark jobs passed, while fuzz had run for 528 seconds. GitHub again reported
zero billable milliseconds. Cancellation avoided finishing fuzz on a head whose required host check had failed;
the final changed head still requires its complete classified route.

The reviewed follow-up adds per-call state-validation detail without changing accepted fields or serialized bytes.
The validator records the first rejected field name or cross-field expression in its stack-local walk, and
libretro includes that detail in the warning. The state record sweep checks field attribution. Independent review
found no remaining findings. Local evidence:

| Command | Result |
| --- | --- |
| `cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake` | Exit 0; bounded seed/replay log tails and failure diagnostics are wired. |
| `cmake --build --preset ci --target schwaystation-test-state schwaystation-test-libretro-host` | Exit 0; affected core and libretro targets rebuilt. |
| `ctest --test-dir build/ci -R '^(core\.state\.record_sweep|libretro\.cheats\.state)$' --output-on-failure` | Exit 0; 2/2, including the first-failing-field assertion. |
| `cmake --workflow --preset ci` | Exit 0; 755/755 tests in 83.26 seconds, all three packages, and 8/8 release checks in 1.68 seconds. |
| `cmake --workflow --preset hygiene` | Exit 0; 22/22 checks in 53.40 seconds. |

The workflow graph is unchanged, so the earlier Act dry-run still applies; Act cannot run the pinned macOS host
integration. Longest local checks were `policy.quality_metrics` (47.91s), `libretro.host` (37.64s), and
`libretro.input.movies` (26.34s); these cover separate behavior, with no safe duplicate work identified. No
task-owned process or Docker resource remains. The next exact-head hosted probe must print the specific rejected
state field or validation expression; do not relax validation based on the generic status alone.

## Frame-bound diagnosis and WASI metric (2026-12-04)

PR #52 head `02c148d0159fb725e6133c26ff1f73e66be0fe4d` failed exact-head CI
[run 47276233506](https://github.com/szTheory/schwaystation/actions/runs/47276233506). The replay schedule and
shifted-input rejection passed, but replay-only frame 61 stayed black (`000000`, expected runner pixel `00425A`).
The core log named `instance.frame_bounds`; the log did not expose its compared values, so the state inconsistency
is not yet explained. The next diagnostic candidate preserves validation and adds `ticks`, `frame_end`, and
`frame_max` to the libretro warning. Core-state and libretro-host tests assert those values and the final warning
format.

The same run's WASI producer measured 1,001,040 bytes below the existing exact 1,014,665 bound. The macOS ARM64
host job failed after about nine minutes; the run ended cancelled after 667 seconds with the required aggregate
failed and no critical-path measurement. Nightly [run 47276233530](https://github.com/szTheory/schwaystation/actions/runs/47276233530)
was canceled after 649 seconds after vectors and four benchmark lanes passed; fuzz had run about 7m36s. The timing
API reported zero billable milliseconds, not a cost estimate. The run's results did not identify a safe way to
remove required work or reduce coverage.

The changed candidate's focused build and `core.state.record_sweep` plus `libretro.cheats.state` tests passed 2/2.
`git diff --check`, the repository budget check and RetroArch configuration controls passed. The tests-enabled,
CHD-on Release `wasm32-chd` runner was locally rebuilt in a task-named x86_64 Ubuntu 26.04 container using Clang/
LLD 21.1.8, wasi-libc `0.0~git20250726.3f7eb4c-4`, compiler-rt `1:21.1.8-6ubuntu1`, CMake 4.4.3 and pinned
Wasmtime 48.0.7. `cmake -DQUALITY=quality.json -DMETRIC=size.wasm -DARTIFACT=build/wasm32/schwaystation-run
-P tests/cmake/quality.cmake` exited 0 and measured 1,000,998 bytes. `quality.json` now sets its floor and ceiling
to this exact local measurement; the exact-head hosted producer must confirm it. Only the runner target was built
for this preflight; the WASI portable tests remain part of hosted CI. The task container and its temporary output
directory were removed and verified absent.

After review, cheap preflights passed for workflow pins and timeouts, sorted inventories, the repository-check
budget, disc-registration routing, repository budgets and RetroArch config controls. `cmake --workflow --preset
ci` exited 0: 755/755 tests in 81.11 seconds, all three packages, and release checks 8/8 in 1.69 seconds.
`cmake --workflow --preset hygiene` exited 0: 22/22 checks in 56.18 seconds. The longest CI tests were
`policy.quality_metrics` (46.28s), `libretro.host` (36.31s) and `libretro.input.movies` (25.86s); each covers
separate behavior. No broad suite needs repeating for bookkeeping. Workflow files are unchanged, so the existing
Act dry-run still applies; it cannot establish the pinned macOS host behavior. All task-owned processes and the
named Docker container exited or were removed, and the temporary build/archive directory is absent. The
diagnostic source, tests and evidence are ready for commit. Next actor: the Phase 18 executor commits only
task-owned files, pushes once to PR #52 and inspects the exact-head host and WASI results. PLAY-01/02 and all
hosted playability predicates remain pending.

## Loaded-frame overrun correction and local verification (2026-12-04)

PR #52 head `f9e490e0c0659236a19c750fa2c49f21701804f7` failed in
[CI run 47283452004](https://github.com/szTheory/schwaystation/actions/runs/47283452004). The replay-only
preflight still found black frame 61 (`000000`, expected runner pixel `00425A`). The core diagnostic named
`instance.frame_bounds` and measured `ticks=566222`, `frame_end=566203`, `frame_max=566204`: ticks were 19
cycles beyond the nominal frame deadline after loaded guest execution stopped at an instruction boundary.
The loaded-state validator now accepts only that normal bounded overrun, up to
`SCHWAY__INSN_CYCLES_MAX`; the no-content path remains strict because it uses the deadline as its stop point.
The serialized field order is unchanged. `core.state.loaded_frame_overshoot` exercises the observed overrun,
rejects a larger one, and preserves the no-content rejection.

The same exact-head run's WASI producer measured `1,001,030` linked bytes, 32 bytes above the local `1,000,998`
measurement from the previous diagnostic head. `quality.json` now records the exact hosted value and links the
producer run. The Mac does not have the pinned `clang-21` compiler, so no current-head WASI artifact was produced
locally. A task-named Ubuntu probe confirmed that the available package CMake 4.2.3 cannot read this repository's
CMake preset schema version 11; a checksum-verified CMake 4.4.3 archive could not be extracted by the container
filesystem before configure. Both containers were auto-removed and their temporary outputs deleted. The exact
changed-head hosted WASI producer remains the authority for this revision.

That run took 688 seconds before cancellation. Its WASI lane spent about 75 seconds building x86 fixture media,
34 seconds configuring and generating the CHD fixture, then built and measured the runner; the size failure came
after those unrelated inputs. The workflow now measures the runner immediately after the required WASI runtime
and CHD-tool setup, before media and CHD-fixture generation. Based on those measured steps, a size failure should
arrive earlier. The checked step-order assertion and a successful `act` dry-run cover the new order and PR job
routing. No jobs, platforms, fixtures, tests, or assertions were removed. The timing API again reported zero
billable milliseconds, not a cost estimate.

Local evidence for the reviewed candidate:

| Command | Result |
| --- | --- |
| `cmake --build build/ci --target schwaystation-test-state -j2` | Exit 0; state library and test executable rebuilt. |
| `ctest --test-dir build/ci --output-on-failure -R '^(core\.state\.loaded_frame_overshoot|core\.state\.record_sweep|ci\.classify_policy)$'` | Exit 0; 3/3 in 10.35 seconds. |
| `act pull_request --dryrun --pull=false --container-architecture linux/amd64 --action-cache-path /private/tmp/schwaystation-phase18-act-dryrun-47283452004/actions -W .github/workflows/ci.yml -P ubuntu-26.04=catthehacker/ubuntu:act-latest -P ubuntu-26.04-arm=catthehacker/ubuntu:act-latest -P macos-15=catthehacker/ubuntu:act-latest -P macos-15-intel=catthehacker/ubuntu:act-latest -P windows-2025=catthehacker/ubuntu:act-latest -P windows-11-arm=catthehacker/ubuntu:act-latest` | Exit 0; PR workflow jobs and routing validated without creating containers. |
| `cmake --workflow --preset ci` | Exit 0; 756/756 tests in 77.62 seconds, all three packages, and 8/8 release checks in 1.69 seconds. |
| `cmake --workflow --preset hygiene` | Exit 0; 22/22 checks in 58.97 seconds from a temporary clean checkout. |
| `cmake -DROOT=. -P tests/cmake/budgets.cmake` and `git diff --check origin/main` | Exit 0; document budgets and diff whitespace are clean. |

The longest local CI checks were `policy.quality_metrics` (43.35 seconds), `libretro.host` (33.81 seconds),
and `libretro.input.movies` (25.68 seconds). They cover different behavior and no safe duplication was found.
The hygiene full-tree scan took 58.96 seconds; the other hygiene checks took about 10 seconds combined and
protect separate faults. No check was removed. The task-named temporary hygiene checkout, failed local WASI
probe, prior diagnostic logs, frame probe, and `act` action cache have been removed. No task-owned process,
container, or volume remains. Next: commit the reviewed candidate and push it to PR #52 for exact-head RetroArch
and WASI verification. PLAY-01/02 and the hosted game-playability predicates remain pending.

## Early WASI metric on the reviewed candidate (2026-12-04)

PR #52 head `fe3e3fc669a6e25c743a19dd83dc0fad6b6ee42a` started
[CI run 47292362417](https://github.com/szTheory/schwaystation/actions/runs/47292362417). Its WASI job
144903775479 ran the new `Configure, build and measure WASI runner before fixtures` step and measured
`1,001,090` bytes; the producer exited 1 because the prior ceiling was `1,001,030`. This is an exact-head
measurement using the hosted Clang/LLD 21.1.8, wasi-libc `0.0~git20250726.3f7eb4c-4` and compiler-rt
`1:21.1.8-6ubuntu1`. `quality.json` now sets the floor and ceiling to `1,001,090`.

The measured workflow change reduced the failing WASI job from 152 seconds on run 47283452004 to 63 seconds on
run 47292362417, an 89-second improvement. The new run reached the size assertion before fixture-media and
CHD-fixture generation; all later WASI test steps were skipped after the bound mismatch. Three native Nightly
benchmarks passed while its WASM benchmark, vectors and fuzz remained active. The Mac ARM64 build and host
integration had not yet completed at this checkpoint, so exact-head playability remains pending. The required
workflow must run again after the measured-bound update, including the complete WASI suite and all host predicates.

## Replay capture PCM mismatch and diagnostic follow-up

PR #52 exact-head CI [run 47292362417](https://github.com/szTheory/schwaystation/actions/runs/47292362417)
tested `fe3e3fc669a6e25c743a19dd83dc0fad6b6ee42a`. The Mac ARM64 game A replay-only preflight matched runner
frame 61 exactly at 320x240. FFprobe then validated the integrated capture as 1,500 FFV1/bgr0 video frames and
native `pcm_s16le`, 44,100 Hz, stereo, 16-bit audio. Exact PCM validation failed because the extracted audio
was 4,421,388 bytes while the runner reference was 4,418,436 bytes: 738 extra stereo sample frames, one native
NTSC audio batch. Game B and result comparison did not run. The raw capture was not uploaded or retained.

Run 47292362417 reported only the byte-count mismatch, so the content cause and extra batch position were not
then established. The follow-up run below compares capture edges and identifies why the PCM content diverges;
the extra batch position remains unresolved. The PCM contract remains exact: no trimming or expanded allowance
has been introduced.

The reviewed local diagnostic in `tests/retroarch/verify.py` now reports whether a reference-sized window occurs
at the beginning or end of an oversized capture. When neither matches, it reports only bounded difference
counts and first/last differing frame indexes. It checks the existing capture byte bound first and still rejects
every overlong capture. `python3 -I tests/retroarch/verify.py self-test` exited 0, covering exact, one-sample-edge,
two-sample-edge and nonmatching overlong controls. Independent review in `18-REVIEW.md` found no issue.

The same CI run's WASI producer measured 1,001,090 linked bytes but failed against the old 1,001,030 ceiling;
the exact value is now in `quality.json`. Linux x64/ARM64 and Windows x64/ARM64 passed. The Mac ARM64 job failed
at the PCM size check. The two BE32 shards, ASan, macOS x64, hash equality and release rehearsal were canceled
after the run was known to fail, at 23m41s elapsed. The timing endpoint reported zero billable milliseconds,
not a dollar estimate; this canceled run has no completed critical-path measurement. The corrected head still
requires the full CI matrix and complete WASI suite.

Nightly [run 47292362616](https://github.com/szTheory/schwaystation/actions/runs/47292362616) passed in 16m24s:
vectors, all four benchmark lanes and fuzz. Fuzz took 16m10s and exercised state-loading harnesses relevant to
the frame-bound change.

## Input-aware PCM reference and Nightly routing correction (2026-12-04)

PR #52 head `fb7fe528928004b4a50eef6a36c0af37ae9e3f7e` failed required CI in
[run 47296296854](https://github.com/szTheory/schwaystation/actions/runs/47296296854). Mac ARM64 replay-only video
matched runner frame 61 and canonical BSV scheduling passed. The exact PCM diagnostic reported 4,421,388 capture
bytes versus 4,418,436 reference bytes, an excess of 738 stereo sample pairs. Capture-start comparison matched
through sample frame 382,837 and first diverged at frame 382,838; that is the first scheduled Cross press at game
frame 520. The runner reference producer in `tests/retroarch/action.yml` had omitted `--inputs
tests/fixtures/playable.inputs`, so it produced neutral audio while the captured game changed voice pitch on Cross.
This explains the PCM content mismatch. Whether the extra 738-pair batch is leading, trailing or inserted remains
unproven; exact byte equality remains required.

The fix passes the same canonical input schedule to the runner reference command. Its static check is scoped to
the command producing `game-reference.pcm`. The local test runner and the exact packaged macOS ARM64 runner both
produced audio hash `fec27be9c36d8461c204b19f08ae3ada5760941a43bd551faa231d4ba4cf574a` with that schedule. Without
inputs, the runner produced `080d87f30e74d34ca3374fa193a22e5bb553dbed83d509ad871c86b8c423eb72`, matching the hosted
reference hash. Independent review approved the fix and its scoped control.

Run 47296296854's WASI lane passed its full tests in 6m27s; hygiene, perf, GPU reference, OpenBIOS, no-FP lanes
and Linux ARM64 passed. Mac ARM64 failed at the game A PCM check, so the required aggregate failed and the
remaining matrix was canceled. The run ended 12m34s after start; GitHub's timing API again reported zero billable
milliseconds, not a dollar estimate. Nightly run
[47296296858](https://github.com/szTheory/schwaystation/actions/runs/47296296858) was canceled after 1m57s during
failure triage. The PR-wide route included Nightly-consumed source paths, so that cancellation did not establish
whether an isolated harness-only change could skip the Nightly workloads.

A local probe of only the RetroArch host-test paths showed they were routed to Nightly vectors, benchmarks and
fuzz despite those jobs not consuming the harness. `scripts/classify-changes.sh` now keeps isolated
`tests/retroarch/**` and route-control changes on heavy PR CI while skipping those unrelated Nightly jobs. Its
route regression verifies the isolated harness paths, a source-plus-harness path, and classifier edits; source or
classifier changes keep Nightly full. The Phase 18 PR still selects full Nightly because it contains
Nightly-consumed core and game paths. The measured successful Nightly run 47292362616 took 16m24s; no required PR
coverage is removed. Focused route and shell checks passed.

The host integration could not be reproduced locally: this machine has the pinned RetroArch 1.22.2 bundle, but
LaunchServices rejected it with `kLSNoExecutableErr` before the app/core started. The failed local launch exited
immediately, no app window or child remained, and no capture was produced. The hosted Mac job remains the
authority for this test.

The corrected candidate passed the focused RetroArch static contract, parser/PCM self-tests, route controls,
repository budgets, shell syntax, fixture inventory ordering and `git diff --check`. The first recovered
`cmake --workflow --preset ci` exited 0: 756 tests passed in 113.75 seconds, all three packages were produced,
and all 8 release checks passed in 1.82 seconds. That workflow had reached passing reports before a computer
restart obscured its shell status; it was rerun once to recover the exact exit status. After final route-boundary
review, the selected tree passed the workflow again: 756/756 in 77.76 seconds, all three packages, and 8/8
release checks in 1.67 seconds. An isolated set of the RetroArch harness and its route-control test classifies as
`heavy=true`, `release_inputs=false`, `nightly_full=false`, `pbp_only=false`; the full Phase 18 PR also changes
Nightly-consumed core and game paths, so its PR-wide route remains `nightly_full=true`.
The corrected candidate still needs an exact-head hosted run: in particular, Mac ARM64 must prove the scheduled
runner PCM matches the real RetroArch capture, and the preserved extra-batch question remains open until that
capture succeeds.

## First exact-head run and preflight correction (2026-12-04)

The first push of this correction, head `ad8353d842e67f7311df74d96d95405acb48a71f`, failed PR CI
[run 47304059999](https://github.com/szTheory/schwaystation/actions/runs/47304059999) after 102 seconds. Its cheap
preflight and hygiene gate found 4,814 lines against the existing 4,809-line repository-check budget; the
platform matrix did not start. Nightly [run 47304059531](https://github.com/szTheory/schwaystation/actions/runs/47304059531)
ran for 131 seconds and failed the same line-budget preflight in its fuzz job. Its PR-wide classifier selected
full Nightly because this Phase 18 PR contains core and game changes; its four benchmark jobs and vector suite
passed. GitHub's timing endpoint reported zero billable milliseconds for both runs, not a dollar estimate.

The correction keeps the existing 4,809-line budget and all predicates. It removes incidental helper-line growth,
keeps edits to the classifier itself on the full Nightly route, and narrows the Nightly skip to isolated
RetroArch harness/control paths. Regression cases now cover the isolated harness paths and a mixed source+harness
path. The exact CI preflight exited 0 locally, including the 4,809-line count, workflow pins/timeouts, sorted
inventories, disc-registration route and document budgets. Focused classifier, RetroArch contract and shell
syntax checks also passed. The next exact-head run is required to validate the corrected budget and then run the
full hosted matrix and the real Mac capture.

## Exact-head PCM follow-up and diagnostic (2026-12-04)

PR #52 head `47f90d4de77f8953eab9000f23684c0e3baa485f` ran in PR CI
[47308163431](https://github.com/szTheory/schwaystation/actions/runs/47308163431) and Nightly
[47308163430](https://github.com/szTheory/schwaystation/actions/runs/47308163430). Both were canceled after the
Mac host failure was known. The PR run lasted 14m32s; the Mac build/test/package stage passed 756/756 tests and
8/8 release tests, then its RetroArch host integration failed during game A. Nightly vectors and all four
benchmark jobs passed; fuzz was canceled during its bounded campaign after 13m56s. The timing endpoint reported
zero billable milliseconds for both runs, which is not a dollar estimate. Exact run results:

- `cmake --workflow --preset ci` on the preceding head: exit 0; 756/756 tests, three packages, 8/8 release checks.
- `python3 -I tests/retroarch/verify.py self-test`: exit 0; parser and PCM controls.
- `ctest --test-dir build/ci --output-on-failure --no-tests=error -R '^fixtures[.]retroarch[.](parsers|capture_config)$'`: exit 0; 2/2.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake`: exit 0.
- `git diff --check -- tests/retroarch/verify.py tests/retroarch/run_retroarch.cmake`: exit 0.

On the hosted Mac, the scheduled runner reference hash was `fec27be9c36d8461c204b19f08ae3ada5760941a43bd551faa231d4ba4cf574a`. The generated BSV normalized to 1,499 frames at runner offset 1 with its first scheduled Cross at frame 520, and the replay-only screenshot matched runner frame 61. The 1,500-frame Matroska video and PCM stream metadata checks passed. Extracted PCM was 4,421,388 bytes (1,105,347 stereo pairs) versus the 4,418,436-byte runner reference (1,104,609 pairs), an excess of 738 pairs. Neither the capture-start nor capture-end window matched the reference; the capture-start comparison first differed at sample-pair index 382,101. This is the same index where local no-input and scheduled-input runner PCM first diverge, tying the transition to the guest's first Cross-driven pitch change. The capture bytes were not uploaded, so this does not prove whether the excess forms one inserted batch or establish whether RetroArch actually applied that edge at the expected frame.

The reviewed follow-up adds a failure-only prefix/suffix check that can report whether deleting the excess at a contiguous position reproduces the reference. It never trims or accepts the capture; exact PCM equality remains required. Synthetic positive and negative insertion controls passed locally. The existing selected-frame, Cross-edge and shifted-control image checks now run before PCM validation so the PCM failure cannot hide their results. After the independent review, `cmake --workflow --preset ci` exited 0 on the diagnostic change: 756/756 tests passed in 77.01 seconds, all three packages were produced, and 8/8 release checks passed in 1.47 seconds. The workflow pins/timeouts, exact 4,809-line repository-check budget, sorted inventories, disc-registration route and repository budgets also passed. A new exact-head hosted run remains pending; no phase or playability requirement is complete yet.

## Clock-aligned input/video candidate (2026-12-04)

PR #52 diagnostic head `79a11eacac567347e0e03f05b4f5d0fd7482b6ee` ran in PR CI
[47346677020](https://github.com/szTheory/schwaystation/actions/runs/47346677020); the run and its redundant Nightly
[47346677408](https://github.com/szTheory/schwaystation/actions/runs/47346677408) are both cancelled. The Mac ARM64
job reached the callback trace and reproduced the frame/audio mismatch. Its CI run started the Mac job 31 seconds
after workflow start; the pinned media tool build took 55 seconds, legacy fixture generation 23 seconds, and
Mac build/test/package 4m34s before the host predicate. The host mismatch ended that run before a complete
critical-path measurement. The timing API returned zero billable milliseconds, not a cost estimate.

The trace makes the two offsets distinct. Runner call 520 and RetroArch call 519 ended at the same emulated tick
(`293460745`); runner input already had Cross, while RetroArch had not applied it until call 520. RetroArch call
520 then matched runner call 521's tick within one cycle (`294026949` versus `294026950`), and its captured video
frame 520 exactly matched runner frame 521. The candidate therefore schedules BSV input at input offset 2 and
maps captured video with offset 1. With the fixture's first Cross at runner frame 520, movie frame 518 is applied
on RetroArch callback 519. The exact edge pair is capture frame 518 (neutral) → runner frame 519, followed by
capture frame 519 (Cross) → runner frame 520. The shifted-input control ends at capture frame 518 and compares
against runner frame 519 at the same tick. The selected zero-based Matroska indices 600 and 1,200 continue to
use runner frames 601 and 1,201.

At 1,500 RetroArch callbacks, the final tick was `848906649`; runner frame 1,501 ends at that same tick. The
hosted capture contained 1,105,347 stereo sample pairs (4,421,388 bytes), while the earlier 1,500-frame runner
reference contained 1,104,609 pairs. The candidate now generates the runner reference for 1,501 frames. The
captured PCM bytes were not uploaded, so exact PCM equality remains unproven and is still required on the next
host run. No PCM trimming, prefix allowance, tolerance, or quality-bound increase is introduced.

The prior diagnostic instrumentation also caused unrelated CI failures: Cachegrind exceeded its per-frame
ceilings by 101 cycles, the WASM runner was 4,485 bytes above its size ceiling, and MSVC rejected `getenv` under
its deprecation warning policy. Those diagnostic hooks and the extra callback-core build are removed from the
candidate; no perf or WASM bound was widened. The canceled run did not establish the complete CI critical path.

Independent review initially found that the offset change left the Cross checks one frame late and that the
summary labels described input frames as output frames. Both findings are resolved in `18-REVIEW.md`. The
candidate now derives the capture edge from the input offset, checks both neutral and Cross output against
runner frames 519/520, reports separate capture and runner frame pairs, and preserves exact image/PCM equality.

Local evidence on the reviewed candidate:

- `python3 -I tests/retroarch/verify.py game-results-self-test tests/fixtures/playable.inputs` and
  `python3 -I tests/retroarch/verify.py self-test`: exit 0; offset, result, parser and PCM negative controls passed.
- `cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake`: exit 0; the two offset domains,
  neutral/Cross frame pair, same-tick shifted control, and strict PCM checks are connected.
- `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake`: exit 0; host action and workflow
  registration are connected.
- `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 2 -R '^(fixtures[.]retroarch[.](capture_config|parsers)|fixtures[.]playable[.](input_mapping|output_controls))$'`:
  exit 0; 4/4 passed in 1.13 seconds.
- `cmake --workflow --preset ci`: exit 0; 756/756 tests passed in 83.69 seconds, all three packages were
  produced, and 8/8 release checks passed in 1.67 seconds. `policy.quality_metrics` passed in 48.98 seconds.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake` and `git diff --check origin/main`: exit 0.

The pinned RetroArch host remains unavailable locally, and the latest usable host capture did not retain PCM
bytes. The next exact-head hosted run must pass both game sessions, both edge images, exact full-stream PCM,
repeated A/V equality, all prior RetroArch predicates, every required CI platform/job, and the eight-file hash
comparison before PLAY-01 or PLAY-02 can be completed. No generated capture bytes are committed.

## Selected video-index correction (2026-12-04)

PR #52 head `eaf491ed0c4325e0d733b7eccc4de3e5d9aad5a3` ran in PR CI
[47356343587](https://github.com/szTheory/schwaystation/actions/runs/47356343587). The Mac ARM64
build/test/package and release checks passed (756/756 tests and 8/8 release checks). The RetroArch run passed
the BSV schedule and normalization, replay-only frame 61, shifted-input rejection, edge images for capture
labels 518/519 against runner frames 519/520, repeated inputs/video/audio, exact-count nonzero PCM, and full
PCM equality with the 1,501-frame runner reference. `game-results` then failed the selected frame comparison:
`game video differs from the runner at frame 600`. Game A and B produced identical capture results; the failed
frame was only compared to the selected runner reference after input and audio equality had passed. No captured
image or raw PCM was uploaded.

The failed reference used runner frame 601 for zero-based Matroska index 600. The already passing edge check
uses one-based capture labels: it extracts index `label - 1` and compares label 518/519 to runner 519/520. In
that same output stream, zero-based index `N` therefore maps to runner frame `N + 2`. The selected references
are corrected to runner frames 602/1202. The harness now records `capture_frame_offset=1` separately from
`video_index_offset=2`; no image or audio equality gate changes. This mapping remains a candidate until the
next exact-head Mac host run proves both selected frames.

The full CI workflow ran for 21m09s from start to the Mac failure. Mac ARM64 waited 9m49s for a runner, then
spent 5m22s in build/test/package and 3m09s in RetroArch host integration. The perf job passed in 2m26s. The
remaining sanitizer and big-endian jobs were canceled after the selected-head Mac failure, because the repaired
head must repeat the required matrix. The completed Nightly run passed its four benchmark lanes, full vectors,
and bounded fuzz job in 15m54s (fuzz job: 15m43s). GitHub's timing API reported zero billable milliseconds,
which is not a dollar estimate. No duplicate run was started.

Focused local checks on the offset-correction working tree:

- `python3 -I tests/retroarch/verify.py game-results-self-test tests/fixtures/playable.inputs`: exit 0; both
  capture-label and video-index offsets are checked, with runner frames 519/520 and 602/1202 respectively.
- `python3 -I tests/retroarch/verify.py self-test`: exit 0; parser and PCM controls passed.
- `cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake`: exit 0; action, edge, and selected
  runner references use separate offset domains.
- `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake`: exit 0; host action registration
  is connected.
- `actionlint -ignore 'label "ubuntu-26[.]04(-arm)?" is unknown' -oneline .github/workflows/ci.yml`:
  exit 0.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake`, the exact 4,809-line check, sorted inventories, and
  `git diff --check origin/main`: exit 0.
- `cmake --workflow --preset ci` on repaired commit `e1f561c0`: exit 0; 756/756 tests passed in 82.86 seconds,
  all three macOS arm64 packages were produced, and 8/8 release checks passed in 1.68 seconds. The local
  `policy.quality_metrics` producer passed in 48.50 seconds against its existing bound. No quality limit changed.

The independent re-review is clear, and the repaired commit passes the full local CI workflow. The next hosted
run must prove selected frames 600/1200 against runner frames 602/1202, then complete every required platform,
the old RetroArch predicates, exact PCM equality, repeated A/V equality, and eight-file hash equality on one
head. No generated capture bytes are committed.

## Corrected video-index mapping on the exact head (2026-12-04)

PR run [47364699451](https://github.com/szTheory/schwaystation/actions/runs/47364699451) used head
`e1f561c03b7ccce62674d7f0bc7023a3fa754df8`. Its macOS ARM64 `RetroArch host integration` step completed with
success in 3m48s (job [145151513502](https://github.com/szTheory/schwaystation/actions/runs/47364699451/job/145151513502)).
The host log shows the selected zero-based Matroska indexes 600 and 1,200 generating runner references at
frames 602 and 1,202 (`VIDEO_INDEX_OFFSET=2`). Both 1,500-frame game runs and `verify.py game-results` passed
with input/capture/video offsets 2/1/2. Each run produced 1,105,347 nonzero stereo PCM sample pairs and the
same PCM SHA-256 `36f17079b13f086bbae31437590888737d89d49d97d203eb20ed19178f4084bb`; the verifier's exact
runner PCM and selected video comparisons exited successfully. The resulting selected video hashes are
`8c8777b5479dfa4da9aa3926031b2a1aadc4dc04b7ae316df28b366c40bca50e` (index 600) and
`a8670408218c943b9709aac908df9462bd5eae4713c5244a57667eac3bce370a` (index 1,200). Replay-only frame 61,
shifted-input rejection, card save/resume, replay video, tone capture, and the existing runner-image comparisons
also passed in that host step. Captures and PCM bytes were not uploaded.

Exact-head PR CI [47364699451](https://github.com/szTheory/schwaystation/actions/runs/47364699451) completed
success in 43m47s on the same SHA. All six native build/package legs, WASI, ASan, both BE32 shards, perf,
no-FP, OpenBIOS, GPU reference, hygiene, release rehearsal and the required roll-up passed. The Mac ARM host
job completed in 11m18s, including the 3m48s RetroArch step. BE32 broad took 35m39s and BE32 media took
42m58s. The exact-head hash-equality job completed in 8s and reported `hashes: 8 identical files`; the
required roll-up passed in 6s. No generated capture or PCM bytes were uploaded.

Nightly PR run [47364699336](https://github.com/szTheory/schwaystation/actions/runs/47364699336) completed
success in 15m45s. The full-vector job took 1m10s, benchmark lanes took 39–78s, and bounded fuzz took 15m34s.
Both workflows started their substantive jobs promptly and ran independent lanes in parallel. The GitHub timing
endpoint reported zero billable milliseconds for both runs; that is not a dollar estimate.

CI efficiency review: the previous successful BE32 run took 26m30s broad and 39m03s media; this run took
35m39s and 42m58s after Phase 18 changed the workload. The increase merits tracking but does not identify a safe
case to drop; the two required shards run in parallel and cover distinct selectors. The bounded fuzz campaign
is the Nightly long pole, and no quality-preserving reduction was supported. Windows ARM's standalone
quality-metric preflight took 2m31s (Windows x64: 47s), but the full required test suite still runs that metric
on both Windows legs; removing only the ARM early preflight would save runner time without shortening this
run's critical path, which was BE32 media. No workflow edit or extra full matrix was justified by this exact-head
run. GitHub's zero billable-millisecond report does not establish a monetary cost.

## Documentation-only current-head runs (2026-12-04)

PR CI [47378868012](https://github.com/szTheory/schwaystation/actions/runs/47378868012) ran on documentation/evidence head
`2d46cc692b5ef35aacd59f37d899ea4f9ec21136`. Its WASI test and artifact-upload steps completed successfully, but
GitHub marked the job cancelled; the run still had BE32 and hash jobs active. I requested run cancellation at
17:12:49 UTC before pushing the final phase-completion metadata head, so those remaining jobs would not consume
runner time on a head that could no longer merge. This run is not counted as passing required CI. The timing API
reported zero billable milliseconds, which is not a monetary estimate.

Nightly run [47378867995](https://github.com/szTheory/schwaystation/actions/runs/47378867995) on the same head
completed successfully in 16m09s: full vectors, all four benchmark lanes and bounded fuzz passed; the report job
was skipped by workflow design. Its timing API also reported zero billable milliseconds, not a dollar estimate.

CI efficiency review: although this head's added commit was documentation-only, the PR workflow selected its full
route because the overall PR diff still contains source changes. A lighter current-head route would need to prove
that the previous successful code checks still cover the new head; this run alone did not establish a safe,
reusable mechanism. No required job was dropped. The final phase-completion metadata head still needs its own
required PR CI result; exact implementation and host behavior remain covered by successful run `47364699451`.

## Final phase-completion head: exact CI and efficiency review (2026-12-04)

The final phase-completion head `59035db82b022b17f4f4ba97fd4935061732efb3` passed exact-head PR CI
[47386311545](https://github.com/szTheory/schwaystation/actions/runs/47386311545) in 69m24s and Nightly
[47386311536](https://github.com/szTheory/schwaystation/actions/runs/47386311536) in 16m11s. The CI run's six
native build/package legs, WASI, ASan, both BE32 shards, performance, no-FP, OpenBIOS, GPU reference, hygiene,
release rehearsal and cleanup, hash equality, and required roll-up all succeeded. The hash-equality job reported
eight identical files. Nightly's full vectors, four benchmark lanes, and bounded fuzz campaign all succeeded.

The macOS arm64 `RetroArch host integration` job
[145227732245](https://github.com/szTheory/schwaystation/actions/runs/47386311545/job/145227732245) passed in
the same run. Both 1,500-frame game sessions completed with the canonical 1,499-frame input replay and identical
snapshot digest. Each capture had 1,105,347 exact-count, nonzero stereo PCM sample pairs and the same SHA-256;
`game-results` passed the exact runner audio comparison, repeatability checks, and selected video comparisons.
Zero-based Matroska indexes 600/1200 mapped to runner frames 602/1202. The old host predicates, including the
shifted-input rejection and runner-frame controls, also passed. Capture, PCM, screenshot, and disc bytes stayed
in build storage and were not uploaded.

The CI efficiency review compared this run with the preceding green implementation-head run. The overall CI
critical path rose from 43m47s to 69m24s, driven by BE32 broad (68m29s versus 35m39s); BE32 media took 44m08s
versus 42m58s. Broad's 705-test CTest run took 3,712.66 seconds of real time, versus 1,982.23 seconds before.
Its measured process time increased at a similar rate across categories: `portable` 14,597.59 versus 7,817.25
seconds, `fixtures` 5,239.59 versus 2,870.14, and `disc` 3,252.49 versus 1,722.19. ASan's job took 31m41s
versus 16m18s, with CTest real time 1,683.88 versus 844.28 seconds. This broad, roughly 1.8–1.9x slowdown
across unrelated test categories points to hosted-runner throughput variance rather than one newly serialized
test group. The same required work passed, so this run does not support dropping coverage, reducing cases, or
changing parallelism. Nightly took 16m11s, close to its prior 16m09s run. GitHub's timing API reported zero
billable milliseconds; that is not a dollar estimate.
