# Owned-game playability check

The required `build (macos-arm64)` job runs the RetroArch host integration
step: it builds the self-authored `playable` disc in its build tree, then runs
the pinned RetroArch 1.22.2 core on macOS arm64. Both
accepted runs use that generated CUE, the checked OpenBIOS image, full boot,
the same 1,500-callback bound, and [`tests/fixtures/playable.inputs`](../tests/fixtures/playable.inputs).
The host config selects a digital controller on port 1. Each run gets a fresh
RetroArch home, save, replay, screenshot, and recording directory.

## Input and output checks

Each run first records a neutral BSV movie, validates its bounded frame and
joypad records, and rewrites only the validated controller values from the
canonical runner schedule. Input scheduling uses its own measured offset of
two runner frames: movie frame N is checked against the canonical input at
runner frame N+2. The normalized BSV snapshots must match that schedule on
every frame. A one-frame-shifted input schedule must be rejected, and a host
replay shifted by one frame must change the game image around the first Cross
edge. For the current Cross at runner frame 520, the host captures labels 518
and 519: the neutral frame must match runner frame 519, then the Cross frame
must match runner frame 520. These one-based capture labels use a capture
offset of one. The shifted-input control ends at capture label 518 and compares
against that same-tick neutral runner frame.

Each accepted session records lossless FFV1 video and native `pcm_s16le`
stereo audio in Matroska. The gate checks all 1,500 video frames, the 320x240
dimensions, the 44,100 Hz audio format, the exact sample count, nonzero audio,
and two named moving frames. It compares the two sessions' named inputs, RGB
frames, and PCM bytes, then compares the same outputs with the runner using
the same disc, OpenBIOS, region, frame bound, and input file. It keeps two video
domains explicit: one-based edge labels use capture offset one, while
zero-based Matroska frame indices use video index offset two. The selected
indices 600 and 1,200 therefore compare with runner frames 602 and 1,202. The
runner PCM reference executes 1,501 frames because the hosted clock trace showed the
1,500th RetroArch callback ending at the same tick as runner frame 1,501. The
exact-head [PR run](https://github.com/szTheory/schwaystation/actions/runs/47364699451)
proved exact whole-stream PCM equality and both Cross-edge image matches in its
[RetroArch host job](https://github.com/szTheory/schwaystation/actions/runs/47364699451/job/145151513502).
The [Phase 18 evidence record](../.planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-PLAYABILITY-EVIDENCE.md)
lists the measured mappings and hashes. No audio window search, silence
trimming, resampling, or tolerance is used.

The job summary keeps only `game-predicates.txt` and named SHA-256 lines in
`game-results.sha256`. Matroska recordings, raw PCM, BSV movies, screenshots,
and generated disc bytes stay in the job's build storage and are not uploaded.

## Local controls and scope

After `cmake --preset ci`, run the deterministic controls with:

```sh
ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.](parsers|capture_config)|fixtures[.]playable[.].*)$' --output-on-failure --no-tests=error --parallel 2
```

These tests cover BSV parsing and input mapping, result equality, mutations,
wrong offsets and counts, silent/truncated/extra PCM, and malformed images.
They do not replace the pinned hosted RetroArch run, which establishes the
real frame and sample mapping. The evidence applies to this generated
homebrew fixture and pinned host configuration; it makes no retail-title,
commercial-disc, Sony-BIOS, or physical-console compatibility claim.
