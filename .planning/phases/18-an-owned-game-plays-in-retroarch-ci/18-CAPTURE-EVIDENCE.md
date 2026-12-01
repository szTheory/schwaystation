# Phase 18 Plan 05: RetroArch capture evidence

## Status

**Incomplete.** The first pinned-app run did not load the game, so it produced no accepted audio or video capture.
Plan 05 remains open until a corrected changed-head run validates actual game-session PCM and the required
unified video/audio route.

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

## Next corrected changed-head attempt

Pending. Record the exact head, run URL, exit status, finalization and decoder predicates, PCM sample count/hash,
decoded frame indices, CI critical path and Actions duration here after the next hosted run. Plan 05 remains
incomplete until the pinned app proves both actual game-session audio capture and the unified A/V route.
