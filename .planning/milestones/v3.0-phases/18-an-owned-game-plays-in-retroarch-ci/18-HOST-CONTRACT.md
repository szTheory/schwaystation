# Phase 18 host assertion and harness contract

This inventory captures the existing pinned RetroArch job before Phase 18 adds
the authored game session. These predicates remain obligations through Phase 08;
the new synthetic parser test does not replace a real-host run. The job uses
RetroArch 1.22.2 on macOS arm64, an isolated configuration and save tree, no
audio device, synchronous replay startup, and build-local core, runner, guest,
BIOS and disc inputs.

## Existing host assertions

| Check | Required inputs and assertions |
|---|---|
| No-content screenshot | Run the core for five frames. Compare its capture pixel-for-pixel with the runner at 320x240. The pixel mutation at (7,3) and the 319x240 dimension control must both be rejected with their specific diagnostics. |
| Both memory cards | Start with no preseeded cards. Two separate 120-frame runs persist both cards in the same isolated save directory. Each image is exactly 131,072 bytes; the byte at offset 128 advances from `01`,`02` after the first guest run to `02`,`03` after the second. Both runs must write their screenshots. |
| Pad record and replay | Keep the host `system/` directory empty and select digital analog mode. Record 60 frames of `pad_counter.exe`, validate the bounded BSV v2 header, checkpoint and all 59 records, then make a replay copy that changes only the final port-0 Cross value. Replay limits 59 and 60 capture guest frames 59 and 60. Each 256x240 image matches the direct-content runner image for that guest frame, and the host images differ. |
| Tone video | Boot `spu_tone.exe` through the stub with an empty host `system/` directory. Captures at guest frames 59 and 60 each match their 256x240 runner image. This checks video only. |
| Fast-boot disc | Supply the checked fast OpenBIOS and generated `disc_boot.cue`, capture at frame 900, and compare every 16x16 pixel against the runner using the same fast BIOS and disc. This remains separate from the new full normal-OpenBIOS runner tracer. |
| Parser bounds and controls | The bounded BMP reader retains its file, header, dimensions, offsets, masks, pixel-format, stride and pixel-data checks. Pixel and dimension mutations must fail with the expected coordinate/size reason; distinct-frame comparison requires equal geometry and unequal pixels. The strict BSV parser retains its size, signature/version, state/header, codec, checkpoint, exact-record-count, record-header, back-reference, joypad-field, unique-ID, zero-value, complete-event-set, Cross-release and single-byte-edit predicates. |

## Current harness interfaces

`run_retroarch.cmake` requires `RETROARCH`, `CORE`, `INFO`, `TEMPLATE`,
`RA_DIR`, `FRAMES` and `SHOT`. Optional inputs are `CONTENT`, `SYSTEM_BIOS`,
`PROBE_CONTENT`, `MODE` (`cards` selects the two-card path) and `VERIFY` (the
Python parser path used by record/replay). It creates the isolated RetroArch
directories, copies the core info and optional BIOS, configures digital pad
mode for direct-content probes, bounds each frontend run to 50 seconds, stores
an 8,192-character log, and requires exit status zero plus the expected image.

`verify.py` commands are `compare EXPECTED ACTUAL WIDTH HEIGHT`,
`pixel-control BMP X Y`, `dimension-control BMP WIDTH HEIGHT`,
`distinct LEFT RIGHT`, `patch SOURCE DESTINATION`, and the new `self-test`.
The self-test builds a temporary synthetic BSV header and checks malformed
signature/version, state/header, codec/checkpoint lengths, file bounds and
missing record data against their expected rejection reason. Its temporary
directory is automatically removed. The full record, back-reference, joypad
and one-byte Cross edit checks remain in the real-host record/replay path. The
prior BMP equality and negative controls remain in the real-host job and retain
their command interface.

## Phase handoff names

The plan audit reserves these exact registrations: CTests
`fixtures.disc.normal_boot`, `fixtures.retroarch.parsers`,
`fixtures.playable.direct`, `fixtures.playable.controls`,
`fixtures.playable.disc`, `fixtures.playable.repeat`,
`fixtures.playable.input_mapping` and `fixtures.playable.output_controls`;
fixture script cases `disc_normal_boot`, `playable_direct`,
`playable_controls`, `playable_disc` and `playable_repeat`; Python CLI modes
`self-test`, `capture-audio`, `schedule-bsv`, `normalize-bsv` and
`game-results`; and CMake modes `game-capture` and `game`.

Counted Python additions are `pcm_capture`, conditionally `pinned_pcm_capture`
after measured exact-layout evidence, `schedule_bsv`, `normalize_bsv` and
`game_results`. The dedicated guest labels are `playable_entry`,
`playable_frame`, `playable_poll`, `playable_draw`, `playable_sound` and
`playable_mailbox`. Plan 01 establishes the tracer and preservation contract;
it does not complete PLAY-01 or PLAY-02.
