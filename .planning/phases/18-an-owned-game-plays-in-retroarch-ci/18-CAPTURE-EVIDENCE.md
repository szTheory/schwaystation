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
- Pass the selected Windows configure shell to GNU Make as the command-line `SHELL` variable so it takes
  precedence during FFmpeg's configure/build/install steps.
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

## Corrected changed-head attempt

Pending. Record the exact head, run URL, exit status, finalization and decoder predicates, PCM sample count/hash,
decoded frame indices, CI critical path and Actions duration here after the next hosted run. Plan 05 remains
incomplete until the pinned app proves both actual game-session audio capture and the unified A/V route.
