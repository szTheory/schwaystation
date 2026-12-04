# Phase 18 playability evidence

## Selected implementation

The reviewed libretro change at 766b2a58d32417a0403b446fe40ccecc99a6d8ab correctly refuses save states when a
disc probe cannot provide the serial required by the settled identity policy. The generated playable disc had
an ISO boot member named PLAY.EXE, so the probe returned no serial and RetroArch could not restore the BSV
checkpoint used by MODE=game.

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

The CI workflow and routing were unchanged from the previous Act dry-run. Act cannot execute the pinned
macOS RetroArch host integration; that required hosted gate remains in place. The local RetroArch app is not a
reliable substitute on this machine because its LaunchServices startup previously aborted before core startup.
The full local workflow completed and no task-owned process or Docker resource remains.

## Previous exact-head attempt and diagnosis

PR #52 head 766b2a58d32417a0403b446fe40ccecc99a6d8ab failed in
[CI run 47254202328](https://github.com/szTheory/schwaystation/actions/runs/47254202328). The canonical schedule
was accepted with 1,499 replay frames, runner frame offset 1 and first Cross frame 520. Its one-frame-shifted
negative control was rejected. RetroArch advanced 1,500 frontend frames, but the captured FFV1/bgr0 video and
PCM s16le streams each contained only two packets. The BSV checkpoint had no usable disc identity because the
old generated ISO still booted PLAY.EXE, which has no recognized serial. The host step failed at the packet
count assertion after 68 seconds; Game B and subsequent prior host predicates were skipped.

Linux x64 and Linux ARM64 completed successfully. macOS ARM64 failed after 9m47s; the remaining native,
Windows, WASM, ASan and BE32 jobs were canceled after about 11m30s. The required aggregator failed and the run
ended after 12m39s. GitHub's timing endpoint returned zero billable milliseconds for every job, which is not a
dollar estimate. The concurrently triggered
[Nightly run 47254202272](https://github.com/szTheory/schwaystation/actions/runs/47254202272) completed in
16m33s; its fuzz job took 16m22s, and its vector and benchmark jobs passed. This PR head also changed libretro
implementation and test code, so the full Nightly route was reasonable. No recurring CI bottleneck is
established by this failure; inspect the new run before changing workflow behavior.

The failed host run uploaded ordinary build archives and hash records only; it did not upload the generated
game capture, replay, PCM, screenshot, BIOS or disc. Its runner was cleaned up by the hosted job.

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
