# libretro core

The libretro module is `schwaystation_libretro`. Install it in RetroArch's `cores/` directory and install the generated
`schwaystation_libretro.info` in `info/`.

## Content

The core accepts full-path `.exe` and `.psexe` homebrew, plus `.cue`, `.iso`, `.m3u`, `.ecm`, `.ccd`, and supported
`.pbp` disc content. `.chd` is available when the core is built with `SCHWAYSTATION_CHD=ON`. PBP support is limited
to unencrypted, single-data-track PSISO images; encrypted PGD and undocumented variants fail to load. ECM and
CloneCD support is limited to the documented subsets; CloneCD uses a same-stem `.img` and optional `.sub` file.
Archives are not extracted. Cue sheets resolve their track files relative to the cue; M3U entries resolve relative
to the playlist. A raw track file such as `.bin` is opened through its cue sheet. See [disc images](discs.md) for
format limits and unsupported layouts.

Disc content boots through a BIOS in RetroArch's system directory. With the BIOS option set to `none`, the core looks
for `openbios-fast.bin` there. Select `openbios.bin` to use the full checked OpenBIOS ROM; the checked OpenBIOS
artifacts are used by CI and are not included in release packages. The BIOS option can instead name `scph5500.bin`,
`scph5501.bin`, or `scph5502.bin` in the same directory. PS-EXE content uses the built-in stub and does not need a
BIOS. With no content, `none` keeps the built-in test card.

`Boot (reload content)` defaults to `full`, which follows the BIOS shell. `fast` skips the shell only when the selected
content is a supported disc with a valid `SYSTEM.CNF` boot executable and the selected BIOS file is available. A
missing BIOS, non-bootable disc, PS-EXE, or no-content load is refused while `fast` is selected. Reload content to
apply a boot-mode change; selecting `full` keeps the normal BIOS path and the BIOS-free PS-EXE stub route.

## Machine and region

`Machine (reload content)` selects one of the documented boards: `pu7`, `pu8-early`, `pu8-late`, `pu18`, `pu20`,
`pu22`, `pu23`, `pm41`, or `pm41-2`. It defaults to `pu18`, matching the settled v2 GPU and vC2 CD firmware
defaults. `Region (reload content)`
defaults to `auto`. Auto checks the disc serial first, then the disc licence area, then the boot executable's licence
marker; if none is known it uses NTSC-U/C. Conflicting hints are reported through the frontend log. Selecting NTSC-U/C,
NTSC-J, or PAL overrides the inferred region. Machine and region are independent choices, and both take effect when
content is loaded or reloaded. Region selection does not establish title compatibility.

## Timing diagnostics

Each content load writes one contract line to the frontend log, for example:

```
schwaystation: content profile region=ntsc-u source=serial probe=ok board=pu18 fps=59.817 sample_rate=44100 performance_level=8
```

The line names the selected region, the board, the core's exact frame rate and sample rate, and the
performance level the core asks for. The level is advisory: RetroArch records it and does not enforce
it. The fields are stable key=value tokens; no path or disc identity appears in the line.

The core also queries the frontend's throttle state at the end of every delivered frame. When the
frontend supports `RETRO_ENVIRONMENT_GET_THROTTLE_STATE` and the mode changes, the core logs one line:

```
schwaystation: throttle mode=slow-motion rate=30.000
```

The mode token is one of `none`, `frame-stepping`, `fast-forward`, `slow-motion`, `rewinding`,
`vsync`, `unblocked`, or `unknown` for a value the core does not recognize. An unchanged mode logs
nothing, and a frontend that does not answer the query produces no throttle line. A Deck log can
therefore separate a frontend cap or latency feature from a core compute shortfall before any core
change is considered.

## Controller input

Supported controllers, including GunCon and Justifier mappings, are documented in [controllers](controllers.md).
Lightguns require the frontend's `input_state` callback and either `LIGHTGUN` or `POINTER` device-type capability.
`LIGHTGUN` takes precedence when both are advertised; the POINTER fallback uses only X/Y, PRESSED and IS_OFFSCREEN,
so it cannot express forced reload. Libretro does not report support for individual controls, so a neutral zero
cannot distinguish a missing control from a released one. When neither host device type is available, the core
logs the transition when a log interface is available and supplies no valid gun aim.
GunCon and Justifier selections are available only on direct physical ports; multitap sockets do not accept guns.
The Justifier subclass is a single-player controller mapping and does not claim two-player Justifier support.

## Disc changes

M3U playlists expose the libretro extended disk-control interface. Ejecting opens the emulated tray; selecting a
playlist member swaps its TOC while the tray is open; selecting an index at or above the image count removes the disc
and lets the frontend close the empty tray. The core reports each image's path and label and supports adding and
replacing playlist entries.

The frontend owns file access. Keep the cue, its tracks, and any M3U playlist together at stable paths while a game is
loaded.

## GameShark cheats

The core accepts the bounded unconditional `30` byte-write and `80` halfword-write subset through
`retro_cheat_set`; see [the cheat syntax and limits](cheats.md). Accepted entries are replaced atomically, and an
invalid replacement keeps the previous entry and does not touch RAM. Enabled entries apply once after the frame's
options and input are prepared, immediately before core frame execution. Entries run by ascending index and then
text order, so the last overlapping write wins. Disabling an entry stops its future writes without undoing bytes
already written. `retro_cheat_reset` clears all entries; `retro_reset` preserves them. Unload, deinit, and a new
content load clear the configuration. The `.info` advertises this tested cheat subset. The
[compatibility report](compatibility.md) shows which evidence is required to clear the experimental marker.

## Serialized state

`retro_serialize_size` includes a 32-byte host header, the fixed 16,656-byte canonical cheat table, and the
existing core state. The size is independent of the configured cheat entries. Envelope version 1 starts with
`SCHL`, followed by little-endian version, header size, total size, core-state size, cheat-table size, and a
CRC-32/ISO-HDLC checksum. Header bytes 24–31 are reserved and must be zero. The checksum covers the complete
envelope with its own four-byte field treated as zero; it detects accidental corruption and is not an
authentication mechanism.

The payload contains the `SCHT` version 1 cheat table followed by the unchanged core-state bytes. Loading
requires the exact total and component lengths, valid reserved fields, a matching checksum, and a fully valid
cheat table before the core state is considered. The host replaces its current cheat configuration only after
the core accepts its state, so a rejected envelope leaves both states unchanged. Older raw core-state buffers and
unknown envelope versions are rejected.

The generated `.info` sets `savestate = "true"` and `savestate_features = "deterministic"`, gated by the registered
`libretro.cheats.state`, `libretro.state.deterministic` and `libretro.state.no_alloc` tests. The envelope is a
deterministic function of the core body plus the 32-byte host header and the 16,656-byte canonical cheat table.
RetroArch derives run-ahead and netplay capability from the value, but this phase proves serialization determinism,
not a netplay session.

## Rewind and run-ahead

RetroArch exposes both rewind and run-ahead from the `.info` `savestate_features = "deterministic"` claim.
Run-ahead is proven on the real host by the gating `tests/retroarch/` check, which compares an enabled capture
with the runner's next frame and a disabled control with the current frame. That check proves correctness and
determinism; the measured save plus load cost of about 52 ms per presented frame makes run-ahead a
low-frame-rate option on this producer, not a 60 fps feature.

Rewind consumes the same state walk, envelope and measured save/load cost, and is supported by the
`libretro.state.cost` p50 values and the 3,774,446-byte envelope. Rewind needs a `rewind_buffer_size` of at
least eight states. Each state is the 3,774,446-byte envelope, so the buffer must hold at least about 30.2 MB
(roughly 40 MiB for headroom); the 20 MiB default holds about five envelopes, fewer than eight, so at defaults
rewind reaches back only a handful of frames.

A bounded local Network Command Interface probe paused the frontend, sent `REWIND`, and read the guest frame
counter at `0x80011004` from counter A `57` to counter B `56`, an earlier core state. The run
`python3 -I build/ra-rewind/rewind-probe.py` recorded exit 0 on `macOS-26.6.2-arm64-arm-64bit-Mach-O` at
`2026-12-14T09:50:59Z`. There is no hosted rewind gate, so the gating run-ahead check and the in-process
save/load tests carry the recurring claim. The deterministic metadata value also derives netplay capability,
but only serialization determinism is proven and no netplay session is tested.

## Measured save and load cost

The ordinary envelope is 3,774,446 bytes: a 32-byte host header, the 16,656-byte canonical cheat table and the
3,757,758-byte core body. Re-measure when the state format, behaviour revision or envelope changes. On 2026-12-14,
a Release `build/ci` build on macOS 26.6.2 arm64 (Apple M5 Pro) measured a warm p50 over 100 frames of
`serialize_us=26168` and `unserialize_us=26506` through `retro_serialize` and `retro_unserialize`. The recorded run
exited 0 from `build/ci/tests/schwaystation-test-libretro-host build/ci/libretro/schwaystation_libretro.dylib
state-cost` and also printed `serialize_size=3774446`. Both p50 values exceed the 16.6 ms NTSC frame budget, so a
save or a load costs more than one frame of host work; the producer is a documented measurement, not a CI timing
gate. `state.bytes` (3,757,758) is the only CI-enforced half of this claim, and the cards-included size
(+262,152 bytes) is not folded into the ordinary-state figure.
