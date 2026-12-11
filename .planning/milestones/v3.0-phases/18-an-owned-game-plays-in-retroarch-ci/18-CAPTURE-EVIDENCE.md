# Phase 18 Plan 05: RetroArch capture evidence

## Status

**Capture proven; Plan 05 incomplete.** The corrected pinned-app run on head
`abac1def9631cec2fbcb9251bbb36966323583b2` produced the required finalized game-session audio/video capture.
The exact-head required CI run later failed only the cross-platform hash-equality gate because Windows ARM64
emitted CRLF for the generated playable CUE. The CUE is now normalized and locally verified; Plan 05 remains
open until a corrected changed-head required run passes all gates.

## First hosted attempt

- Head: `f07dfd5c5b39783fb60794ae78899caf6da220a8`
- CI: [run 46758205697](https://github.com/szTheory/schwaystation/actions/runs/46758205697)
- Nightly: [run 46758205412](https://github.com/szTheory/schwaystation/actions/runs/46758205412), passed
- Platform: pinned RetroArch 1.22.2 on macOS ARM64
- Game-capture command (run from the repository root):

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-audio" "-DSHOT=$PWD/build/frames/game-audio" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DVERIFY=tests/retroarch/verify.py -DMODE=game-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

- Exit status: `1`. RetroArch started and loaded the core, but reported `Failed to load content` for each of
  `game-capture`, `game-ffmpeg-wav-capture`, and `game-av-capture`. The isolated session had the full
  `openbios.bin`; the core's default `schwaystation_bios = none` resolves disc content to
  `openbios-fast.bin`. The failure occurred before gameplay, recording finalization, PCM parsing or frame checks.
- Capture predicates: **not established**. No accepted WAV payload, nonzero PCM, finalized FFmpeg recording,
  or indexed video frames were produced. Do not treat the copied BIOS file or recorder configuration as proof.
- Windows x64 and ARM64 also failed during FFmpeg fixture setup: GNU Make did not use the selected configure
  shell, so generated configure shell quoting failed. Hosted verification of the corrected Make invocation is
  pending.
- CI consumed 7,706 runner-seconds (128.4 runner-minutes) over 19m25s wall time before the run was stopped after
  the independent failures were isolated. The required aggregate did not complete the critical-path producer;
  there is no exact-head timing comparison for this run. Nightly completed successfully in 1,497 runner-seconds.

## Corrective changes and local evidence

- Added `openbios.bin` to the libretro BIOS choices, documented it, tested the advertised option, and select it
  together with full boot for all three game capture modes.
- The selected-SHELL Make override was reviewed, then disproved by the next hosted run; it did not prevent
  the FFmpeg AWK dependency recipe from losing a backslash. It is superseded.
- Focused source review of both fixes found no blockers.
- Reused generated media while reconfiguring: `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0, 1.2 seconds.
- `cmake --build build/ci --target schwaystation_libretro schwaystation-test-libretro-host --parallel 2` — exit 0; no work remained.
- `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 2 -R '^(libretro[.]options[.]profile|libretro[.]content[.]lifecycle|libretro[.]content[.]profile|fixtures[.]retroarch[.]parsers|fixtures[.]media_toolchain[.]identity_cache)$'` — exit 0, 6/6 in 1.67 seconds.
- `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4714 -P tests/cmake/line_budget.cmake` — exit 0 at 4,714/4,714. `git diff --check origin/main` — exit 0.

The local media directory can be reused on later CMake reruns by setting `SCHWAYSTATION_DISC_MEDIA_DIR` to the
matching `build/<preset>/disc-media` directory **before configure**. Omitting it caused one avoidable 276.6-second
pinned psxavenc configure during the first local target build.

The CI fast path already runs RetroArch immediately after packaging inside the existing macOS ARM job, avoiding
a second package/media setup while keeping the same host suite and five-minute host-step bound. The failed run
identified no further safe reduction that preserves all required platforms and checks. Compare the hosted
quality metric on the next completed run; do not infer it from this cancelled/incomplete timing.

## Second hosted attempt: shell-variable fix disproved

- Head: `8f90b90137385afb5df5e35602f7c0c11c4591d9`
- CI: [run 46766351766](https://github.com/szTheory/schwaystation/actions/runs/46766351766)
- Windows x64 job: [build job 143068205128](https://github.com/szTheory/schwaystation/actions/runs/46766351766/job/143068205128)
- Command: `tools/build-fixture-media.sh "build/ci-msvc/phase18-media-tools" "build/ci-msvc/disc-media"`
- Exit status: `1` in the x64 Windows FFmpeg build step after 2m06s. The pinned configure script emits
  `gsub(/\\/, "/")` for MSVC include scanning, but the executed AWK text was `gsub(/\/, "/")`, which has a
  malformed regular expression. The prior command-line `SHELL` override did not fix the escape loss.
- Windows ARM64 was canceled while in the same fixture-media step; that lane did not produce an independent
  result. macOS ARM64 was canceled during fixture-media setup before RetroArch launched. No game capture ran.
- CI ended canceled after 5m18s wall time and 2,770 runner-seconds (46.2 runner-minutes). The required
  aggregate failed due to the known Windows failure and cancellation; no exact-head quality timing or critical
  path comparison was produced. Nightly run
  [46766351683](https://github.com/szTheory/schwaystation/actions/runs/46766351683) passed all four benchmark
  jobs and the vector job; its fuzz job later hit its 23-minute timeout, detailed below.

The current repair removes only FFmpeg's generated compiler dependency scanners for Windows builds by passing
`CCDEP=`, `CXXDEP=`, and `HOSTCCDEP=` to GNU Make. This bypasses the malformed optional AWK depfile route while
still compiling and linking all targets. The CMake helper deletes and re-extracts FFmpeg source whenever it
needs a build, so it does not reuse incremental compiler dependency files. Focused review found no issue, and
the local Make probe and regression control pass; hosted Windows verification is pending.

- A disposable Makefile made each scanner variable fail if expanded; `make -f "$probe_dir/Makefile" CCDEP= CXXDEP= HOSTCCDEP= all` — exit 0 and retained the compile/link recipe. The probe directory was removed by its shell trap.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 in 0.9s.
- `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 1 -R '^fixtures[.]media_toolchain[.]identity_cache$'` — exit 0, 1/1 in 0.03s.
- The local host cannot reproduce the Windows Make shell. The Windows job on the next changed head remains the decisive check.

## Nightly timeout miss and measured correction

- Run: [46766351683](https://github.com/szTheory/schwaystation/actions/runs/46766351683), head
  `8f90b90137385afb5df5e35602f7c0c11c4591d9`. Nightly ended canceled at its configured 23-minute job limit;
  runner usage was 1,674 seconds (27.9 runner-minutes) across all jobs. Four benchmark jobs and the full vector
  job passed. The fuzz job completed `exe`, `cue`, `cnf`, `m3u`, and `cdrom`, then was canceled; the remaining
  eight of 13 required campaigns did not run, so the full fuzz gate did not pass.
- Fuzz setup and fixture production took 17m43 before campaign execution. The dependency step took 11m56 while
  downloading 47.9 MB of required packages from the Ubuntu mirror; the same step took about 28 seconds on the
  prior successful Nightly run. Owned fixture generation added 4m58 and sanitizer targets took 8 seconds. The
  slow package fetch is an observed runner/mirror outlier, not repeated build work, so no package cache or
  dependency rewrite is justified from this run alone.
- The full route runs 13 campaigns (`exe` plus 12 subsystems), each with its existing 60-second limit and
  observed 61-second wall completion. Measured worst setup (17m43) plus 13m13 of campaigns is 30m56. The
  provisional `timeout-minutes` is raised to 35, leaving about four minutes of allowance while preserving all
  cases, seeds, limits, and assertions. GitHub documents a positive integer job timeout with a 360-minute
  maximum: [workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idtimeout-minutes).
- Before pushing, run the cheap local
  `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` check. The next hosted
  Nightly run will establish whether the measured allowance completes all campaigns.

## Third hosted attempt: FFmpeg/MSVC and legacy option failures

- Head: `729b6ff867a63d4aa05abfa36aad5c9649995a2d`
- CI: [run 46771842240](https://github.com/szTheory/schwaystation/actions/runs/46771842240)
- Nightly: [run 46771842177](https://github.com/szTheory/schwaystation/actions/runs/46771842177)
- Windows x64 job [143087377411](https://github.com/szTheory/schwaystation/actions/runs/46771842240/job/143087377411) and
  Windows ARM64 job [143087377397](https://github.com/szTheory/schwaystation/actions/runs/46771842240/job/143087377397)
  both reached FFmpeg compilation, then failed because `compat/float/limits.h` uses MSVC-unsupported
  `#include_next`. The earlier dependency-scanner fix worked.
- Linux x64, Linux ARM64, macOS x64 and macOS ARM64 all failed at the libretro host checks because the
  version-0 BIOS variable string omitted `openbios.bin`, even though the core-options-v2 list contained it.
  The macOS ARM CTest failure stopped the job before RetroArch, so this attempt did not test game loading,
  capture finalization, PCM or frame decoding.
- The local repair preflights MSVC's system `<float.h>` and `<limits.h>`, then strips only FFmpeg's exact
  `-I$(SRC_PATH)/compat/float` token from `CPPFLAGS`. Its control preserves neighboring flags, similarly named
  paths and other variables. The legacy BIOS string now advertises the same `openbios.bin` option as v2.
- Review: independent focused source review, no findings. Local checks:
  - `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 in 0.8 seconds.
  - `cmake --build build/ci --target schwaystation_libretro schwaystation-test-libretro-host --parallel 2` — exit 0.
  - `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 2 -R '^(libretro[.]host($|[.])|fixtures[.]media_toolchain[.]identity_cache)$'` — exit 0, 2/2 in 32.06 seconds.
  - `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 1 -R '^libretro[.]host[.]pal$'` — exit 0, 1/1 in 0.16 seconds.
  - `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake`, the equivalent `MODE=timeouts`
    command, and `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` — each exit 0.
  - `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4714 -P tests/cmake/line_budget.cmake`
    — exit 0 at 4,714/4,714; `git diff --check origin/main` — exit 0.
  MSVC compilation and actual capture remain hosted-only.
- Nightly run 46771842177 passed all 13 fuzz campaigns and all vector/benchmark jobs. It used 1,497
  runner-seconds over 1,179 seconds wall time. The 35-minute fuzz timeout completed with ample margin; no
  campaign, assertion or seed was removed.

## Fourth hosted attempt: Windows float mode, actual game capture, and WASI timeout

- Head: `b58f66a9dc0f59f98f14b5b38bdb4e5807c74ee9`
- CI: [run 46776168917](https://github.com/szTheory/schwaystation/actions/runs/46776168917), ended cancelled after known failures
- macOS ARM RetroArch: [job log](https://github.com/szTheory/schwaystation/actions/runs/46776168917/job/143102574218)
- Windows x64 and ARM64 both reached FFmpeg compilation and failed with MSVC C2099 at `asrc_sinc.c(128)`.
  The selected `/fp:strict` mode refused to constant-fold floating arithmetic in C static initializers. The
  Windows toolchain now uses `/fp:precise`, which preserves expression ordering and rounding and matches the
  Unix no-fast-math/no-contraction policy; the exact system-header preflight remains. Pinned FFmpeg source is
  not modified. Microsoft documents this `/fp:strict` C2099 case in
  [C2099](https://learn.microsoft.com/en-us/cpp/error-messages/compiler-errors-1/compiler-error-c2099?view=msvc-170)
  and describes `/fp:precise` in [floating-point compiler options](https://learn.microsoft.com/en-us/cpp/build/reference/fp-specify-floating-point-behavior?view=msvc-170).
- Linux x64, Linux ARM64, macOS x64 and ASAN passed. `size.wasm` measured 1,014,665 bytes within its bound;
  both per-fixture instruction metrics also passed. The required aggregate failed, so no complete critical-path
  comparison was produced.
- Pinned RetroArch 1.22.2 loaded the owned disc, rendered 1,500 frames, and wrote the 310-byte game screenshot.
  Its built-in WAV recorder output was not a bounded RIFF/WAVE file. The FFmpeg audio-only WAV route created a
  zero-byte file. The separate FFmpeg A/V route finalized a Matroska container; FFprobe found FFV1/bgr0 video
  at 320x240 for 1,500 frames and PCM s16le stereo audio at 44.1 kHz/16-bit. It failed because the validator
  expected width 256. PCM extraction and indexed-frame validation did not run, so neither route is accepted.
  Raw captures were not uploaded.
- The validator and container-size bound now use 320x240. Audio-only failures now report bounded file size
  and the first 12 header bytes, without printing or retaining the PCM payload.
- The WASI job reached its 642-test portable suite after 6m44 of setup/build, including a 5m05 local media
  build, then hit its 9-minute job bound after 252 tests. The preceding complete 635-test WASI suite took
  165 seconds in [run 45949888885](https://github.com/szTheory/schwaystation/actions/runs/45949888885). The
  measured setup plus that suite exceeds the prior bound without allowance. CI now gives WASI 12 minutes,
  leaving about 2m30 for runner variance and preserving the full inventory.
- The run used 9,100 runner-seconds (151.7 runner-minutes) over 25m11 from first job start to final aggregate.
  After the Windows, macOS ARM and WASI results were known, the two running BE32 jobs were canceled to avoid
  paying for stale work; both required shards must still complete on the corrected head.
- Focused source review found no findings. Local checks after the source fixes:
  - `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 in 0.9 seconds.
  - `ctest --test-dir build/ci --output-on-failure --no-tests=error --parallel 2 -R '^(fixtures[.]media_toolchain[.]identity_cache|fixtures[.]retroarch[.]parsers)$'` — exit 0, 2/2 in 0.05 seconds.
  - `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` — exit 0; all 26 timeout declarations have a provisional note or run measurement.
  - `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake` — exit 0; all 52 action references are pinned.
  - `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` — exit 0.
  - Repository-check inventory — exit 0 at 4,714/4,714; `git diff --check origin/main` — exit 0.

Plan 05 remains incomplete. The next exact head must confirm Windows media under `/fp:precise`, all 642 WASI
tests, actual finalized game-session PCM whose reference-sized edge window matches the runner exactly, and indexed
video frames 600 and 1200. Inspect the complete hosted critical path and runner use; successful boot or container
metadata alone is not enough.

Plan 05 remains incomplete. Record the next exact head, run URL, exit status, finalization and decoder predicates,
PCM sample count/hash, decoded frame indices, CI critical path and Actions duration below. The pinned app must
prove both actual game-session audio capture and the unified A/V route.

## Final local FFmpeg profile verification

- Source head before push: `91aa786e52505c7994ec7f9b5fd717203898766c`. No hosted run URL exists for this local-only
  verification. It does not establish that the pinned RetroArch app finalized a real game-session recording.
- `tools/build-fixture-media.sh build/phase18-profile-check/tool build/phase18-profile-check/disc-media` — exit
  0. The minimal pinned FFmpeg 8.0.3 profile built and generated the expected media coverage (XA 7,056 sectors,
  CD-DA 4,704 frames, STR 1 frame). All four outputs matched their frozen hashes: `cdda.wav`
  `70c81bf7b244649c2102960faabf1ffe28c1068b8dadb42d9f5cec6ae93ebe24`, `media.sha256`
  `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8`, `movie.str`
  `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, and `xa.xa`
  `760e14b268cb4aa38055d9f49d5486af8ab25f31b9d164d32ca8284e836a4e28`.
- The produced FFmpeg advertised the required `s16le` and `image2` muxers and `scale` and `select` filters.
  Copying PCM from a two-second synthetic Matroska exited 0 and produced 352,800 bytes. Extracting its two
  frames to BMP exited 0; the validator accepted both as 320x240 and confirmed they were distinct. These are
  toolchain/extraction checks, not game capture evidence.
- `python3 -I tests/retroarch/verify.py self-test` — exit 0; parser and PCM controls passed. The separate
  fixture-media generator unit suite passed 12/12. The direct media-toolchain controls script exited 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/phase18-profile-check/disc-media" cmake
  --preset ci` — exit 0 (0.9 seconds). The focused identity-cache and RetroArch parser CTest selector passed
  2/2 in 0.07 seconds. `git diff --check origin/main` exited 0.
- `scripts/hygiene.sh` — exit 0 in about 61 seconds after replacing the absolute workspace path with the
  repository-root form.
- `act pull_request --dryrun --strict -W .github/workflows/ci.yml` with explicit mappings for all six runner
  labels — exit 0. Act validated the `changes`, `hygiene`, `title` and required-aggregate routing only; its
  synthetic pull-request event did not resolve the heavy matrix outputs, so it did not validate platform jobs
  or execute steps. Dry run created no Docker resources. Its task-scoped action cache was removed afterward.

Plan 05 remains incomplete until the corrected changed-head CI passes Windows FFmpeg and proves the pinned
RetroArch game-session Matroska, exact runner-reference PCM window and indexed frames 600 and 1200.

## Fifth hosted attempt: Windows library inventory and PCM mismatch

- Head: `a65159b42b49818e0cf10f28298ad07a5713a757`
- CI: [run 46794393254](https://github.com/szTheory/schwaystation/actions/runs/46794393254), canceled after
  confirmed failures. Windows x64 job [143165262609](https://github.com/szTheory/schwaystation/actions/runs/46794393254/job/143165262609),
  Windows ARM64 job [143165262968](https://github.com/szTheory/schwaystation/actions/runs/46794393254/job/143165262968),
  and macOS ARM64 capture job [143165262627](https://github.com/szTheory/schwaystation/actions/runs/46794393254/job/143165262627).
- Both Windows jobs built and installed pinned FFmpeg far enough to reach CMake's import-library/DLL inventory,
  then failed because it did not find exactly one `avformat` import library and runtime DLL. The original error
  omitted candidate counts and names. The next CMake failure message now reports those names and counts; it does
  not change library selection or acceptance.
- macOS ARM ran the game for 1,500 frames and wrote its screenshot. FFprobe accepted a finalized Matroska file
  with exactly two streams: FFV1/bgr0 video at 320x240 for 1,500 frames, and PCM s16le audio at 44.1 kHz,
  stereo, 16-bit. The extracted audio was exactly one stereo sample frame larger than the runner reference,
  but neither edge-aligned reference-sized window matched byte-for-byte. The validator rejected it as required.
  Indexed frames 600 and 1200 were not reached after PCM validation failed. No raw capture was uploaded.
- The CI run consumed 5,141 runner-seconds (85.7 runner-minutes) over 688 seconds (11m28s) wall time before
  cancellation. This is unweighted runner time, not a billing estimate. The aggregate critical-path producer
  did not complete, so there is no complete CI quality-metric comparison. Linux x64/ARM64 builds, WASI, no-FP,
  perf, OpenBIOS, GPU reference, title, classifier and hygiene checks passed; Windows x64/ARM64 and the macOS
  host step failed. ASAN, BE32 and macOS x64 jobs were canceled after both root failure categories were
  established.
- Independent Nightly run
  [46794393252](https://github.com/szTheory/schwaystation/actions/runs/46794393252) passed: 13 fuzz campaigns,
  the full vector suite and all three platform benchmarks. It used 1,284 runner-seconds (21.4 runner-minutes)
  over 1,006 seconds (16m46s) wall time. This is distinct coverage and remains green on this head; its observed
  duration alone does not justify changing the measured 35-minute allowance.
- The diagnostic follow-up reports only byte counts, SHA-256 digests and per-window differing frame positions;
  it does not log PCM sample values or retain captures. Exact match and one-extra-edge acceptance are unchanged.

## Bounded diagnostic patch local verification

- Focused follow-up review found no actionable issues and ran no tests.
- `python3 -I tests/retroarch/verify.py self-test` — exit 0; the new mismatch-diagnostic path ran while all
  short, long, mismatching and silence controls continued to reject invalid input.
- `cmake -DPROJECT_ROOT=. -DTEST_ROOT=build/ci/controls -P tests/fixtures/media_toolchain_controls.cmake` —
  exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 in 0.9 seconds.
  `ctest --test-dir build/ci -R '^fixtures[.]media_toolchain[.]identity_cache$|^fixtures[.]retroarch[.]parsers$'
  --output-on-failure --no-tests=error` — exit 0, 2/2 in 0.07 seconds.
- `git diff --check origin/main` — exit 0. Windows DLL inventory names and the hosted PCM mismatch positions
  remain unverified until the next changed-head CI run.

Plan 05 remains incomplete. The next changed-head run must resolve the Windows FFmpeg inventory and prove the
exact actual-session PCM comparison. If PCM still differs, use its bounded mismatch positions to investigate;
do not accept or trim a mismatching sequence. After PCM passes, indexed frame checks 600 and 1200 must also pass.

## Recorder and Windows import-path correction preflight

- Source head before push: `8b87b37b9e46dc68505d0206c5b250ff75d7b83a`. No hosted URL applies to these local checks.
- The focused independent source review found no actionable findings in the recorder configuration, Windows
  import-library lookup, cache reuse, or imported link targets.
- Pinned RetroArch 1.22.2's [FFmpeg recorder](https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_ffmpeg.c)
  initializes its recording resampler when `sample_rate` is configured. The capture config now leaves that
  field unset so PCM s16 is recorded at the native core rate. FFmpeg 8.0.3's pinned `pcm_s16le` encoder query
  (`build/ci/pins/psxavenc/ffmpeg/install/bin/ffmpeg -hide_banner -h encoder=pcm_s16le`) exited 0 and reported
  s16 format without fixed supported-rate constraints. Exact PCM acceptance remains unchanged.
- On Windows, the pinned FFmpeg MSVC configure places DLL import libraries under `bin`; the toolchain now uses
  that directory for install validation, cache reuse, and imported targets. Unix continues to use `lib`.
  The upstream default is visible in [FFmpeg 8.0.3 configure](https://chromium.googlesource.com/external/git.ffmpeg.org/ffmpeg/%2B/refs/tags/upstream/n8.0.3/configure).
- `python3 -I tests/retroarch/verify.py self-test` — exit 0.
- `cmake -DPROJECT_ROOT=. -DTEST_ROOT=build/ci/controls -P tests/fixtures/media_toolchain_controls.cmake` — exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 in 0.7 seconds.
- `ctest --test-dir build/ci --output-on-failure --no-tests=error -R '^(fixtures[.]media_toolchain[.]identity_cache|fixtures[.]retroarch[.]parsers)$'` — exit 0, 2/2 in 0.06 seconds.
- `git diff --check origin/main` — exit 0.
- `cmake --workflow --preset ci` — exit 0; configure/build passed, all 750 CI tests passed in 94.11 seconds,
  all three packages were generated, and the release selector passed 8/8.
- Removed the task-owned 521 MiB local RetroArch debug directory under `/private/tmp` after recording the
  relevant diagnostics; verified the directory is absent. Existing `build/ci` outputs are shared workflow cache.

These checks do not reproduce the pinned desktop recorder or Windows MSVC install path. Plan 05 remains
incomplete until the next changed-head hosted run proves both Windows routes and the exact finalized game-session
PCM plus indexed video frames 600 and 1200.

## Sixth hosted attempt: native PCM passes, guest video remains idle

- PR: [#52](https://github.com/szTheory/schwaystation/pull/52), head
  `1c674c702e3eb0725145aa94237db459c028cb07`.
- CI: [run 46802302969](https://github.com/szTheory/schwaystation/actions/runs/46802302969). The workflow
  ended canceled after the required jobs had already failed; the `CI required` aggregate consequently failed.
  The run used 6,395 runner-seconds (106.6 unweighted runner-minutes) over 946 seconds (15m46s) wall time. This
  is not a billing estimate. Its report/critical-path summary did not complete, so no full exact-head quality
  comparison is claimed. The `perf` job did pass the merge-base comparison: `testcard` was 1,620,381
  instructions at 0 bp and `gpu_motion` was 138,406,446 at 0 bp; both SPU and CD idle metrics passed.
- Windows x64 and ARM64 each built pinned FFmpeg, then failed while compiling pinned psxavenc `args.c` at line
  529: MSVC C2099, “initializer is not a constant,” followed by C4047 callback-to-string warnings. The first
  local fix converted the designated table to positional rows, based on the apparent field mismatch. The next
  hosted attempt still failed, so that diagnosis was wrong; the follow-up source inspection found the table
  references help values declared as static pointer objects. The corrected generated-copy fix and its early
  MSVC compile check are documented below.
- macOS ARM ran pinned RetroArch 1.22.2 for 1,500 frames. The finalized Matroska metadata and native
  `pcm_s16le`, 44,100 Hz, stereo, 16-bit extraction passed the exact runner-reference PCM check. The subsequent
  indexed frame comparison failed: frames 600 and 1200 were identical, and the final screenshot was only 310
  bytes. The owned guest waits for a controller-port response before drawing; the headless RetroArch session
  had no explicit core port device. The missing controller assignment is the evidence-backed cause of the
  stalled guest poll. The runner's verified
  game route uses `tests/fixtures/playable.inputs`, reaches the mailbox at frame 1,364, and yields different
  frames. The capture config now explicitly selects RetroPad/joypad (`input_libretro_device_p1 = "1"`) only
  for `game-av-capture`; the recurring config control verifies that mode scope. PCM and frame acceptance are
  unchanged.
- The other completed platform, no-FP, WASI, OpenBIOS, GPU-reference, performance, hygiene, title and routing
  checks passed. The known-failing remaining matrix jobs were canceled after the Windows and capture failures
  were established. A duplicate Nightly attempt was canceled; the prior Nightly run
  [46797296155](https://github.com/szTheory/schwaystation/actions/runs/46797296155) had passed. No additional
  required coverage was removed. The next hosted run will be monitored closely and its obsolete tail canceled
  as soon as all needed Windows and pinned-app evidence is conclusive.

## Local verification after the sixth hosted attempt

- `LC_ALL=C sort -c tests/fixtures/inventory.txt` — exit 0.
- `cmake -DROOT="$PWD" -DLIMIT=4714 '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -P tests/cmake/line_budget.cmake`
  — exit 0 at exactly 4,714/4,714.
- `cmake -DPROJECT_ROOT="$PWD" -DPROJECT_BINARY_DIR="$PWD/build/ci" -P tests/fixtures/psxavenc_msvc_controls.cmake`
  and `cmake -DPROJECT_ROOT="$PWD" -P tests/retroarch/config_controls.cmake` — exit 0; the table-order
  negative control and capture-mode config control passed.
- `cmake -DROOT="$PWD" -DCASE=disc_registration -P tests/cmake/workflows.cmake` — exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --preset ci` — exit 0 (0.9 seconds);
  focused CTest selectors for both new fixture controls — exit 0 (2/2).
- `git diff --check` — exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --workflow --preset ci` — exit 0.
  Configure and build passed with no compile work to repeat; all 752 CI tests passed in 133.17 seconds, all
  three packages were generated, and the release selector passed 8/8 in 1.71 seconds.
- Local frame diagnosis used the same NTSC-U, full-BIOS, playable-disc and mailbox route as CI, with
  `--inputs tests/fixtures/playable.inputs`. Captures at frames 600 and 1200 exited 0 and visibly differed;
  both runner runs reached the mailbox at frame 1,364. These are local runner observations, not RetroArch
  capture evidence. Raw frames and task-owned temporary directories were removed after diagnosis and verified
  absent.

The next reviewed changed head must confirm both Windows architectures compile the unchanged pinned psxavenc
semantics and the pinned RetroArch capture produces distinct guest frames as well as the already-proven exact
PCM. Plan 05 remains incomplete until that hosted run succeeds.

## Seventh hosted attempt: MSVC initializer and source-layout controls still fail

- PR: [#52](https://github.com/szTheory/schwaystation/pull/52), head
  `f2ba502b2ef7b1db93c157e401bee0aaff963c6a`.
- CI: [run 46809262719](https://github.com/szTheory/schwaystation/actions/runs/46809262719), canceled after the
  known failures. Windows x64 and ARM64 again failed compiling the generated `args.c` copy with C2099 and
  C4047. The positional rewrite did not resolve the compile failure. Linux x64, Linux ARM64, macOS ARM64 and
  WASI also failed `fixtures.psxavenc.msvc_compatibility` because that head's control searched only the
  include-mode `pins/psxavenc` cache, while the CI producer extracts into
  `phase18-media-tools/encoder/source`. The macOS game capture did not run.
- The run used 4,539 runner-seconds (75.7 unweighted runner-minutes) over 631 seconds (10m31s) wall time.
  This is not a billing estimate. The exact-head critical-path report did not complete, so no full quality
  metric comparison is claimed. Hygiene, title, changes, GPU reference, perf, no-FP and OpenBIOS jobs passed;
  remaining long jobs were canceled after the required failure categories were conclusive.
- The local diagnosis found that `format_info` statically initializes fields from six `static const char *const`
  help pointer objects. The corrected Windows copy changes those declarations to `static const char []`, which
  provides constant addresses while preserving the designated table, help text and callbacks. A bounded
  `/std:c11 /we4047` compile now runs before pinned FFmpeg setup in both script and include build paths and
  removes its object file on success or failure. This directly checks the previous C2099 and C4047 symptoms;
  MSVC confirmation remains hosted-only.
- The fixture control now prefers the script-mode pin cache and falls back to the include-mode cache. It checks
  the exact transformed output, verifies the pinned source hash remains unchanged, and rejects a changed help
  declaration.

## Local verification after the seventh hosted attempt

- Focused source review found no code-changing blockers.
- Both source-cache layouts passed `tests/fixtures/psxavenc_msvc_controls.cmake`. The exact transformed file
  compiled with local `cc -std=c11 -pedantic-errors`; this does not substitute for MSVC.
- `ctest --test-dir build/ci -R '^fixtures[.](media_toolchain[.]identity_cache|psxavenc[.]msvc_compatibility)$' --output-on-failure --no-tests=error`
  — exit 0, 2/2. These controls verify the bounded early compile is wired before FFmpeg setup and its temporary
  object is removed.
- `cmake -DROOT="$PWD" -DLIMIT=4714 '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -P tests/cmake/line_budget.cmake`
  — exit 0 at 4,714/4,714; `git diff --check` — exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --workflow --preset ci` — exit 0. All 752 CI
  tests passed in 142.87 seconds, three packages were generated, and release checks passed 8/8 in 1.69 seconds.

Plan 05 remains incomplete until a changed-head hosted run confirms the Windows C11 preflight, both Windows
media builds, exact native PCM, and distinct RetroArch frames 600 and 1200.

## Eighth hosted attempt: Windows media mismatch and static game frames

- PR: [#52](https://github.com/szTheory/schwaystation/pull/52), head
  `1380eba8d8f60232cdf2362373db046396c187ae`.
- CI: [run 46814234920](https://github.com/szTheory/schwaystation/actions/runs/46814234920), completed as
  cancelled after the independent failure categories were established.
- Windows x64 and ARM64 passed the MSVC C11 compatibility preflight, built the pinned encoder, and reported
  complete XA/CD-DA/STR source coverage. Both emitted manifest SHA-256
  `f17d6025b6fc4e37e293f8e76347d45741bd834aa8602b5c04f5731ac8384703` instead of the frozen
  `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8`. The previous error exposed only the
  aggregate manifest digest. The next source version prints the expected and actual media rows so the exact
  output difference is visible without uploading media.
- The macOS ARM64 RetroArch 1.22.2 job ran 1,500 frames and passed Matroska finalization, stream metadata and
  exact native PCM comparison. Frames 600 and 1200 were identical; the last PNG was 310 bytes. The port-1
  digital device setting was already present in the generated game config, so this run disproves the earlier
  hypothesis that adding that setting alone was sufficient. Inspection found that the authored game used
  unbounded serial receive and ACK waits. The guest now bounds each wait and continues drawing when no
  controller responds; its normal-disc regression checks mailbox completion, zero Cross edges and non-silent
  game PCM.
- macOS x64 stopped at a pinned archive download because the runner could not resolve the upstream hostname;
  this is not evidence of a code failure and still needs a hosted retry. Linux x64/ARM64, macOS ARM64 media,
  WASI, ASAN, no-FP, GPU-reference, performance, OpenBIOS, hygiene, title/classifier and route checks passed
  where reached. The result did not satisfy the required aggregate.
- The run consumed 6,845 runner-seconds (about 114.1 unweighted runner-minutes) between 05:02:54 and 05:24:43
  UTC (21m49s wall time). The full critical-path report did not finish, so this is not a CI quality-metric or
  billing comparison. The `be32 (media)` and `be32 (broad)` tails, each at 1,273 runner-seconds, were canceled
  after the media and RetroArch failures were conclusive. No required assertion or platform was removed.
- `ctest --test-dir build/ci -R '^fixtures[.]playable[.]disc$' --output-on-failure --no-tests=error` — exit 0,
  1/1 in 19.22 seconds, including the new no-controller full-disc boot and the existing scheduled-input proof.
  The focused media-generator suite passed 13/13; media-toolchain controls, generated RetroArch config controls,
  RetroArch parser self-tests, shell syntax and `git diff --check` all exited 0.
- A one-off local run of the installed RetroArch app exited before core startup with `Subprocess aborted`; it
  does not substitute for the pinned hosted app. Its task-specific directory under
  `/private/tmp/schwaystation-phase18-plan05-retroarch-verify` was removed after the process exited.
- After the host restart, `python3 -I tests/fixtures/media_generator.py tools/gen_disc.py` passed 13/13 and
  `fixtures.disc.media_normalize` passed 1/1 with exact assertions for canonical manifest shape
  `bytes=223,lf=3,cr=0,final_lf=True` and missing-final-LF shape
  `bytes=222,lf=2,cr=0,final_lf=False`. Media-toolchain and RetroArch config controls, the RetroArch
  verifier self-test, shell syntax, and `git diff --check` also passed. The full local CI/release workflow
  passed immediately before this assertion-only refinement; the final focused checks cover the changed test.
- `act pull_request --dryrun` exited 1 before starting jobs when Act prompted for a default runner image and
  received EOF. It created no containers and its task-specific cache was removed. No workflow files changed in
  this correction, so the previous successful route dry-run was not repeated.

Plan 05 remains incomplete. The next changed-head run must confirm both Windows hashes (with row-level output if
they differ), retry the macOS x64 download, and prove finalized native PCM plus distinct RetroArch frames 600
and 1200 on the pinned macOS app.

## Ninth hosted attempt: Windows STR transform mismatch and local correction

- PR: [#52](https://github.com/szTheory/schwaystation/pull/52), head
  `ce5c717c413e66790370dd0ae730ed7ba521fd5b`.
- CI: [run 46822219304](https://github.com/szTheory/schwaystation/actions/runs/46822219304), canceled after the
  Windows x64 media failure isolated the remaining parity issue. Its media step ran 182 seconds; FFmpeg's
  configure phase took 176 seconds. The full required critical-path report did not finish.
- Windows x64 produced the expected CD-DA and XA hashes but a different `movie.str` hash:
  expected `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, actual
  `980003e9404ec1623211c7ce35f6a6b093f168b5e2568feb23d366cb8001a07b`. Pinned-source tracing found that Unix
  enabled `HAVE_SSE2_INLINE` and used FFmpeg's SSE2 FDCT for the STR encoder, while MSVC used the scalar FDCT.
- The reviewed candidate disables inline assembly in the shared FFmpeg configure options and requires
  `HAVE_SSE2_INLINE=0` and `HAVE_X86ASM=0` on all producers. The frozen baseline remains unchanged. The local
  CMake producer rebuilt FFmpeg/psxavenc with that configuration; its recorded configure identity contains
  `--disable-inline-asm`, and its config header reports both assembly macros as zero.
- `cmake --build --preset ci --target schwaystation-disc-media` — exit 0. The generated media verified against
  the frozen baseline with `python3 -I tests/fixtures/media_generator.py tools/gen_disc.py
  --verify-generated-media --media-root build/ci/disc-media` — exit 0; CD-DA, STR, XA and manifest hashes all
  match. The media-generator unit suite passed 13/13; media-toolchain controls and the final source review
  passed. The controls also require the local encoder output to depend on both included CMake build inputs, so
  future local configure changes invalidate stale tool output.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --workflow --preset ci` — exit 0; 752/752
  tests passed in 90.84 seconds, three packages were generated, and release checks passed 8/8 in 1.82 seconds.
- The failed CI run used 3,500 unweighted runner-seconds over 6m22s wall time. Nightly run
  [46822219273](https://github.com/szTheory/schwaystation/actions/runs/46822219273) was canceled at 685
  runner-seconds over 5m57s; vector and benchmark jobs passed, while fuzz stopped after 345 seconds. These are
  runner-time totals, not a billing comparison. The macOS x64 download retry and integrated RetroArch capture
  were not established on this head.
- The successful earlier Act dry-run remains applicable because workflow files are unchanged. The attempted
  interactive dry-run stopped before job execution and created no containers.

Plan 05 remains incomplete. The next changed-head run must confirm Windows x64 and ARM64 hashes, retry the
transient macOS x64 download, and prove finalized native PCM plus distinct RetroArch frames 600 and 1200 on the
pinned macOS app.

## Corrected fixture and local preflight after run 46847351608

- Tested base head: `447b53e5bb46bba0fe9bece90fa53b70f23620cf`; the corrected candidate needs a new hosted PR run.
- CI: [run 46847351608](https://github.com/szTheory/schwaystation/actions/runs/46847351608), failed; Nightly
  [run 46847351578](https://github.com/szTheory/schwaystation/actions/runs/46847351578), passed.
- CI failures: Windows ARM64's bare `cmd /c` resolved to the MSYS executable after media setup amended `PATH`;
  Windows x64's docs freshness comparison treated CRLF/LF as stale; pinned macOS ARM64 captured identical
  pixels at frames 600 and 1200. CI used 9,902 unweighted runner-seconds over 34m45s wall time. Nightly used
  1,286 runner-seconds. These are runner-use figures, not billing totals. CI did not finish its aggregate
  quality producer, so no critical-path quality metric is claimed.
- The capture failure was caused by the fixture leaving every prior green marker visible until its 61-frame
  wrap, creating a filled trail and eventually identical images. `tests/fixtures/src/playable.asm` now clears
  the previous 5x5 marker before drawing the next one. The intended GP1 word remains `0x06C60260` (command 06h,
  X1=260h, X2=C60h). The source SHA-256 is
  `ddc8d7078ec5bf4a324ba3fa0272f30a58aa5a7e04103a0f158f08f26f304f98`, matching the fixture manifest.
- Windows setup now invokes `"$env:WINDIR\System32\cmd.exe"` directly. Compatibility-doc freshness strips
  trailing CR for comparison only and prints bounded byte-difference diagnostics for true content changes;
  the control generates CRLF, verifies freshness, restores LF, and retains stale-content checks. The strict
  identical-frame assertion now includes hash, color count, nonblack pixels and dimensions in its failure.
  Focused final source review found no findings; the Windows and pinned RetroArch behavior still need hosted
  evidence.
- Local fixture rebuild command
  `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --build --preset ci --target
  schwaystation-playable-fixture schwaystation-disc-fixtures schwaystation-run` — exit 0.
- No-input runner captures at frames 600 and 1200, converted to BMP with `sips` and checked with
  `python3 tests/retroarch/verify.py distinct ...` — exit 0; `256x240, frames are distinct`. The task's
  `/private/tmp` capture directory was removed and checked absent.
- Focused selector
  `ctest --test-dir build/ci -R '^(fixtures[.]playable[.](direct|controls|disc|repeat)|policy[.]compat_doc_fresh|fixtures[.]retroarch[.]parsers)$' --output-on-failure --no-tests=error`
  — exit 0, 6/6 in 51.34s. `cmake -DROOT=. -DCASE=disc_registration -P tests/cmake/workflows.cmake`,
  `sh scripts/compat-controls.sh docs "$PWD" "$tmp_root"`, shell syntax checks, parser self-test, manifest
  hash check, 4,714-line repository budget, and `git diff --check origin/main` — all exit 0.
- `act pull_request --dryrun --strict -W .github/workflows/ci.yml` with temporary per-runner mappings — exit 0.
  It checked `changes`, `hygiene`, `title` and required-job routing only, ran no platform jobs, and created no
  Docker resources; its temporary cache was removed.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --workflow --preset ci` — exit 0;
  752/752 tests passed in 79.64s, all three packages were generated, and release checks passed 8/8 in 1.67s.
  This is local evidence only and does not establish Windows or pinned RetroArch behavior.

Plan 05 remains incomplete until a new changed-head CI run confirms both Windows media producers, the finalized
game-session A/V container, exact runner-reference PCM, and distinct indexed RetroArch frames 600 and 1200.

## Hosted capture passed; Windows CRLF control exposed a normalizer bug

- Head: `919fb582337d4642561a054cf3a52c4befdd92a0` on PR #52.
- CI: [run 46865107040](https://github.com/szTheory/schwaystation/actions/runs/46865107040), canceled after
  Windows x64 and ARM64 each failed only `policy.compat_doc_fresh`; Nightly
  [run 46865107047](https://github.com/szTheory/schwaystation/actions/runs/46865107047), passed.
- Both Windows architectures completed fixture-media generation and restored native MSVC successfully. Their
  CTest output reported 10,601 generated bytes versus 10,694 CRLF-control bytes, a 93-byte difference after
  the prior AWK normalization. The Windows jobs ran 543 and 549 tests respectively before stopping on that
  one failure. This disproved the previous normalization fix. The macOS x64 and ARM64 build/test/package jobs
  passed; the CI run was canceled after 15m31s wall time and 6,987 summed job-seconds. Its BE32, ASan and
  hash-equality tails were canceled, so no full CI result or critical-path quality report is claimed.
- The pinned macOS ARM64 RetroArch host job passed, including the actual 1,500-frame game A/V capture.
  FFprobe reported FFV1/bgr0 video at 320x240 for exactly 1,500 frames, and PCM s16le audio at 44.1 kHz,
  stereo, 16-bit. The captured PCM had 1,104,609 samples / 4,418,436 bytes, exact byte-count alignment with
  the runner reference, SHA-256
  `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`, and nonzero samples. The driver
  reported `AV_OUTCOME=success`; decoded frames 600 and 1200 were distinct. The integration step took 1m43s.
- Nightly passed the full public vector suite, all four benchmark jobs and the complete bounded fuzz suite in
  16m31s (1,325 summed job-seconds; longest job: fuzz at 975s). These checks add coverage beyond the platform
  suite and were left running after the independent Windows CI failure.
- The correction checks raw bytes and accepts CR only immediately before LF, then removes CR for comparison.
  Its diagnostic compares normalized files when available and falls back to the original files when the raw
  validation rejects early. The stale-doc control inserts a lone CR before ordinary text and requires
  rejection, while retaining the CRLF acceptance control. Focused final source review found no findings.
- `sh -n` and `bash -n` for `scripts/compat-doc.sh` and `scripts/compat-controls.sh` — exit 0. The direct docs
  controls passed with a unique `/private/tmp` work root, verified absent after completion. The focused
  `policy.compat_doc_fresh` CTest — exit 0, 1/1 in 0.39s. `cmake -DROOT=. -DCASE=disc_registration
  -P tests/cmake/workflows.cmake`, `git diff --check origin/main`, and the 4,714-line repository budget — all
  exit 0.
- `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media" cmake --workflow --preset ci` on the reviewed
  correction — exit 0; 752/752 tests passed in 81.89s, all three packages were generated, and release checks
  passed 8/8 in 1.64s. The local host is macOS, so Windows/MSYS confirmation remains hosted-only.

Plan 05 remains incomplete pending a new hosted run with both Windows jobs green and the full required CI gate
complete. The successful pinned A/V capture is valid partial evidence for head `919fb582`; the next changed-head
CI must still complete all required platform and capture gates.

## Hosted verification on reviewed head cb8595f8

- CI run [46870683671](https://github.com/szTheory/schwaystation/actions/runs/46870683671) ran on PR #52 head
  `cb8595f8b833441655f3679d59fe97151572c8b6`. The macOS ARM64 package and RetroArch integration job passed.
  Its game-session command used `MODE=game-av-capture`, `FRAMES=1500`, the pinned RetroArch 1.22.2 app, full
  OpenBIOS, the owned playable disc, pinned FFmpeg/FFprobe and the runner PCM reference; the host step exited 0
  in 86 seconds. The step reported `AV_OUTCOME=success`, FFV1/bgr0 320x240 video with 1,500 frames, and
  PCM s16le stereo at 44,100 Hz with 1,104,609 samples / 4,418,436 bytes, `alignment=exact-count`, nonzero
  content, and SHA-256
  `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`. Its indexed-frame predicate reported
  distinct frames. The job retained no capture artifact.
- Both Windows jobs failed only `policy.compat_doc_fresh`: generated output was 10,601 bytes and the
  CRLF-controlled output 10,694 bytes. The new `od`/`awk`/`tr` path still rejected the positive CRLF control;
  local macOS success did not establish Windows behavior. The logs and exact job results are available at
  [Windows x64](https://github.com/szTheory/schwaystation/actions/runs/46870683671/job/143424008111) and
  [Windows ARM64](https://github.com/szTheory/schwaystation/actions/runs/46870683671/job/143424008193).
- After confirming the same changed check failed on both architectures, CI was canceled at 13m46s wall time.
  It used 6,458 aggregate runner-seconds; the longest canceled job was macOS x64 at 779 seconds, and BE32
  media, BE32 broad and ASan had each run 777–778 seconds. These are runner-time figures, not billing totals.
  Linux x64/ARM64, macOS ARM64 including the host capture, WASI, hygiene, GPU reference, perf, OpenBIOS and
  both no-float lanes passed. The required-check aggregator failed before its exact-attempt timing producer,
  so this canceled run has no valid final critical-path measurement.
- Nightly run [46870683847](https://github.com/szTheory/schwaystation/actions/runs/46870683847) was canceled after
  its vectors-full and four benchmark lanes passed; its fuzz job had used 506 seconds and the run used 852
  aggregate runner-seconds. The preceding Nightly run
  [46865107047](https://github.com/szTheory/schwaystation/actions/runs/46865107047) had already passed vectors,
  all benchmark lanes and every fuzz campaign on the same emulator/fixture source. The only intervening
  source changes were the compatibility-doc normalizer and its controls, so the duplicate fuzz run was stopped
  after checking the exact delta; no emulator, fixture, workflow or fuzz input changed between those heads.

Plan 05 remains incomplete until a reviewed successor head passes the CRLF and negative controls on both
Windows architectures, preserves the successful hosted A/V predicates, and completes the required CI gates.

## POSIX shell repair passed local checks but failed hosted Windows (2026-12-02)

- After review, the docs checker replaced `od`/`awk`/`tr` byte processing with a POSIX `read -r` loop. It
  removes one CR only from complete CRLF records, rejects any remaining embedded CR, and leaves a terminal
  unterminated record out of the normalized output so comparison rejects it. The control accepts CRLF and
  rejects both an embedded CR and a terminal bare CR. The focused source review found no findings; see
  `18-05-REVIEW.md`.
- `sh -n scripts/compat-doc.sh scripts/compat-controls.sh` and `bash -n` for the same files — exit 0.
  `sh scripts/compat-controls.sh docs "$PWD" "$task_root"` with a unique `/private/tmp` root — exit 0; the
  root was removed and confirmed absent. The direct repository-check budget command with `-DLIMIT=4730` — exit
  0 at exactly 4,730/4,730 lines. `cmake -DROOT=. -DCASE=disc_registration -P tests/cmake/workflows.cmake`
  and `git diff --check` — exit 0.
- `cmake --preset ci` — exit 0 in 0.8s. The focused
  `ctest --test-dir build/ci -R '^(policy[.]compat_doc_fresh|policy[.]gate_budget)$' --output-on-failure
  --no-tests=error` — exit 0, 1/1 in 0.49s. `SCHWAYSTATION_DISC_MEDIA_DIR="$PWD/build/ci/disc-media"
  cmake --workflow --preset ci` — exit 0, 752/752 tests passed in 83.07s, all three packages generated, and
  release checks passed 8/8 in 1.76s. `cmake --workflow --preset hygiene` — exit 0, 22/22 in 51.25s.
- `act pull_request --dryrun --strict -W .github/workflows/ci.yml` — exit 1 at Act's interactive default-image
  prompt (EOF); it started no jobs or containers. The workflow changes only update the measured budget value,
  and the direct workflow wiring check and full local CI/hygiene workflows passed. A prior successful Act
  dry-run on the unchanged routing is recorded above. No Windows behavior is claimed from these local checks.
- The local suite reused `build/ci/disc-media`; no fixture-media toolchain inputs changed. Task-owned temporary
  roots were removed; no Docker resources or task-owned local test processes remain.

The subsequent hosted run disproved this candidate: Windows x64 again failed only the CRLF freshness control,
and Windows ARM64 was canceled before completion. See run
[46877342187](https://github.com/szTheory/schwaystation/actions/runs/46877342187). This local pass did not
establish Windows stream behavior. The run used 5,625 aggregate runner-seconds and ended canceled; its required
gate stopped before critical-path measurement.

## Git CR-at-EOL comparison reviewed and locally verified (2026-12-02)

- Replaced shell stream normalization with Git's built-in `diff --no-index --ignore-cr-at-eol` comparator,
  disabling external diff and textconv. The script treats comparator status 0 as fresh, 1 as stale and larger
  statuses as tool errors. The retained CRLF positive control and embedded/terminal bare-CR negative controls
  exercise the distinction. The independent source review found no comparator or control findings; it caught
  and prompted correction of the measured budget from 4,717 to the exact 4,722 lines.
- `sh -n scripts/compat-doc.sh scripts/compat-controls.sh`, exact 4,722-line budget, workflow registration
  control and `git diff --check` — exit 0. `sh scripts/compat-controls.sh docs "$PWD" "$task_root"` — exit 0;
  the unique task root was removed and confirmed absent. The focused `policy.compat_doc_fresh` selector passed
  1/1 in 0.43s.
- `cmake --workflow --preset ci` — exit 0; 752/752 tests passed in 89.59s, all three packages were generated,
  and release checks passed 8/8 in 1.55s. `cmake --workflow --preset hygiene` — exit 0, 22/22 in 59.80s.
  Existing `build/ci/disc-media` was reused; no media tool inputs changed.
- `act pull_request --dryrun --strict -W .github/workflows/ci.yml` with explicit mappings for all six runner
  labels and a task-local `XDG_CACHE_HOME` — exit 0; changes, hygiene, title and required-job routing validated.
  It ran no jobs or containers; the task cache was removed. An earlier attempt failed because Act used its
  default action cache outside the writable workspace; that task temp directory was also removed. These local
  checks do not establish Windows behavior.

Plan 05 remains incomplete until a pushed successor passes both Windows CRLF controls and the required CI gates,
while preserving the successful hosted A/V predicates above.

## Windows comparator pass and timing-path failure on head 53fe1ae5 (2026-12-02)

- CI run [46882977009](https://github.com/szTheory/schwaystation/actions/runs/46882977009) exercised the Git
  comparator on Windows x64; `policy.compat_doc_fresh` passed in 5.05 seconds. The Windows x64 build later
  failed `policy.quality_metrics`, not the documentation check. The failing `required_match` case reported
  `scripts/ci-critical-path.sh: line 60` could not open `/tmp/schway-ci-path.3611/jobs.json` because that
  PID-named scratch directory was absent. This was a separate timing-test harness failure.
- The same run's macOS ARM64 host job
  [143466919842](https://github.com/szTheory/schwaystation/actions/runs/46882977009/job/143466919842) passed
  the complete game capture on head `53fe1ae5bbbf5bbeb49733bb67454c0c791be3db`: `AV_OUTCOME=success`; 1,500
  distinct FFV1/bgr0 320x240 frames; PCM s16le, stereo, 44,100 Hz, 1,104,609 samples / 4,418,436 bytes;
  exact runner-reference alignment; nonzero samples; SHA-256
  `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`. The capture step took 30.36 seconds.
- Required CI was canceled after the x64 failure at 6,355 aggregate runner-seconds; this is runner time, not
  billing. The required-check gate therefore produced no critical-path result. Nightly
  [46882977065](https://github.com/szTheory/schwaystation/actions/runs/46882977065) was canceled at 375 runner-
  seconds after the classifier and unaffected vector/benchmark lanes. Comparing from the last full Nightly head
  `919fb582337d4642561a054cf3a52c4befdd92a0` found only workflow, compatibility-check and planning files, so
  remaining emulator, fixture and fuzz campaigns were redundant for this delta.
- The fix replaces the PID-derived scratch path with `mktemp -d` under `RUNNER_TEMP` (falling back to `TMPDIR`)
  and traps cleanup of only that unique directory. Source review found no issues. Local focused timing and docs
  checks passed 2/2 in 37.28 seconds; hygiene's exact line-budget gate passed 1/1 in 0.01 seconds; exact budget
  and workflow-registration preflights passed at 4,721 lines. The prior full local CI pass on the same emulator
  and fixture sources remains valid; the hosted changed-head CI run remains required.

Plan 05 remains active until the timing scratch fix passes on Windows and the full required CI gate succeeds.

## Reconfirmed pinned-app capture on head 95fdae9a

CI run [46887258218](https://github.com/szTheory/schwaystation/actions/runs/46887258218), macOS ARM64 host job
[143481848584](https://github.com/szTheory/schwaystation/actions/runs/46887258218/job/143481848584), used the
pinned RetroArch 1.22.2 app and exited the A/V action successfully in 32.60 seconds. The command was:

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-av" "-DSHOT=$PWD/build/frames/game-av" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DFFMPEG=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffmpeg -DFFPROBE=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffprobe -DVERIFY=tests/retroarch/verify.py -DMODE=game-av-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

It reported `AV_OUTCOME=success`, 1,500 distinct FFV1/bgr0 320x240 frames, and nonzero PCM s16le stereo at
44,100 Hz with 1,104,609 samples / 4,418,436 bytes, exact-count alignment to runner output, and SHA-256
`6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`. The overall CI run was canceled after
both Windows architectures failed `policy.quality_metrics`; it did not produce a required-gate critical-path
measurement. No capture artifacts were retained.

## Windows timing-path transport failure on head ab3e8f93 (2026-12-03)

- PR #52 CI [run 47172098625](https://github.com/szTheory/schwaystation/actions/runs/47172098625) failed the
  early `policy.quality_metrics` preflight on both Windows x64 and ARM64. Each failure came from the
  `checked_pr_baseline` case: `timing: missing workload input: .github/workflows/ci.yml`. Both configure steps
  succeeded; the preflight stopped before media setup. `CI required` failed after the canceled dependencies,
  so the workflow did not produce a critical-path measurement and did not reach the macOS RetroArch host job.
- The run was canceled at 399 seconds wall time after 3,164 aggregate runner-seconds. GitHub's timing endpoint
  returned zero billable milliseconds; this is not a billing estimate. `gh run cancel 47172098625` exited 0;
  the completed run status is `cancelled`.
- Nightly [run 47172098656](https://github.com/szTheory/schwaystation/actions/runs/47172098656) used the full
  PR route. It passed full vectors and all four benchmark jobs; fuzz was canceled before completion after
  confirming that no emulator, fixture, vector or fuzz input changed since full successful Nightly
  [46865107047](https://github.com/szTheory/schwaystation/actions/runs/46865107047). It used 747 runner-seconds
  over 371 seconds wall time. The timing endpoint reported zero billable milliseconds; this is not a billing
  estimate.
- The corrected producer encodes each path as a URI before line transport, strips only the transport CR, and
  decodes bytes under `LC_ALL=C`. The test shim removes a CR already emitted by Windows jq before forcing CRLF.
  POSIX tests a non-ASCII path with a literal CR; Windows uses filesystem-valid names and checks fingerprint
  stability. The focused review found no findings. The exact local budget is 4,784/4,784, and the updated
  workload fingerprint is
  `4036d7a99f7f7a869e57828ee1187dee4cea2efe0c75a3d339a46c399de28c27` with the unchanged 2,249–3,293-second
  bounds.
- Local evidence: `cmake --preset ci`, exit 0; `ctest --test-dir build/ci -R '^policy[.]quality_metrics$'
  --output-on-failure --no-tests=error`, exit 0, 1/1 in 35.69 seconds; pin, timeout and disc-registration
  preflights, exit 0; exact line-budget, shell syntax, JSON and diff checks, exit 0. The synthetic producer
  measured 2,500 seconds against the refreshed fingerprint and passed the configured bounds; it is not an
  actual hosted timing measurement.

Plan 05 remains incomplete until a pushed reviewed head passes both Windows jobs and the required CI aggregate,
including the pinned RetroArch A/V and PCM checks.

## Windows FIND collision and full game capture on head c982deec (2026-12-03)

PR #52 CI [run 47178988299](https://github.com/szTheory/schwaystation/actions/runs/47178988299) passed the
early `policy.quality_metrics` preflight on Windows x64 and ARM64. The full Windows x64 CTest later failed the
same test in `required_match` because System32's text-search `FIND` resolved where the test-only input scan
expected POSIX `find`; the workflow's full-suite environment exposed this host-command collision. Windows
ARM64, Linux and macOS builds, WASM and ASan completed successfully. BE32 lanes were canceled after the known
x64 failure; `CI required` failed, so this run produced no critical-path measurement.

The same exact head successfully ran the pinned RetroArch 1.22.2 `game-av-capture` session. The command was:

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-av" "-DSHOT=$PWD/build/frames/game-av" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DFFMPEG=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffmpeg -DFFPROBE=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffprobe -DVERIFY=tests/retroarch/verify.py -DMODE=game-av-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

The action exited successfully in 33.86 seconds. It recorded 1,500 distinct FFV1/bgr0 320x240 frames and
nonzero PCM s16le stereo at 44,100 Hz with exactly 1,104,609 samples / 4,418,436 bytes. The captured PCM had
exact-count alignment with runner output and SHA-256
`6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`. The job retained only its named summary;
no raw capture artifact was uploaded. Repeat this predicate set on the corrected selected head.

The test-only scan now consumes a sorted CMake-generated path manifest; a host-path-prepended `find` shim
fails the control if the ambiguous command is used again. The measured checker inventory is 4,809 lines. The
updated workload fingerprint is `76b24c47d99c1839011f67f152e7ae24698e959c55b0c809b6dd338158bfa1bf`; the
2,249–3,293-second bounds did not change. Local `policy.quality_metrics` passed 1/1 in 35.81 seconds,
`compat.features.controls` and its preflight passed 2/2 in 0.06 seconds, the exact line budget passed at
4,809/4,809, and the focused review found no findings. The synthetic producer `sh scripts/ci-critical-path.sh`
with 2,501-second pages exited 0 against the refreshed fingerprint and bounds; this is local wiring evidence,
not hosted runtime measurement.

The Windows media build steps took 294 seconds on x64 and 395 seconds on ARM64. Both use distinct native or
ARM64-to-x64 compiler environments; this run did not provide evidence that sharing a generated binary/media
artifact would preserve each host's fixture-generation check. No change was made to that work. GitHub's timing
endpoint returned zero billable milliseconds; no dollar-cost or critical-path claim is made from this failed
run. The workflow was canceled after the known Windows x64 failure; its completed host capture is evidence for
this head only, not final exact-head acceptance.

## Exact-head capture on abac1def; CUE parity failure

- CI: [run 47187398956](https://github.com/szTheory/schwaystation/actions/runs/47187398956)
- macOS ARM64 host job: [job 144543411331](https://github.com/szTheory/schwaystation/actions/runs/47187398956/job/144543411331)
- Command: the `game-av-capture` invocation in this job, run from the repository root:

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-av" "-DSHOT=$PWD/build/frames/game-av" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DFFMPEG=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffmpeg -DFFPROBE=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffprobe -DVERIFY=tests/retroarch/verify.py -DMODE=game-av-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

- Exit status: `0`; host job succeeded. The app captured 1,500 distinct 320x240 FFV1/bgr0 frames and
  nonzero PCM s16le, stereo, 44,100 Hz: 1,104,609 samples / 4,418,436 bytes. PCM exactly matched the runner
  reference, SHA-256 `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`.
- The same run's Windows ARM64 artifact differed only at `fixture playable/playable.cue`. Its hash matched the
  same three-line CUE serialized with CRLF; the LF form is 71 bytes. All other hash entries and the BE32 JUnit
  inventory passed. This hash failure does not invalidate the game-session capture, but the failed required
  aggregate means Plan 05 is not complete.
- The correction canonicalizes CUE line endings immediately after mkpsxiso emits the playable fixture and the
  inventoried fixture control checks the generated file is already canonical. Local producer and control pass;
  hosted Windows ARM64 parity remains pending on the corrected head.

## Exact-head capture on 9f6ea6a; raw CUE hash still differs

- CI: [run 47201143238](https://github.com/szTheory/schwaystation/actions/runs/47201143238)
- RetroArch host job: [macOS ARM64 job 144593180549](https://github.com/szTheory/schwaystation/actions/runs/47201143238/job/144593180549)
- The `game-av-capture` invocation from `tests/retroarch/action.yml`, run from the repository root:

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-av" "-DSHOT=$PWD/build/frames/game-av" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DFFMPEG=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffmpeg -DFFPROBE=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffprobe -DVERIFY=tests/retroarch/verify.py -DMODE=game-av-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

- Exit status: `0`; the host step passed. The capture contained 1,500 distinct FFV1/bgr0 320x240 frames and
  nonzero PCM s16le stereo at 44,100 Hz with 1,104,609 samples / 4,418,436 bytes. PCM matched the runner at
  exact-count alignment, SHA-256 `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`.
- The overall CI run lasted 48m19s and failed only in `hash-equality`. The only differing row was
  `fixture playable/playable.cue`: Windows ARM64 produced the CRLF digest
  `5ba7b96e910be46a720edbbc6a8666807977c07be795c796bba154ed84f1d007`; BE32 and every other lane produced
  the 71-byte LF digest `dce13d866b9358149f4c1ec21987ef5b741979db04388a9fcc91eb7aeb6afe92`. The previous
  CUE control passed despite this raw difference because it inspected text-mode contents. Plan 05 remains
  incomplete until the exact-byte output check and changed-head hash comparison pass.

## Exact-head capture on 01a396b; raw-byte equality restored

- CI: [run 47213079068](https://github.com/szTheory/schwaystation/actions/runs/47213079068)
- RetroArch host: [macOS ARM64 job 144635558472](https://github.com/szTheory/schwaystation/actions/runs/47213079068/job/144635558472)
- `tests/retroarch/action.yml` invoked the capture from the repository root:

```sh
cmake -DRETROARCH=build/RetroArch.app/Contents/MacOS/RetroArch -DCORE=build/libretro/cores/schwaystation_libretro.dylib -DINFO=build/libretro/info/schwaystation_libretro.info -DTEMPLATE=tests/retroarch/test.cfg.in "-DRA_DIR=$PWD/build/ra-game-av" "-DSHOT=$PWD/build/frames/game-av" -DSYSTEM_BIOS=build/ci/openbios/openbios.bin -DCONTENT=build/ci/fixtures/playable/playable.cue -DREFERENCE_PCM=build/ci/retroarch/game-reference.pcm -DFFMPEG=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffmpeg -DFFPROBE=build/ci/phase18-media-tools/encoder/ffmpeg/install/bin/ffprobe -DVERIFY=tests/retroarch/verify.py -DMODE=game-av-capture -DFRAMES=1500 -P tests/retroarch/run_retroarch.cmake
```

- Exit status: `0`. The finalized Matroska capture contained 1,500 distinct FFV1/bgr0 frames at 320x240 and
  nonzero PCM s16le stereo at 44,100 Hz: 1,104,609 samples / 4,418,436 bytes. PCM matched the runner at exact
  sample-count alignment with SHA-256 `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`.
- The same required CI run passed `hash-equality`: all eight generated hash files were identical, including the
  playable CUE from Windows ARM64. Its raw bytes are the canonical 71-byte LF form with SHA-256
  `dce13d866b9358149f4c1ec21987ef5b741979db04388a9fcc91eb7aeb6afe92`.
- `CI required` passed. The workflow's critical-path producer measured 3,026 seconds with fingerprint
  `e0bd71b5c456fd69c38460cf1bc412da101c90d3da08336a8ff7784c17f47290`; comparison was deferred because
  `quality.json` records a different workload fingerprint. The value is inside the existing 2,249–3,293 second
  interval; no bound or fingerprint was changed. GitHub returned zero billable milliseconds, which is not a
  cost estimate.

## Plan 18-06 local mapping implementation

- `LC_ALL=C sort -c tests/fixtures/inventory.txt` — exit 0.
- `python3 -I tests/retroarch/verify.py self-test` — exit 0; existing parser and PCM controls passed.
- `cmake --preset ci` with the matching existing `build/ci/disc-media` directory — exit 0; configure/generate completed in about 0.9 seconds.
- `ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.]parsers|fixtures[.]playable[.]input_mapping)$' --output-on-failure --no-tests=error` — exit 0; 2/2 passed in 0.26 seconds.
- `git diff --check origin/main` — exit 0.
- A local attempt to start the pinned app at `build/phase18-06-local/RetroArch.app/Contents/MacOS/RetroArch --version` exited 134 (SIGABRT in LaunchServices before core startup). The task-owned 519 MiB download/app scratch directory was removed. No RetroArch gameplay or alignment measurement occurred locally.
- No hosted run URL exists for Plan 18-06 yet. Plans 18-07/08 must measure the exact normal-disc input/frame mapping and sample alignment on the pinned hosted macOS runner; no offset value is inferred from this local failure or the direct-content probe.
