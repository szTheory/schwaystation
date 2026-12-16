# schwaystation-run

`schwaystation-run` is the headless runner. It runs the emulator for a fixed number of frames with no window,
sound device or input device. It can print a frame hash, write a PNG and report frame times. Scripts and CI use it
to check that a build produces the expected picture or native audio stream. It can run a PS-EXE file and print the
text the program writes, and it can say what a PS-EXE file is without running it.

The runner loads CUE/BIN, ISO, M3U, the supported unencrypted PBP subset, direct ECM images and CloneCD `.ccd`
images through the shared host provider. CUE sheets may name supported `.ecm` track files; a `.ccd` uses its
same-stem `.img` and optional `.sub` companions. A run without `--bios`, `--disc` or `--exe` shows the built-in
test card, described in
[embedding.md](embedding.md#the-test-card). `--probe` reads one PS-EXE or disc image and runs nothing.

## Synopsis

```text
schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --frames N [--inputs FILE] [--import-bk2 FILE] [--import-pjm FILE] [--record-movie FILE] [--replay-movie FILE] [--save-dir DIR] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--hash-state] [--png N:FILE] [--state-at-frame N:FILE] [--load-state FILE] [--input-display]
schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bench N [--inputs FILE] [--import-bk2 FILE] [--import-pjm FILE] [--save-dir DIR] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--hash-state] [--png N:FILE] [--state-at-frame N:FILE]
schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE [--frames N | --bench N] [--tty] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-state]
schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE --disc FILE [--boot full|fast] [--frames N | --bench N] [--tty]
                  [--patch FILE [--patch-source-sha256 HEX]]
                  [--stop-on mailbox] [--inputs FILE] [--import-bk2 FILE] [--import-pjm FILE] [--cheat CODE ...] [--hash] [--hash-audio]
                  [--trace first-fault|iohist|iohist-cumulative] (BIOS-disc requires --frames N, not --bench)
schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --exe FILE [--frames N] [--tty] [--stop-on mailbox]
                  [--trace first-fault] [--no-stop-on-fault] [--inputs FILE] [--import-bk2 FILE] [--import-pjm FILE] [--save-dir DIR]
                  [--memcard-names basename|serial] [--serial SERIAL] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--hash-state] [--input-display]
schwaystation-run --probe FILE [--metadata-ledger CSV --metadata-dat DAT]
schwaystation-run --help | --version
```

## Options

| Option | Meaning |
|---|---|
| `--frames N` | Run N frames, N from 1 to 1000000. Give either `--frames` or `--bench`, once. |
| `--bench N` | Run N frames, time each one and print the [bench report](#bench-report). N is from 1 to 1000000. |
| `--bios FILE` | Load an exactly 524288-byte BIOS image, report its digest identity, then run it. Without `--frames` or `--bench` the run is 600 frames. Give it once. See [BIOS images](#bios-images). |
| `--disc FILE` | Attach a supported CUE, ISO, M3U, unencrypted PBP, ECM or CloneCD image to a BIOS run. A `.cue` names BINARY or ECM track files; `.ccd` uses its same-stem `.img` and optional `.sub`; an `.m3u` selects initial disc 0. Needs `--bios`. Give it once. |
| `--patch FILE` | Validate and apply one PPF1, PPF2, PPF3 or BPS patch to the supported raw CUE source before emulation. Needs `--disc`; unavailable with `--bench` and `--probe`. See [patches](patches.md). |
| `--patch-source-sha256 HEX` | Bind PPF to the whole source file's SHA-256 using 64 hexadecimal digits. Required for PPF; optional for BPS, which has its own CRC checks. Give it once with `--patch`. |
| `--boot MODE` | Choose `full` (the default) or `fast` for a BIOS-backed disc run. Fast requires a valid boot executable found through the disc's ISO9660 boot metadata. Give it once. |
| `--exe FILE` | Load the PS-EXE file and run it. Without `--frames` or `--bench` the run is 600 frames; a count given with either option wins. Give it once. See [Running a PS-EXE](#running-a-ps-exe). |
| `--tty` | Print guest text as [`tty` lines](#tty) and let it end the run through the [exit port](#exit-port). Needs `--exe` or `--bios`. |
| `--stop-on mailbox` | End the run when the program's [mailbox](#mailbox) reports done or fault; a run that reaches the frame cap with neither is a [hang](#mailbox). Needs `--exe` or `--disc`. Give it once. |
| `--trace first-fault` | For an EXE, print the last 4096 trace records after a fault or mailbox hang. For a BIOS-disc run, requires explicit `--frames N` (not `--bench`) and prints the bounded trace tail at that cap. Early mailbox completion or another early stop emits no cap tail. Give it once. Raw traces can contain BIOS or game instructions and guest addresses; keep commercial runs and their raw traces local. |
| `--trace iohist` | For a frame-bounded BIOS-disc run, print a device-register histogram of the trace ring instead of the record tail: one count line per distinct (device, address) pair, then a records trailer. Give it once; it needs `--bios`, `--disc` and explicit `--frames N`, and is refused with `--exe`, `--bench` or `--trace first-fault`. See [the histogram](#device-register-histogram). |
| `--trace iohist-cumulative` | For a frame-bounded BIOS-disc run, drain the ring once per frame into a whole-run device-register histogram plus a bounded GPU register-value table. The records trailer is the whole-run total and is not capped at 4096. Give it once; it needs `--bios`, `--disc` and explicit `--frames N`, and is refused with `--exe`, `--bench` or another `--trace` mode. See [the whole-run histogram](#whole-run-cumulative-histogram). |
| `--no-stop-on-fault` | Keep running after the program's first fault instead of stopping at it. Needs `--exe`. |
| `--hash` | After the last frame, print the SHA-256 of its picture. |
| `--hash-audio` | Print the SHA-256 of the native 44.1 kHz stereo PCM stream through the last frame that ran. |
| `--hash-vram` | After the last frame, print the SHA-256 of all VRAM words as row-major little-endian RGB555 with bit 15 cleared. |
| `--hash-state` | After the last frame, print the SHA-256 of the saved [machine state](#frame-hash). Unavailable with `--disc`. |
| `--inputs FILE` | Parse and apply bounded controller and disc controls at frame boundaries, then report lag frames. Give it once. See [Input scripts](#input-scripts). |
| `--import-bk2 FILE` | Import a BizHawk BK2 movie as the run's input schedule: one source record is applied before each frame latch, and lag frames are reported. The schedule may be persisted with `--record-movie`. Refused with `--inputs`, `--import-pjm` and `--replay-movie`. Give it once. See [Importing BK2 and PJM](#importing-bk2-and-pjm). |
| `--import-pjm FILE` | Import a PSXjin PJM movie as the run's input schedule: one source record is applied before each frame latch, and lag frames are reported. The schedule may be persisted with `--record-movie`. Refused with `--inputs`, `--import-bk2` and `--replay-movie`. Give it once. See [Importing BK2 and PJM](#importing-bk2-and-pjm). |
| `--record-movie FILE` | Record this run's consumed input, identities and hashes as one version-1 movie and write it atomically. Optional with `--inputs` or an import; an idle run is valid. Refused with `--cheat`, `--load-state` and `--patch`. Give it once. See [Movies](#movies). |
| `--replay-movie FILE` | Replay a recorded movie as the only input source. Refused with `--inputs`, an import, `--bench`, `--load-state`, `--patch`, `--cheat`, `--boot` and `--stop-on`. The content, BIOS or disc must match the recorded identity. `--frames` is optional: absent replays the movie's own length, a smaller value replays a prefix, and a larger value is a usage error. Give it once. See [Movies](#movies). |
| `--input-display` | With a movie option or an import, print a baseline `input` line at the first frame and then one line per change to the effective controller, lid or disc state. |
| `--save-dir DIR` | Load and save all eight card sockets under DIR. The directory must exist; missing card files start as formatted blank cards. Give it once. See [Memory cards](#runner-memory-cards). |
| `--multitap-port1 MODE` | Enable or disable the four-device multitap on physical controller port 1. MODE is `enabled` or `disabled`; both ports default to `disabled`. The selection is applied at every frame latch. Give it once. |
| `--multitap-port2 MODE` | Enable or disable the four-device multitap on physical controller port 2. MODE is `enabled` or `disabled`; both ports default to `disabled`. The selection is applied at every frame latch. Give it once. |
| `--memcard-names MODE` | Use `basename` (default) or opt into `serial` naming to select the basename used for all eight card socket paths. Serial naming resolves the title serial from an executable or the first disc member. Give it once. |
| `--serial SERIAL` | Keep this literal, validated card basename with `--memcard-names serial`. It overrides serial extraction and content hashing. |
| `--cheat CODE` | Add one enabled GameShark entry. Repeat up to 32 times; entries run in command-line order at the start of each frame. Invalid or unsupported text rejects the invocation before the run starts. See [GameShark cheats](cheats.md). |
| `--png N:FILE` | After frame N, write its picture to FILE as a PNG. N is from 1 to the frame count. Give it once. |
| `--state-at-frame N:FILE` | After frame N completes, write one ordinary [save state](#saving-and-continuing-a-session) to FILE. Needs `--save-dir`; mutually exclusive with `--load-state`. Give it once. |
| `--load-state FILE` | Load one ordinary save state before frame 1 and continue after the frame it holds. Needs an explicit `--frames N` and `--save-dir`; refused with `--bench`, `--probe` or `--state-at-frame`. Give it once. |
| `--probe FILE` | Print PS-EXE or disc metadata as `key=value` lines, and exit. See [Probe](#probe). Give it once. |
| `--metadata-ledger CSV` and `--metadata-dat DAT` | Supply both bounded lookup files to `--probe`; identity is shown only after an exact DAT and passing-ledger match. |
| `--library-inventory DAT` | Count DAT game occurrences and print the aggregate inventory. An inventory is not playability evidence. Cannot be combined with other modes. |
| `--library-inventory-output FILE` | Write a private per-occurrence report with `--library-inventory`. |
| `--library-evidence FILE` | Attach exact-occurrence evidence to the `--library-inventory` report. |
| `--machine BOARD` | Select `pu7`, `pu8-early`, `pu8-late`, `pu18`, `pu20`, `pu22`, `pu23`, `pm41` or `pm41-2`, independently of region and title serial. Without this option the core's PU-18 default applies. |
| `--region NAME` | `auto` (the default), `ntsc-u`, `ntsc-j` or `pal`: the console's region and its video timing. |
| `--help` | Print the usage text and the exit statuses. Give it alone. |
| `--version` | Print the version and the Git revision the build was configured from. Give it alone. |

Options may come in any order, except `--probe`, which takes no other option except the `--metadata-ledger` and
`--metadata-dat` pair. Anything else on the command line is
a usage error and nothing runs; that includes a file name that does not follow `--bios`, `--disc`, `--exe` or `--probe`,
`--bios`, `--disc`, `--exe` or `--patch` twice, either patch option without its required companion, `--patch` without `--disc`, `--patch` with `--bench` or `--probe`, `--hash-audio` twice, `--bios` together with `--exe`, `--disc` without `--bios`, `--boot` without both `--bios` and `--disc`, `--exe` with `--probe`, `--tty` without `--exe` or
`--bios`, `--stop-on` without `--exe` or `--disc`, `--trace` without `--exe` or an explicitly frame-bounded BIOS-disc run, `--no-stop-on-fault` without `--exe`, `--stop-on` with anything but `mailbox`,
`--trace` with anything but `first-fault`, `iohist` or `iohist-cumulative`, `--hash-state` with `--disc`, `--serial` without serial naming, serial naming
without `--save-dir`, or serial naming without either a standalone `--exe` or a literal `--serial`, a state option without
`--save-dir`, both state options together, `--load-state` without an explicit `--frames` or with `--bench`, a state frame
above `--frames`, `--inputs`, `--import-bk2` or `--import-pjm` twice, more than one input source among
`--inputs`, `--import-bk2`, `--import-pjm` and `--replay-movie`, `--record-movie` or `--replay-movie` twice,
`--record-movie` and `--replay-movie` together, `--replay-movie` with `--inputs` or an import, `--bench`,
`--load-state`, `--patch`, `--cheat`, `--boot` or
`--stop-on`, an explicit
`--machine`, `--region` or multitap setting that disagrees with the movie's recorded profile, a `--frames` above
the movie's own count, and any option this release does not have.

With `--region auto`, the runner uses a recognized disc serial first, then the disc's sector-4 licence text, then the
PS-EXE marker. If those hints disagree, it prints their values and the selected region to standard error; the serial
wins among automatic hints. When no hint is available, auto keeps the NTSC-U default. An explicit `--region` value
overrides the hints while disagreement diagnostics remain visible. The console board, video region and title serial
are separate values: changing `--machine` does not change region selection or content identity.

Each `--cheat` option is parsed before the instance runs. At every requested frame boundary, its normalized writes
are applied in option order before emulation begins. Overlapping writes therefore use last-write-wins behavior. The
bounded syntax, widths, address range and write limits are described in [GameShark cheats](cheats.md).

## BIOS images

`--bios FILE` accepts exactly 524288 bytes. A missing, unreadable, short or overlong file exits 1 before a frame runs.
The runner copies the image into the emulator instance before reset, then prints its identity:

```text
bios flags=loaded,recognized status=recognized region=ntsc-u sha256=<64 lowercase hex digits>
```

Unknown exact-size images print `flags=loaded status=unknown region=unknown`; they remain loadable. Recognition and
region come from the BIOS digest table, never from the filename. The SHA-256 identifies the exact bytes supplied.
The repository does not include BIOS files. For example, a user can pass a BIOS file they already have:

```sh
schwaystation-run --bios ./bios.bin --frames 600 --tty
```

The checked OpenBIOS shell used by CI is an unknown image, so the runner reports the same unknown flags. The host
chooses the image with `--bios`, board with `--machine`, and region with `--region`; the portable shell check also boots the
same checked image with the NTSC-J and PAL selectors. To inspect its 240th NTSC-U frame, use:

```sh
schwaystation-run --region ntsc-u --bios ./openbios.bin --frames 240 --hash --png 240:openbios-shell.png
```

That public development image is a one-day CI handoff, not part of a runner, library or libretro package. A matching
digest identifies the supplied bytes independently of the path used to name them.

Without `--frames` or `--bench`, the runner allows 600 frames for BIOS startup. `--tty` enables the debug ports and
prints text or a nonzero exit-port result. `--stop-on mailbox` works with PS-EXE and disc runs. `--trace first-fault`
can capture the EXE fault path or a bounded BIOS-disc run; it requires `--exe` or `--bios`, `--disc` and explicit
`--frames N`. A completed mailbox run and other early stops do not emit a frame-cap tail. BIOS-disc trace records
can contain commercial firmware/game instructions and guest addresses, so keep raw output local. The separate
`--exe FILE` path continues to run without a BIOS file, using the core's stub kernel.

## Running a disc

Pass both a BIOS and supported image. The runner keeps the shared host provider open while the core may request
sectors, then closes it after destroying the instance. It never extracts or side-loads the disc's boot executable:

```sh
schwaystation-run --bios ./openbios.bin --disc ./game.cue --frames 900 --stop-on mailbox --hash
```

To run a supported patch, pass one patch file with the disc. PPF needs the SHA-256 of the complete raw source file;
BPS uses its source, target and patch CRCs and accepts the SHA-256 option as an additional source check:

```sh
schwaystation-run --bios ./openbios.bin --disc ./game.cue --patch ./game.ppf \
  --patch-source-sha256 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef --frames 900
```

The runner validates the disc mapping, patch and applicable source checks before creating the emulator instance or
running frames. It prints the patch format and checks performed without printing either input path. A rejected patch
exits before frame output or PNG creation, and the source image remains unchanged. The patch provider and the core's
existing sector callback share the overlay; patch parsing and transformation stay in the host. See
[the supported patch formats and limits](patches.md).

The BIOS-backed disc path defaults to `--boot full`; spelling `--boot full` produces the same ordinary firmware
startup. `--boot fast` opts into the core's initialized shell handoff only after the runner has loaded the supplied
BIOS, attached the disc, and verified a bounded boot executable named by the disc's ISO9660 boot metadata. Missing
BIOS/disc arguments and discs without a valid boot executable are refused before the core instance runs. This skips
only the post-initialization shell step; it does not replace BIOS initialization or add firmware services.

The standalone `--exe FILE` path remains BIOS-free and uses the core's stub kernel. `--boot` is accepted only for
BIOS-backed disc runs.

`.cue` sheets may reference supported BINARY files. `.iso` images use cooked 2048-byte sectors. An `.m3u` playlist
starts at entry 0. PBP accepts only the unencrypted, single-disc PSISO layout with one MODE2 data track described in
[disc images](discs.md#pbp-subset); opening it validates all compressed blocks before guest execution. PGD, multiple
discs, audio or extra tracks, unknown markers and unknown TOC layouts are unsupported. `.chd` when CHD is disabled,
`.ecm`, `.ccd` and unsupported PBP layouts return status 77 with the format named; malformed supported media and
missing or invalid BIOS files return status 1. The focused runner and provider checks are documented in
[media testing](media-testing.md#pbp-provider):

```sh
ctest --preset ci --no-tests=error -R '^runner[.]disc[.]pbp$|^disc[.]image[.]pbp_parity$' --output-on-failure
```

## Input scripts

`--inputs FILE` accepts ASCII text of at most 64 MiB and 1,000,000 records. Blank lines and `#` comments are
allowed. Records may appear in any order; the runner applies them by frame and preserves source-line order within a
frame. Each one-based controller record gives a complete snapshot for both ports:

```text
FRAME p1=DEVICE:BUTTONS:LX,LY,RX,RY p2=DEVICE:BUTTONS:LX,LY,RX,RY
```

Use `.` for a disconnected port. For a connected pad with no pressed buttons, use `DEVICE:.:LX,LY,RX,RY`.
`DEVICE` is `digital` or `dualshock`. Button symbols may be combined in any order: `U`, `D`, `L`, `R` are the
directions; `S` is Start and `s` is Select; `T`, `O`, `X`, `Q` are Triangle, Circle, Cross and Square; `1`, `2`,
`3`, `4` are L1, R1, L2 and R2;
`<` and `>` are L3 and R3. `M` holds the DualShock analog-mode button. Repeating a symbol is invalid. Axis values
are decimal 0–255 in left-X, left-Y, right-X, right-Y order; 128 is the centre. A connected pad with no pressed
buttons still includes its four axis values.

For example, a Cross press on port 1 at frame 60, released at frame 61, is:

```text
60 p1=dualshock:X:128,128,128,128 p2=.
61 p1=dualshock:.:128,128,128,128 p2=.
```

With `--disc`, a script can also control the lid and select an m3u entry. Disc indices start at 0. Open the lid
before selecting another image, then close it explicitly:

```text
300 p1=digital:X:128,128,128,128 p2=.
300 lid=open
300 disc=1
300 lid=closed
```

The complete script, including playlist indices and lid ordering, is validated before the core instance is created.
In particular, a closed-lid swap is rejected before any frame runs.

A snapshot remains active until a later controller record changes it. Repeated identical controller records for one
frame are accepted; conflicting controller records for that frame are rejected. Frames must be from 1 to 1,000,000 and
may exceed the run's
`--frames` cap; later records are validated but not applied. The runner validates the whole file before it creates
the core instance or runs a frame. A malformed record exits 2 with a bounded line-numbered error; an unreadable
file or memory failure exits 1. The test-card frame hash remains unchanged by input, while `--hash-state` includes
the latched controller state.

With `--inputs`, the runner also prints `lag frames=N`. The count sums the core's per-frame result: a frame is lagged
when the guest completes no controller poll through SIO0. Mailbox checks and other `schway_peek` reads are read-only
and never count as a poll or clear one. The pad-counter fixture polls on alternating frames, then checks its mailbox
after every frame; the 300-frame run reports 150 lagged frames.

## Movies

`--record-movie FILE` writes one versioned text movie of the run just performed, and `--replay-movie FILE`
replays it under the same identity and refuses a divergence. A movie is plain ASCII of at most 64 MiB: a mandatory
header, a `---` separator, the input body, the lag markers and one hash trailer. It starts at power-on, not from a
save state, and it carries its own input schedule and final hashes, so a saved movie outlives the build that wrote
it. The format is a one-way contract: a reader accepts only the keys below, and adding one needs a new
`schway-movie <n>` version line. Version 1 is still being defined until the first published release; from that
release on, the key set is closed and any addition takes a new version line.

The header keys are mandatory, one per line, and the writer emits them in this order:

```text
schway-movie 1
core behaviour=<n> state-format=<n>
library <major>.<minor>.<patch>
profile board=<name> region=<name> flags=<hex> disc-flags=<hex>
frames <n> stop=<reason>
bios sha256=<hex>|none
content sha256=<hex>|none
disc count=<n>
disc <index> sha256=<hex>
lag total=<n>
multitap port1=<0|1> port2=<0|1>
```

`core` names the behaviour revision and state format the run used, and a replay must match both. The `library` line
and the `stop=` token are informational and are never compared. `profile` is the resolved profile after automatic
region selection and a fast boot, not the command-line defaults: `board` is the machine name, `region` a video
region, and `flags` and `disc-flags` the profile's mask values. `bios` is the SHA-256 of the loaded BIOS or `none`.
`content` is the SHA-256 of the standalone `--exe` file's bytes, or `none` for a BIOS or disc run; a replay
compares it before any frame, so a different executable is refused even when the replay is a prefix.
`disc count` is the playlist length, followed by one `disc <index> sha256=<hex>` line per member in index order.
`lag total` is the number of lag markers in the body. `multitap` records the effective port settings, `1` for
enabled and `0` for disabled; it is mandatory because the tap is applied to every frame's snapshot and is part of
the saved state, so a replay without it would take a different state path.

After the `---` separator the body holds records in the same grammar as [Input scripts](#input-scripts):
`FRAME p1=... p2=...`, plus `lid=` and `disc=`. A frame with no record holds the previous snapshot, so the body is
a delta and a long run stays small. Nothing is synthesised from an idle run: a run that consumed no input writes an
empty body. The body records the events the run actually applied, then one `lag <frame>` marker per lagged frame in
increasing order:

```text
---
60 p1=dualshock:X:128,128,128,128 p2=.
61 p1=dualshock:.:128,128,128,128 p2=.
lag 62
hash frame=<hex> audio=<hex> state=<hex>
```

The trailer is a single `hash frame=<hex> audio=<hex>[ state=<hex>]` line. `frame` and `audio` are the SHA-256 of
the last frame and the whole native PCM stream, and `state` is the state hash; `state=` is absent for a disc movie,
where the runner already refuses `--hash-state`. There is no per-frame hash chain: a replay recomputes the same
digests and compares them with the trailer at the end.

The reader is strict and refuses with exit status 9, naming the line and expected against found: a bad or unknown
version, a missing, unknown or duplicated key, an unknown record keyword, a frame that decreases or exceeds
`frames`, two conflicting input records for one frame, a duplicate or out-of-range `lag` marker, any non-ASCII
byte, a carriage return without a line feed, and any byte after the trailer. Only blank lines and `#` comments are
ignored. An unreadable file or a memory failure exits 1.

A recording writes the file atomically: a sibling temporary is written, flushed, forced to storage and renamed over
the destination, so a signal never leaves a partial movie. SIGINT or SIGTERM finalises a recording between whole
frames on the same signal that stops the run. A write failure exits 1 only while the run status is still 0.

A recorded or replayed session that completes prints one summary line after the run. A run refused before its
first frame, or one that ends in a fault or hang, prints no summary:

```text
movie frames=<n> time=HH:MM:SS.mmm lag=<n>
```

`--input-display` prints a baseline at the first frame and then one line only when the effective controller, lid or
disc state changes:

```text
input frame=<n> time=HH:MM:SS.mmm p1=<glyphs> p2=<glyphs> lag=<0|1>
```

`p1` and `p2` use the input-script glyph order and the left-X, left-Y, right-X, right-Y axis order, and `lid=` and
`disc=` appear on the frame that changed them. The summary's `time` is the end of the last frame and the display's
`time` is the start of that frame. Both are integer emulated time from the core's own frame-rate rational,
truncated once to microseconds and split with integer division, never a nominal broadcast rate and never a host
clock.

Card naming is not recorded. A different card set is not an identity mismatch; it surfaces as a final-hash
mismatch instead. A replay refuses a movie it cannot reproduce before any frame executes; the option rows and the
usage errors below name each refusal.

## Importing BK2 and PJM

`--import-bk2 FILE` and `--import-pjm FILE` read a movie recorded by another emulator and use its input
schedule for this run. An import is an input source, not a second executor: the ordinary frame loop applies
the translated schedule before each frame latch, counts lag frames and produces the same frame, audio and
state hashes as `--inputs`. The movie's own content, BIOS and disc identity are not imported; the run's
identity comes from the `--exe`, `--bios` and `--disc` options, exactly as for a native run. The source's lag
log is not imported either: an imported run's `lag` markers come from our recorder, because lag describes the
emulator that recorded it and not ours.

Both source formats log one input record per vblank, so records map one to one by index: source record *i*
is applied before our frame *i+1*, just as an input-script snapshot is. There is no timestamp arithmetic.
`--frames` is required exactly as for `--inputs`; records past it are validated but not applied. An import
with `--record-movie` writes the applied schedule as the published `schway-movie 1` format, and
`--replay-movie` then proves the sync by reaching the same frame, audio and state hashes.

The reader validates the whole file and converts it before the core instance exists. A refused movie exits
with status 9 and runs no frame; an unreadable file or an out-of-memory failure exits 1; a conflicting
command line exits 2. The limits are a 64 MiB movie file, a 64 MiB BK2 Input Log, a 64 KiB BK2 header and
1,000,000 records. Both importers also refuse a movie that starts from a savestate with the message
`the movie starts from a savestate and cannot be imported`.

### BK2 movies

A BK2 is a zip archive. Entries may be stored or DEFLATE-compressed (methods 0 and 8); ZIP64, encryption and
any other compression method are refused by name. Entries are matched by the basename after the last `/`, so a
Unix host's `BizState/Header.txt` is the same entry as a Windows host's top-level `Header.txt`. The archive
must contain `Header.txt` and `Input Log.txt`.

`Header.txt` is UTF-8 `Key Value` lines. A `Platform` line must be present and must name a PlayStation
platform; a present `StartsFromSavestate true` line, or any `Core.bin`, `Core.bin.zst` or `CoreText.txt`
entry, refuses the movie as savestate-anchored before its frames are read. Other header keys are ignored
because the run's identity comes from the command line.

`Input Log.txt` wraps its records in `[Input]` and `[/Input]`. The `LogKey:` line is a list of groups, each
introduced by `#`. The groups are the console, port 1 and port 2, in that order. Within a group, control names
are separated by `|`; a name may itself contain a comma, as `Left Stick, Button` does. A frame line starts
with `|` and carries one `|` after each group's values. A boolean control is one character, and only `.`
means released. An axis is spaces and decimal digits up to a comma; a value above 65535 is refused.

Both documented BizHawk PSX control-name sets are accepted. An optional `P1 ` or `P2 ` prefix is stripped
before a port control is looked up. The button names map onto the [input-script](#input-scripts) glyphs:

| LogKey control names | Glyph |
|---|---|
| `Up`, `D-Pad Up` | `U` |
| `Down`, `D-Pad Down` | `D` |
| `Left`, `D-Pad Left` | `L` |
| `Right`, `D-Pad Right` | `R` |
| `Start` | `S` |
| `Select` | `s` |
| `Square` or `□` | `Q` |
| `Triangle` or `△` | `T` |
| `Circle` or `○` | `O` |
| `Cross` or `X` | `X` |
| `L1` | `1` |
| `R1` | `2` |
| `L2` | `3` |
| `R2` | `4` |
| `L3` or `Left Stick, Button` | `<` |
| `R3` or `Right Stick, Button` | `>` |

The axis names map onto the script's left-X, left-Y, right-X, right-Y order:

| LogKey control names | Axis |
|---|---|
| `LStick X` or `Left Stick Left / Right` | left X |
| `LStick Y` or `Left Stick Up / Down` | left Y |
| `RStick X` or `Right Stick Left / Right` | right X |
| `RStick Y` or `Right Stick Up / Down` | right Y |

The console group recognises `Reset`, `Power`, `Open Tray`, `Close Tray`, `Open` and `Close` as booleans, and
`Disk Index` and `Disc Select` as axes. They are ignored while inactive; any active console value is refused
naming the control. A BK2 recorded with a mouse, NeGcon, gun, dance pad or analog joystick has control names
outside these tables and is refused naming the first unknown control. No `Analog` or `MODE` control name has a
target in these schemas, so such a name is likewise refused by name.

The analog rescale is stated once, for both formats:

```text
out = clamp((in * 255 + maximum / 2) / maximum, 0, 255)
```

The arithmetic is integer with round-half-up, and the clamp is by construction. A column whose values never
exceed 255 is a 0..255 column, for which the formula is the identity. A column is treated as 0..65535 when any
value in it exceeds 255, which covers BK2 movies recorded before BizHawk 2.9.

### PJM movies

A PJM starts with a fixed little-endian header. Its records begin at the controller-data offset at `0x02C`,
which is authoritative; the header itself is `0x34` bytes plus the author-name length. Only version 2 binary
is accepted. The controller types are `0x04` Standard (a 2-byte button mask per frame), `0x07` Analog (a
2-byte mask followed by four 0..255 axes: left X, left Y, right X, right Y, centre 128) and `0x08` None (no
bytes). Any other controller type is refused naming its code. One control byte follows all ports in each
frame record; any non-zero control byte is refused naming the first set function. The savestate flag, a
non-zero savestate offset and the text-format flag are each refused by name. A button mask with the undefined
byte-0 bits 1 or 2 set is refused by name.

### Import examples

```sh
schwaystation-run --exe playable.exe --frames 1501 --import-bk2 run.bk2 --hash --hash-audio
schwaystation-run --exe playable.exe --frames 1501 --import-pjm run.pjm --record-movie run.movie
```

### Optional owner-media check

A retail TASVideos BK2 can be tried against the owner's own matching disc and BIOS, but that is an optional
one-off with owner media and is not part of the automated gate. The automated sync proof uses the generated
`playable` fixture.

## Runner memory cards

See [memory card filenames and persistence](saves.md) for the stable per-port/per-socket suffix table and save-state boundary.

With `--save-dir DIR`, the runner validates and loads the selected content, then imports all eight physical-port
and socket card files before execution. By default it uses
the executable filename without its final extension as the basename; a content-free run uses `schwaystation`.
Port 1/socket A is `basename.srm` and port 2/socket A is `basename.1.mcr`; B–D use the suffixes in
[memory card filenames and persistence](saves.md). The legacy A filenames remain unchanged. To share cards across a multi-disc set, pass
`--memcard-names serial` with a standalone PS-EXE or a disc image/playlist. The runner takes an executable serial
only from the complete source filename stem: four ASCII letters (or the documented three-letter `LSP` prefix),
`_` or `-`, three digits, a dot, and two digits, optionally followed by `.exe`. For example,
`slus_123.45.exe` becomes `SLUS-12345`. It does not search an arbitrary substring or use the executable's licence
text.

`--multitap-port1 enabled|disabled` and `--multitap-port2 enabled|disabled` control the four-device multitap on
each physical controller port independently. Both default to `disabled`. The selection is applied at every frame
latch, including after an input movie updates its controller snapshot, so the command-line setting stays active
throughout the run.

An explicit `--serial SERIAL` takes precedence and preserves the supplied case and characters. It follows the
legacy 1–63 character filename-component validator: ASCII letters, digits, `_`, `-` and `.`, with an alphanumeric
first character. This override bypasses extraction and hashing, so existing literal save names remain stable. A
content-free run still needs this explicit override in serial mode. The runner does not create DIR.

For a disc or playlist, the runner probes only the first declared member for a boot serial. A valid first-member
serial wins; later members do not override it. If that first member has no valid serial, the runner hashes the
entire declared media set even when a later member has a serial. The card identity is resolved once before card
paths are applied and stays fixed when the input movie changes discs.

When a standalone executable filename has no complete valid serial, the runner names it with `sgi1-` followed by
64 lowercase SHA-256 hex digits. The hash input is framed as the ASCII bytes `schwaystation-save-game-identity`,
version byte `01`, media-kind byte `01` (PS-EXE), the executable byte length as an eight-byte little-endian
integer, then every validated PS-EXE byte. Accepted trailing bytes are included; the source path is excluded.

When the first disc member has no valid serial, the runner names the card with `sgi2-` followed by 64 lowercase
SHA-256 hex digits. The hash uses the same domain with version byte `02`, media-kind byte `02` for one standalone
image or `03` for an M3U, and the declared member count as a four-byte little-endian integer. It then frames each
member's ordered track count and each track's type, index 0, index 1, pregap and leadout as four-byte
little-endian integers, followed by every provider sector in `[index0, leadout)`: all 2,352 sector bytes and the
96 subcode bytes returned by the provider. A one-entry M3U remains distinct from a standalone image. Paths,
playlist spelling and container padding are excluded; member order, track layout and sector contents are included.
This reads the full declared media set at startup, so the cost scales with its sector count. A sector read error
aborts identity resolution before either card path is applied. The `sgi1-` and `sgi2-` digest namespaces cannot
match normalized serials, and the shared path helper accepts only their complete 64-hex forms. Both slots use the
single identity resolved for the run.

Libretro keeps its frontend content-basename policy: the frontend owns card 1 through `RETRO_MEMORY_SAVE_RAM`,
and card 2 uses the frontend save directory. Runner serial naming does not affect libretro filenames.

Missing card files leave the core's formatted blank cards in place. Invalid or unreadable card files stop the run
with status 1 before any frame is executed, and the source file is never rewritten during import. At exit, each
socket is saved only when a successful card Write command completed and advanced that socket's generation. An
unchanged slot is not replaced. Files are written through an exclusive sibling temporary, synced, and atomically
replaced. A failed import or save returns status 1; a failed save preserves the previous destination. SIGINT or
SIGTERM still finishes the current frame and flushes completed writes before returning status 0.

The `memcard_roundtrip` fixture verifies this path with fresh runner processes. From an empty save directory,
the first process reads and writes card 1 value 1 and independent card 2 value 2; a second process reads them
back and writes 2 and 3. The frame-120 hashes must differ, and the guest mailbox checks the counters and red
RGB555 pixels read back from VRAM. A control places the card-2 image under card 1's filename and verifies that
the guest sees a different counter pair and frame hash from a missing-card run. Card images and PNGs are generated
only in the build tree.

## Shared host memory-card file behavior

The shared host helper imports raw memory-card images from 1 to 131,072 bytes and pads short raw images with `FFh`
in memory. It also imports these full-card wrappers by their header bytes:

| Format | Required image | Card payload |
|---|---:|---:|
| DexDrive `.gme` | 131,072 bytes after a 3,904-byte header beginning `123-456-STD` and a NUL byte | offset `0F40h` |
| VGS `.mem` or `.vgs` | 131,072 bytes after a 64-byte header beginning `VgsM` | offset 64 |
| PlayStation Magazine `.psx` | 131,072 bytes after a 256-byte header beginning `PSV` | offset 256 |

Wrapped images with a truncated payload, an invalid header or trailing bytes are rejected. PSP/Vita signed card
formats are unsupported. Import reports lint flags for a missing `MC` header or bad frame checksums, but those
warnings do not reject an otherwise valid image. Lint reads the imported bytes and never rewrites the source file.

By default, per-game names use the content basename: slot 1 is `basename.srm`, and slot 2 is
`basename.1.mcr`. A host may select serial naming instead, using the game serial as that basename so multi-disc
sets share a card. The shared helper refuses path separators, unsupported filename characters, or more than 63
characters; it builds both names under the supplied directory. The same basename in separate directories
therefore produces separate save paths. Slot 2 does not use the stale `.2.mcr` spelling.

Saving requires a complete 131,072-byte image. The helper writes a new sibling temporary file, flushes it, forces
the file data to storage (`fsync` on POSIX and `_commit` on Windows), then atomically replaces the destination.
Temporary names are opened exclusively, so an existing file is never overwritten. A write, flush or replacement
failure returns an I/O error and leaves the previous destination in place.

At the shared host seam, checked exports support raw, DexDrive `.gme`, VGS `.mem`, and Magazine `.psx` full-card
images. Each wrapper keeps the same 131,072 card bytes and uses the atomic publisher. The runner's normal save path
continues to write raw `.srm` and `.1.mcr` files; it does not choose an export wrapper by extension. A refused card
import or failed publication prints the affected path, returns status 1, and preserves any previous complete file.
An invalid literal identity or serial mode without an executable, disc or literal override is a usage error with status 2.

## Examples

```sh
schwaystation-run --frames 60 --hash
schwaystation-run --bench 600
schwaystation-run --frames 60 --png 60:card.png
schwaystation-run --region pal --frames 50 --hash
schwaystation-run --frames 120 --inputs movie.txt --hash-state
schwaystation-run --exe game.exe --tty
schwaystation-run --exe game.exe --tty --stop-on mailbox
schwaystation-run --exe game.exe --frames 300 --save-dir saves
schwaystation-run --exe SLUS_123.45.exe --frames 300 --save-dir saves --memcard-names serial
schwaystation-run --exe homebrew.exe --frames 300 --save-dir saves --memcard-names serial
schwaystation-run --disc game.cue --bios bios.bin --save-dir saves --memcard-names serial --serial SLUS-00001
schwaystation-run --exe game.exe --trace first-fault > fault.txt
schwaystation-run --exe game.exe --no-stop-on-fault --frames 300
schwaystation-run --exe game.exe --frames 300 --hash
schwaystation-run --bios ./openbios.bin --disc game.m3u --frames 900 --stop-on mailbox --hash
schwaystation-run --probe game.exe
schwaystation-run --help
schwaystation-run --version
```

`--version` prints one line, the version then the revision, or `unknown` for a build configured outside a Git
checkout:

```text
schwaystation-run 0.0.0 0123456789abcdef0123456789abcdef01234567
```

## Running a PS-EXE

`--exe FILE` reads the file, checks it with the core's PS-EXE validator and loads it, then runs frames as `--frames`
does. The stub kernel the core maps in place of a BIOS starts the program. Without `--frames` or `--bench` the run is
600 frames; a program that is still running at the end of the last frame is not an error, and the status is 0, unless
[`--stop-on mailbox`](#mailbox) was given. A program's first fault ends the run with status 7, see
[Diagnostics](#diagnostics).

A file that is missing, unreadable, empty or not a valid PS-EXE exits 1 with one line on standard error and runs
nothing, in the form `--probe` uses:

```text
schwaystation-run: game.exe: cannot open the file
```

`--hash`, `--png` and `--bench` work as they do without `--exe`. With auto region selection, the PS-EXE marker is the
last region hint; an explicit `--region` value overrides it.

## TTY

`--tty` sets the profile's debug-port flag, which a retail run leaves clear, and after every frame reads the text the
program has written since the last frame. Programs write text two ways: bytes stored to the debug port at 1F802080h,
and the kernel's putchar calls, A(3Ch) and B(3Dh). Both reach the same buffer, in the order they were written.

Each completed line is printed as `tty ` followed by its bytes up to the line feed, which is not printed:

```text
tty hello port
tty hello putchar
```

The bytes are printed as the program wrote them, with no character-set conversion. A line still open when the run
ends is printed at the end, without its line feed. A line longer than 4096 bytes is printed in pieces of 4096. The
buffer holds 4 KiB per frame; a program that writes more in one frame keeps the first 4096 bytes and loses the rest.

## Exit port

With `--tty` a program can end the run by storing one byte to the exit port at 1F802082h. Byte 00h ends the run with
status 0. Any other byte prints one line and ends the run with status 6:

```text
exit code=0x2a
```

The text written before the exit is printed first. `--hash`, `--hash-audio`, `--png` and `--bench` print nothing after an exit
with status 6. Without `--tty` the port is not decoded and the write has no effect.

## Mailbox

A test program reports its result in a 256-byte mailbox at RAM address 10000h, which is where an image loaded at
80010000h starts. The layout, in bytes:

| Offset | Content |
|---|---|
| 00h | the magic `SWMB` |
| 04h | CRC-32 (IEEE) of bytes 10h to FFh, little-endian |
| 08h | status: 80h running, 81h waiting for input, 00h done, FFh fault |
| 09h | protocol version, 1 |
| 0Ah | record count, at most 30 |
| 10h + 8n | record n: id (16 bits), flags (16 bits), value (32 bits), little-endian |

With `--stop-on mailbox` the runner reads the mailbox after every frame, and after a program's exit port report, through
the core's `schway_peek`; the core has no mailbox of its own. Until the magic is there and the status is 00h or
FFh the run goes on. A status of 00h or FFh ends it, and the runner prints one line, then one line per record:

```text
mailbox SWMB status=00 records=2
mailbox 0001=80018000
mailbox 0002=80200000
```

Each record line is the id, four lowercase hex digits, then the value, eight. Status 00h exits 0 when the CRC-32 matches
the bytes it covers. A CRC that does not match prints `mailbox crc mismatch` alone and exits 6. Status FFh, which a
program sets itself and the stub kernel sets when the program takes an exception, prints the same lines and exits 6;
its CRC is not checked, as the kernel does not rewrite it.

A run that reaches the frame cap, `--frames N` or the 600-frame default, with no such status is a hang. The runner
prints the frame count and the program counter, and exits 8:

```text
hang frames=600 pc=0x80010100
```

A program that ends the run through the [exit port](#exit-port) first, or a SIGINT or SIGTERM, is not a hang. As
after an exit port failure, `--hash`, `--hash-audio` and `--bench` print nothing after status 6, 7 or 8.

## Diagnostics

An `--exe` run stops at the first fault the program makes, which is a bus access, instruction fetch or instruction the
core cannot carry on from, and exits with status 7. `--no-stop-on-fault` runs on instead and keeps the status the
run would have had. The runner prints one line, after the program's text, for the first fault the program made,
also when it ran on:

```text
fault frame=0 line=0 dot=0 pc=0x80010128 op=0x00000000 addr=0xbf801030 width=4 dev=unmapped kind=unmapped_read
```

`frame` is the frame number, `pc` the address of the instruction that faulted and `op` its word, 0 where the
fault record does not hold it, `addr` and `width` the address and size of the access, and `dev` the device it reached: `ram`, `scratch`,
`bios`, `memctl`, `irq`, `dma`, `timer`, `cdrom`, `gpu`, `mdec`, `sio`, `spu`, `exp1`, `exp2`, `exp3`, `gte`,
`unmapped` for an address no device answers, or `none` for a fault that names no device. `line` and `dot` are 0 until
the GPU keeps a beam. `kind` is one of:

| Kind | The fault |
|---|---|
| `unmapped_read`, `unmapped_write`, `unmapped_fetch` | a read, write or instruction fetch at an address nothing answers |
| `misaligned_read`, `misaligned_write`, `misaligned_fetch` | a halfword or word access, or a jump target, at an address that is not a multiple of its size |
| `reserved_instruction` | an instruction the R3000A does not have |
| `cop_unusable` | a coprocessor 1 or 3 instruction, which this console lacks |
| `exception_loop` | the same exception taken 1000 times in a row at the same address, which no handler gets out of |
| `dma` | a DMA channel other than OTC written with the reserved synchronisation mode 3 and the start bit: it does not start; `addr` is its `CHCR`, `opcode` the value written and `pc` the instruction that wrote it |

A SYSCALL, BREAK, arithmetic overflow or interrupt is an exception the program's own handler takes and is not a
fault, and neither is an unaligned load or store by LWL, LWR, SWL or SWR.

For an EXE, `--trace first-fault` prints the core's trace ring after a fault or mailbox-hang line. A BIOS-disc run
with an explicit frame cap prints the same ring after its final frame. Each tail contains at most 4096 records,
oldest first, one per line as twelve tab-separated fields. A run that stopped on its fault ends with a `fault` event.

```text
frame  line  dot   cycle  pc          opcode      event  addr        width  device    value       note
0      9     2330  21030  0x80010128  0x8d090000  exec   0x00000000  0      none      0x00000000  0
0      9     2330  21030  0x80010128  0x00000000  rd     0xbf801030  4      unmapped  0x00000000  0
0      9     2330  21030  0x80010128  0x00000000  fault  0xbf801030  4      unmapped  0x00000001  0
```

The lines are tab-separated; the table pads them for reading, and the first line names the fields and is not printed.
`frame`, `line`, `dot`, `cycle` (CPU cycles since power-on), `width` and `note` are decimal; `pc`, `opcode`, `addr` and
`value` are `0x` and eight lowercase hex digits. The `event` is `exec` for an instruction, `rd` or `wr` for a data
access with its `addr`, `width`, `device` and `value`, `irq` for an interrupt taken, and `fault`, whose `value` is the
kind's number as the library header lists it. `device` is `none` for events that name no device. For an
`exception_loop` fault the `note` is the repeat count, 1000. `line` and `dot` are derived from the cycles: see
[the CPU page](hardware/cpu.md).

The ring holds 4096 records, a limit fixed when the trace was built. Reads and writes are records as well, so the tail
reaches back about 1,500 to 2,500 instructions, depending on how much of the code touches memory. A shorter run prints
all of its records. An EXE that never faults prints no fault line and no tail under `--trace first-fault`, and a hang
([`--stop-on mailbox`](#mailbox)) prints its line and then the same tail, without a `fault` event. A successful
mailbox completion or another early stop in a BIOS-disc run emits no frame-cap tail.

### Device-register histogram

`--trace iohist` reads the same 4096-record ring but prints aggregates instead of records. It is valid only for a
frame-bounded BIOS-disc run. Each line counts the `rd` and `wr` records that reached one (device, address) pair, and
the lines are sorted by device then address, so two runs over the same fixture print the same bytes:

```text
iohist dev=cdrom reg=0xbf801800 rd=12 wr=0
iohist dev=ram reg=0x80010000 rd=4 wr=2
iohist records=4096
```

The `reg` is the record's raw 32-bit CPU virtual address. Device I/O therefore appears in its KSEG1 form (for example
`0xbf801800`, the CD-ROM status register whose physical address is `0x1f801800`), and guest RAM or BIOS addresses may
appear too. Only `rd` and `wr` records are counted; instruction, interrupt and fault records are not. No `pc`, opcode,
value, line or byte field is printed, and the trailer is the number of records the ring held, from 1 to 4096. Because
the addresses come from the supplied BIOS and disc, the histogram is a local diagnostic: keep commercial output out of
logs, tests, CI and artifacts.

### Whole-run cumulative histogram

`--trace iohist-cumulative` is the same aggregate-only diagnostic, but whole-run instead of tail-only. The ring holds
4096 records, so `iohist` can miss the display setup a game programmed long before the retained tail. The cumulative
mode drains the ring after every frame into an accumulator, counting each frame once, so the histogram covers every
record the run produced (frame 0 included):

```text
iohist dev=cdrom reg=0xbf801800 rd=29 wr=60
iohist dev=gpu reg=0xbf801814 rd=1234 wr=6
iohist irq=600
iohist records=98765
gpuval kind=rd reg=0x1f801814 value=0x145e060b n=1200
gpuval kind=wr reg=0x1f801814 value=0x08000011 n=1
```

`iohist records=` is the whole-run total of `rd`, `wr` and `irq` records and is not capped at 4096; the separate
`iohist irq=` line counts interrupts. Because each frame is drained once, a run whose ring is full still reports the
full record set — the regression checks that a 1200-frame run reports more than 4096 records while the same-length
`iohist` run reports at most 4096. A single frame that produces more than 4096 records under-reports only that frame's
earliest records.

The GPU value table is the second addition. A read or write record whose physical address `(addr & 0x1FFFFFFF)` is
`0x1F801814` feeds one of two bounded tables: `kind=rd` holds distinct GPUSTAT values the CPU read, and `kind=wr` holds
distinct GP1 command values it wrote. Both KUSEG `0x1F801814` and KSEG1 `0xBF801814` fold into the same normalized
`reg=0x1f801814`, so a fixture that programs display mode through `0xBF801814` still appears. Each table holds at most
256 distinct values, sorted by value, and the pair histogram holds at most 4096 distinct (device, address) pairs; past
either bound the record is counted on a bounded `iohist overflow=` or `gpuval kind=... overflow=` line instead of
growing memory. Like `iohist`, the output names guest addresses, so keep commercial runs and their output local.

At the end of an `--exe` run in which the program touched a device the core does not build yet, as the GPU, SPU,
CD-ROM, MDEC and serial ports are not at this release, the runner prints one more line, after a fault's or a hang's
lines and on a clean exit too:

```text
unbuilt dev=gpu n=1 last_pc=0x80010120
```

`dev` is the device touched last, `n` how many times that device was touched and `last_pc` the program counter of the
last touch. It explains a program waiting on a register nothing sets, as a hang polling the GPU's status does. Writes
to such a device are dropped and its reads return 0; neither is a fault.

## Frame hash

`--hash` prints one line after the last frame:

```text
frame 60 sha256 be3538480b252f5bcfe7cb5b876a71c72d3795621b4278e405af61c425c06d71
```

The hash is SHA-256 over the frame's video description, then its native pixels. The description is 13 unsigned
32-bit words, each stored low byte first: field, interlaced, vres, hres, dot_div, region, x1, y1, start_x,
start_y, enabled, rgb24 and bpp. Pixel rows follow from top to bottom with no padding: 15-bit frames serialize
each native word low byte first, while packed 24-bit frames hash their RGB bytes directly. Host color conversion,
cropping, border placement and scaling do not enter this hash. The digest is therefore the same on little-endian
and big-endian hosts. The card changes every frame, so the frame number matters.

Until a GPU draws, every frame is the test card whatever the CPU, the GTE, DMA or the timers did, so the frame hash
cannot show them. `--hash-state` prints one line after the last frame. When combined with other reports, it appears
after the frame and audio hashes and before the VRAM hash and lag count. For example, the `gpu_motion.exe` fixture
at frame 150 prints:

```text
state sha256 <64 lowercase hexadecimal digits>
```

It is the SHA-256 of the serialized machine state without its 24-byte header. It covers the fields needed to resume
emulated execution, including the loaded BIOS identity, but excludes BIOS payload bytes, persistent card bytes and
generations, output queues and the trace ring. The state bytes are the same on every platform. A save that fails
exits 1.

## Audio hash

`--hash-audio` prints one line for the PCM samples actually produced by the run:

```text
audio sha256 <64 lowercase hexadecimal digits>
```

The runner drains the core's stereo pairs once after each frame and updates one SHA-256 over the full run. Each
pair is serialized as left then right, each signed 16-bit sample in little-endian byte order, with no frame padding.
The stream is native 44,100 Hz PCM after main volume and final saturation, before host processing or resampling. A
signal or mailbox stop hashes only the frames that ran. A drain error or dropped sample exits 1 and prints no audio
hash. When combined with other reports, the audio line follows the frame hash and precedes the state and VRAM hashes.

## VRAM hash

`--hash-vram` prints one line after the last frame:

```text
vram sha256 67222605a58edbac567cba036618e52bb4a3eb933c32006c891d06adbb035041
```

The SHA-256 input is all 1024x512 VRAM words in row-major order. Each word has bit 15 cleared and is serialized
low byte first, so the digest is stable across host byte orders and ignores the non-color mask flag. It can be
used with `--hash` to report both the displayed-frame and whole-VRAM hashes.

## PNG output

`--png N:FILE` writes frame N unscaled as an 8-bit RGB PNG. Native 15-bit words are widened to XRGB8888 with the
mask bit dropped; packed 24-bit RGB bytes are passed through unchanged. Both follow the libretro core's host
conversion, with the X byte dropped. The runner builds the whole file in memory and writes it in one call; a file
that cannot be written in full is removed and the runner exits 1.

## Bench report

`--bench N` prints nine `key value` lines after the run, one whole number each:

```text
frames 300
p50_us 83
p90_us 86
p99_us 91
p99.9_us 114
p99.99_us 114
p99.999_us 114
max_us 114
max_rss_kib 2496
```

| Key | Value |
|---|---|
| `frames` | the number of frames timed |
| `p50_us` to `p99.999_us` | microseconds per frame at the 50th, 90th, 99th, 99.9th, 99.99th and 99.999th percentile |
| `max_us` | the slowest frame, in microseconds |
| `max_rss_kib` | the runner's peak resident memory, in KiB |

Only the time spent running each frame is measured, not hashing or writing files. The runner reads the host's
monotonic clock; the core never reads a clock.

Each percentile is a nearest-rank sample with no interpolation: with n frames, the p-th percentile is the frame
time at rank ⌈n × p⌉ in ascending order, so every value is a time that was measured. With one frame every line
shows that frame's time, and with fewer than 100,000 frames p99.999 is the maximum. Microseconds are truncated.

`max_rss_kib` is in KiB on every system, rounded up. WASI cannot report memory, so there the line is
`max_rss_kib 0`.

## Probe

`--probe FILE` reads a PS-EXE, raw ISO9660 image, CUE sheet with raw or ECM track files, M3U playlist, supported
unencrypted single-data-track PBP layout, direct ECM image, or CloneCD `.ccd` image. CloneCD requires a same-stem
`.img`; a same-stem `.sub` is optional. M3U entries may name ISO images or CUE sheets. For M3U it reports the
playlist entry count and withholds per-disc identity fields. It validates a disc's boot executable but does not
create an emulator instance, submit sectors, or run a frame. Raw ISO images use
2048-byte sectors. CUE sheets are at most 64 KiB with at most 99 tracks and indexes; each relative `FILE` name is at
most 255 bytes and cannot escape the sheet's directory. Companion images together are capped at 1 GiB. Supported
CUE layouts are `MODE1/2048`, `MODE2/2352` and `AUDIO`; unsupported track modes are refused. Timestamps range through
`99:59:74`. ISO parsing is bounded to 64 descriptors, 64 KiB directories with 4096 records, 2047 bytes of
`SYSTEM.CNF`, and 16 boot-path components of at most 63 bytes each. The PBP open limits media to 1 GiB and validates
each indexed block with one bounded decoded-block buffer. Unsupported PBP layouts and CHD when CHD is disabled
return exit status 77. Malformed ECM, CUE, CCD and PBP data return 1; unsupported CCD metadata also returns 77.
The probe never executes a disc. Boot and play status remain `unknown`.

The output only reveals a disc identity when its serial, rcheevos MD5, first-track SHA-1, DAT title and passing
`metadata.identity` ledger row all match. Otherwise its serial, names and digests are redacted. Bare PS-EXE names
and digests are redacted because they have no disc metadata join. Probe errors use the generic label `input`; they
do not echo a private path. Identity fields are:

| Key | Value |
|---|---|
| `format` | `exe` for a bare file; `disc` for an ISO9660 image, CUE sheet, m3u playlist, supported PBP, ECM or CCD |
| `serial` | matched DAT serial; otherwise `redacted` |
| `rcheevos_md5` | matched boot-executable MD5; otherwise `redacted` |
| `track1_sha1` | matched physical first-track SHA-1; otherwise `redacted` |
| `title` | matched DAT title; otherwise `unavailable` |
| `metadata.identity` | `pass` only for the exact ledger/DAT join; otherwise `unknown` |
| `metadata.identity_date` | ledger measurement date, present only when identity matches |
| `boot_status`, `play_status` | both `unknown`; the probe never boots or plays a disc |

The boot MD5 follows the RetroAchievements rule: hash the canonical boot filename without its ISO version suffix,
then the PS-EXE header and text bytes selected by the header. The SHA-1 covers the physical bytes of track 1,
including sector headers for raw CUE tracks. The first data track can be later than track 1.

The `--metadata-ledger` and `--metadata-dat` inputs must be supplied together. Without both, disc identity fields
remain redacted. Lookup inputs are bounded to 16 MiB with lines no longer than 4096 bytes. The documented title
source is libretro-database's Redump Sony PlayStation DAT at commit
[`12c21cf79f1e20eff6ac68b80875816c717d0a7a`](https://github.com/libretro/libretro-database/tree/12c21cf79f1e20eff6ac68b80875816c717d0a7a),
`metadat/redump/Sony - PlayStation.dat`, under CC-BY-SA-4.0. The project and license are credited here; the DAT is
not copied into the runner. The ten-column ledger accepts unquoted printable ASCII titles only, so a DAT entry
with a comma, quote, escape or non-ASCII title remains unavailable. No package is required.

The input must be a PS-EXE the core would load or a bounded, valid disc image. Otherwise nothing is printed on
standard output and the runner prints one generic line to standard error and exits 1:

```text
schwaystation-run: input: PS-EXE invalid
```

The reason is a validation or I/O result from the probe. `--probe` with any other option, with no file or with a
second file exits 2. Its only optional arguments are the complete metadata pair documented above.

## Local compatibility library

Copy `.env.example` to the ignored `.env.local`, set `SCHWAYSTATION_DISC_DIR` and `SCHWAYSTATION_BIOS_DIR` to
existing directories, then run `scripts/library.sh` from the repository root. The script parses those values as
data; it never sources the file or evaluates shell expressions. It runs the separate `library` workflow, fetches
and verifies the pinned Redump DAT if it is absent from the ignored build directory, and probes top-level CUE and ISO files
plus standalone raw 2048-byte BIN files. A BIN referenced by a CUE `FILE` entry is treated as that sheet's
companion and is not probed again as a standalone image. Each probe joins to the committed ten-column ledger and
DAT. Matched identity rows report boot and play as `unknown`/`unavailable`; unlisted images produce only generic
unknown rows without serials, names or hashes. Invalid supported images fail the scan and preserve the previous
report. The report is written only to ignored `build/library/results.csv`.

The local lookup uses `tests/compat/ledger.csv` and the DAT at `build/library/Sony - PlayStation.dat`. If the DAT
is absent, it is fetched from libretro-database commit `12c21cf79f1e20eff6ac68b80875816c717d0a7a` and checked by
SHA-256. Cached copies get the same digest check before use. Boot and play remain unknown until a disc
backend measures them. CI exercises the same host lookup code with isolated temporary DAT and ledger fixtures,
never `.env.local` or owner content. The [public compatibility report](compatibility.md) combines the committed
ledger, required capability matrix and pinned aggregate inventory.

## Stopping

SIGINT (Ctrl+C) or SIGTERM ends the run after the frame in progress. That frame's PNG is still written,
`--hash` and `--hash-audio` report the last frame and PCM samples that ran, and `--bench` reports the frames that ran. The exit status is 0. A
signal that was already ignored when the runner started, as under `nohup`, stays ignored. A recording is finalised
between whole frames on the same signal, so the movie covers exactly the frames that ran.

## Saving and continuing a session

A session can be split at a frame boundary and resumed from the state written there. Run the baseline, run
the initial segment, then continue from its state and compare the visible frame and state hashes:

```text
schwaystation-run --exe game.exe --frames 120 --hash --hash-state --save-dir saves
schwaystation-run --exe game.exe --frames 60 --state-at-frame 60:saves/state.bin --save-dir saves
schwaystation-run --exe game.exe --frames 120 --load-state saves/state.bin --hash --hash-state --save-dir saves
```

`--state-at-frame N:FILE` writes one ordinary state after frame N completes, through a temporary file that is
flushed and renamed, so a signal never leaves a partial state. A run that ends before frame N writes no state
and is not an error. `--load-state FILE` loads one ordinary state before frame 1 and starts running at the frame
after the one it holds, with absolute frame numbering; the first continued frame is therefore the initial
segment's next frame. Both options need `--save-dir`, and `--load-state` needs an explicit `--frames` and refuses
`--bench`.

The state excludes memory-card bytes, so the cards keep persisting through the save directory as the content
basename's `.srm` and `.1.mcr` files (see [saves.md](saves.md)). With the same content and cards, the continued
run reaches the same frame-120 and state hashes as the uninterrupted baseline.

## Exit status

`schwaystation-run --help` prints this table:

```text
  0  done     every frame ran, or SIGINT or SIGTERM ended the run after a whole frame
  1  failure  a file or card could not be read or written, a PS-EXE is invalid, memory ran out or the core failed
  2  usage    the command line is invalid, so nothing ran
  5  state    a state file was rejected or exceeds 4,194,304 bytes
  6  fixture  the fixture reported failure: mailbox status FFh, a mailbox CRC mismatch or an exit port byte not 00h
  7  fault    the first fault stopped the run
  8  hang     --stop-on mailbox saw no done or fault status by the frame cap
  9  movie    a movie file was rejected or a replayed run diverged
  77  unsupported  the requested media format is not supported
```

Errors and usage messages go to standard error. Standard output holds only the results described above.
