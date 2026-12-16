# Phase 23: BK2 and PJM import - Research

**Researched:** 2026-12-15
**Domain:** Movie-file import for the headless runner (BizHawk BK2 zip text format; PSXjin PJM binary format); runner-only, no core change.
**Confidence:** HIGH for in-repo seams and PJM; HIGH for the BK2 container and lump names; MEDIUM for the BK2 mnemonic table across BizHawk versions and for the analog-width rule.

## Summary

This phase is format translation, not emulation work. Two importer modules read a foreign movie file, validate it in full before the emulator instance exists, and produce the same `schway__input_movie` struct the Phase 22 recorder already uses. The frame loop, lag accounting, hashing and `--record-movie`/`--replay-movie` plumbing are reused unchanged. No new dependency is needed: BK2 is a zip of UTF-8 text entries, and the repository already vendors the MIT tinfl inflater for PBP.

The two source formats are both one-input-record-per-vblank, so re-timing is a 1:1 index map with a single +1 offset (source record 0 is the input for our frame 1). PJM is a fixed header followed by fixed-size binary records; the savestate-start flag is bit 1 of the 16-bit flags word. BK2 is a zip whose `Header.txt` and `Input Log.txt` are plain UTF-8; the `LogKey:` line names each column, so the importer maps control names to our glyphs and never has to guess at per-frame characters. The recorder then writes the existing `schway-movie 1` text format, which `--replay-movie` replays to the same hashes.

The sync oracle is the first-party `playable` fixture: generate a BK2 and a PJM that encode `tests/fixtures/playable.inputs`, import each, and require the same frame and audio hashes as the native `--inputs` run.

**Primary recommendation:** Add one pure module pair (`runner/import.c`/`import.h`) that emits `schway__input_movie` events by formatting a canonical input-script line and parsing it with `schway__inputs_parse_line`; load it in `run()` beside `--inputs`, before `schway_create`; treat failures like `schway__movie_load` (INVALID → exit 9, IO/MEMORY → exit 1).

---

## User Constraints (from 23-CONTEXT.md)

### Locked Decisions
- **D-01:** `--import-bk2 FILE` and `--import-pjm FILE` behave like `--inputs FILE`: they supply the input schedule and the ordinary frame loop runs it. They are mutually exclusive with `--inputs` and `--replay-movie`, refused the same way those two already refuse each other. — **Reversibility:** costly — a separate import-then-execute path would duplicate the frame loop, its lag accounting and its hash plumbing; folding it back later means deleting a second executor.
- **D-02:** Persisting an imported schedule uses the existing `--record-movie`, so an import plus `--record-movie` writes a `schway-movie 1` file that `--replay-movie` then replays. No new output flag and no new format. This is what makes the sync check cheap: the imported run and the replayed run must reach the same frame, audio and state hashes.
- **D-03:** The importer is a pure translation step that runs before the core instance exists, exactly like the Phase 22 replay gate: the whole file is read, validated and converted first, and a malformed or unsupported movie refuses before frame one with exit status 9 (`movie`).
- **D-04:** Records map **one to one by index**: input record *N* applies before frame *N* latches, matching how `--inputs` already applies a snapshot before each frame latch. Both source formats log one input record per vblank, so a 1:1 index map is the frame-boundary mapping; there is no timestamp arithmetic to do and none should be invented.
- **D-05:** BK2's lag log is **not** imported. Lag is a property of the emulator that recorded it, and our lag markers must describe our own run; importing another emulator's lag frames would assert a parity that does not exist. An imported run's lag markers come from our recorder, exactly as for a native run.
- **D-06:** Map the documented BizHawk PSX mnemonic set onto our existing glyph set, which was chosen to coincide with it (`U D L R`, `S`/`s` for Start/Select, `T O X Q` for Triangle/Circle/Cross/Square). Any mnemonic, controller type or axis the importer does not recognise is **refused with the offending token named**, never silently dropped or approximated. The exact table and the analog range are research's to pin from the primary sources; this decision fixes only the policy.
- **D-07:** Analog axes are rescaled linearly from the source range onto our 0-255 range with a single documented rounding, clamped at both ends. One formula, stated in the docs, used by both importers.
- **D-08:** A movie that starts from a savestate is refused with a named reason: PJM's header flag and BK2's `CoreState` entry are both detected, and both produce a message saying the movie starts from a savestate and cannot be imported. This is MOVIE-04's explicit requirement and it must not degrade into a generic parse error.
- **D-09:** An unsupported PJM controller type is refused naming its type code, for the same reason: a silently mapped controller would produce a run that looks fine and is wrong.
- **D-10:** The whole-game reference run uses the existing first-party `playable` fixture, not retail media. The test generates a BK2 and a PJM that encode a known schedule, imports each, and requires the same frame and audio hashes as the native `--inputs` run over the same fixture. Generated fixtures only; no retail bytes enter the repository.
- **D-11:** A retail TASVideos BK2 sync is **not** a gate. It would need the owner's matching disc and BIOS, and it is recorded as an optional owner-media one-off rather than a requirement.

### Claude's Discretion
The exact BK2 zip container handling (end-of-central-directory, central directory, local headers, stored and deflated entries) is an implementation choice: it reuses the already-vendored `host/miniz/miniz_tinfl.c` and adds no dependency. The plan chooses the shape; the decision is only that no new dependency enters the tree.

### Deferred Ideas (OUT OF SCOPE)
- **Writing** BK2 or PJM, or round-tripping one, is a different capability and would need its own phase.
- **Importing a movie that starts from a savestate** would need a state-format-compatible savestate, which another emulator does not produce. Refused, not deferred by choice.
- **Multi-track PBP support** (todo 059) is a disc-format feature, unrelated to movies.
- Reviewed todos not folded: 055 (PAL BIOS display), 053/056/057 (CI improvements).

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| MOVIE-03 | The runner imports a BK2 movie, re-times its inputs against our frame boundaries, and syncs a whole-game reference run. | BK2 container/lump/grammar facts below; `schway__input_movie` emission path; `playable` sync oracle; `--record-movie` replay check. |
| MOVIE-04 | The runner imports a PJM movie with the same re-timing, refuses a movie that starts from a savestate, and names the reason. | PJM header/flag/record facts below; savestate bit 1; controller type codes and refusal policy; exit status 9. |
</phase_requirements>

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Read/validate a BK2 zip | Runner host module (`runner/import.c`) | existing subset entry | Pure file translation; no core instance, disc, clock or environment. |
| Read/validate a PJM binary | Runner host module (`runner/import.c`) | — | Same; integer-only parsing. |
| Re-time source records to frame boundaries | Runner load phase | `schway__inputs_apply_frame` | Emit events at `frame = index + 1`; the existing loop applies them before the latch. |
| Map foreign buttons/axes to our input struct | `schway__inputs_parse_line` | importer table | Reusing the shared grammar keeps struct-axis order and validation in one place. |
| Run the schedule | Existing frame loop | — | Unchanged; import is just another input source. |
| Persist and prove the sync | Existing `--record-movie` / `--replay-movie` | hash plumbing | Unchanged format and hashes. |
| Refuse with exit 9 | Runner load phase | `exit_status.h` | Same mapping as the strict movie reader. |

---

## Format Facts (the research questions)

### 1. PJM (PSXjin)

**Pins**
- Primary spec: TASVideos `EmulatorResources/PSXjin/PJM`, last edited 2015-07-25 by feos, accessed 2026-12-15. `[CITED: https://tasvideos.org/EmulatorResources/PSXjin/PJM]`
- Scheduling/source corroboration: PSXjin `psxjin/movie.cpp` and `psxjin/PsxCommon.h` at commit `534fd3856913c3198e649806a91db5c232e4d34a` (2013-11-04), accessed 2026-12-15. Only the movie reader/writer was opened, per the task. `[VERIFIED: github.com/Nitrofski/psxjin@534fd385/psxjin/movie.cpp; PsxCommon.h:276-287]`

**Header (all little-endian; no header-length field)**

| Offset | Size | Field |
|---:|---:|---|
| `0x000` | 4 | Signature `"PJM "` |
| `0x004` | 4 | Format version, currently `2` (`MOVIE_VERSION 2`, `PsxCommon.h:276`) |
| `0x008` | 4 | Emulator version |
| `0x00C` | 2 | Flags |
| `0x00E` | 1 | Controller port 1 type |
| `0x00F` | 1 | Controller port 2 type |
| `0x010` | 4 | Number of frames |
| `0x014` | 4 | Rerecord count |
| `0x018` | 4 | Savestate offset |
| `0x01C` | 4 | Memory card 1 offset |
| `0x020` | 4 | Memory card 2 offset |
| `0x024` | 4 | Cheat list offset |
| `0x028` | 4 | CD-ROM IDs offset |
| `0x02C` | 4 | Controller-data offset |
| `0x030` | 4 | Author-name string length |
| `0x034` | variable | Author name |

The real header length is **`0x34 + authorLength`**, not a fixed `0x38`. The context's "0x38" is the common case where the author string is 4 bytes; do not hard-code `0x38`. Controller data starts at the `0x02C` offset, which is the authoritative place to begin reading records. `[CITED: https://tasvideos.org/EmulatorResources/PSXjin/PJM]`

**Flags at `0x00C`** (`PsxCommon.h:278-287`) `[VERIFIED: github.com/Nitrofski/psxjin@534fd385/psxjin/PsxCommon.h:276-287]`
- bit 0 reserved, 0
- **bit 1 `MOVIE_FLAG_FROM_SAVESTATE`: 0 = power-on, 1 = embedded savestate** ← savestate-start signal
- bit 2 PAL timing
- bit 3 embedded memory cards
- bit 4 embedded cheat list
- bit 5 hacks
- bit 6 text format (0 = binary, 1 = text)
- bit 7/8 multitap P1/P2
- bit 9 Analog Hack
- bit 10 Parasite-Eve/Vandal-Hearts fix

**Controller type codes** (`PSEmu_Plugin_Defs.h`; `PSE_PAD_TYPE_NONE 8`) `[VERIFIED: github.com/Nitrofski/psxjin@534fd385/psxjin/PSEmu_Plugin_Defs.h:169-181; PsxCommon.h:277]`
`01` Mouse, `02` Negcon, `03` Konami Gun, `04` Standard, `05` Analog Joystick, `06` Namco Guncon, `07` Analog Controller, `08` None.

**Per-frame records (binary)** `[CITED: https://tasvideos.org/EmulatorResources/PSXjin/PJM; VERIFIED: .../movie.cpp:27-140]`
- Standard (code 04): **2 bytes**, one active-high 16-bit button mask, little-endian.
- Analog Joystick/Controller (codes 05/07): **6 bytes** = 2-byte buttons + `LX, LY, RX, RY`, each 0–255, center 128.
- Mouse (01): 4 bytes.
- `None` (08): 0 bytes.
- **One extra control byte per frame after all ports.**

**Button bit layout (both Standard and the first two bytes of Analog)** `[CITED: https://tasvideos.org/EmulatorResources/PSXjin/PJM]`
Byte 0: `0x01` Select, `0x02`/`0x04` unknown, `0x08` Start, `0x10` Up, `0x20` Right, `0x40` Down, `0x80` Left.
Byte 1: `0x01` L2, `0x02` R2, `0x04` L1, `0x08` R1, `0x10` Triangle, `0x20` Circle, `0x40` Cross, `0x80` Square.

This is **exactly** the project's active-high mask layout (`runner/inputs.c:63-99`: `s`=bit0, `S`=bit3, `U`=bit4, `R`=bit5, `D`=bit6, `L`=bit7, `3`=bit8 L2, `4`=bit9 R2, `1`=bit10 L1, `2`=bit11 R1, `T`=bit12, `O`=bit13, `X`=bit14, `Q`=bit15). PSXjin stores `pad->buttonStatus ^ 0xffff`, i.e. active-high pressed bits (`movie.cpp` `MOV_WriteJoy`). **No inversion is needed.** `[VERIFIED: .../movie.cpp MOV_WriteJoy; runner/inputs.c:68-83]`

**Control byte** (`PsxCommon.h:289-295`): bit 1 Reset, bit 2 Open/Close CD case, bit 3 SIO-IRQ hack, bit 4 SPU-IRQ hack, bit 5 cheats, bit 6 RE2/3 fix, bit 7 Parasite-Eve-2 fix. Recommend: accept an all-zero control byte; if a non-zero bit is set, refuse naming the function (see Open Questions for the lid-toggle option).

**Savestate-start detection:** `(flags & 0x0002) != 0` → refuse with a message that names "savestate". `[VERIFIED: PsxCommon.h:278; CITED: PJM spec bit 1]`

**Text format (bit 6).** The official spec gives only record sizes (12/15/33). PSXjin's source pins the layout: Standard text = 15 bytes (13 button chars, a `|`, one more char); Analog text = 33 bytes (16 button chars then four space-padded `%03d` values and `|`); one 4-byte control field `"N|\r\n"`. `[VERIFIED: .../movie.cpp:783-875; movie.h:4-6]` Supporting text is optional; if refused, it must be refused by name ("PJM text format") rather than parsed incorrectly.

**Record → frame mapping:** record index `i` (0-based) is the input for source frame `i`; emit our event at `frame = i + 1`. `totalFrames` at `0x010` gives the count to validate against.

---

### 2. BK2 (BizHawk)

**Pins**
- Primary spec: TASVideos `BizHawk/BK2Format`, last edited 2023-10-19 by feos, accessed 2026-12-15. `[CITED: https://tasvideos.org/BizHawk/BK2Format]`
- Scheduling/source corroboration: BizHawk master `fc90c78bc63a41b6af394e32d019d0e15d04c4d3` (2026-12-10), accessed 2026-12-15. Files read: `Bk2Header.cs`, `Bk2Movie*.cs`, `Bk2Controller.cs`, `Bk2LogEntryGenerator.cs`, `BinaryStateLump.cs`, `ZipStateSaver.cs`, `FrameworkZipWriter.cs`, `Nymashock.cs`, `PSXSchema.cs`, `HeaderKeys.cs`. `[VERIFIED: github.com/TASEmulators/BizHawk@fc90c78]`

**Container.** `.bk2` is a standard zip. BizHawk writes it with .NET `ZipArchive` (`FrameworkZipWriter.cs`: `new ZipArchive(..., ZipArchiveMode.Create, ...)`, `CreateEntry(name, level)`), so a central directory is always written on close and entries are either STORED (`CompressionLevel.NoCompression`) or DEFLATE (Fastest/Optimal). Test-generation and the reader should support method 0 and method 8. `[VERIFIED: .../FrameworkZipWriter.cs:40-100; CITED: BK2Format]`

**Entry paths.** `ZipStateSaver.AsTarbomb = !IsUnixHost`: on Windows entries are top-level (`Header.txt`), on Unix hosts they are under `BizState/` (`BizState/Header.txt`). Match by **basename**, not by full path. `[VERIFIED: .../ZipStateSaver.cs:11-80]`

**Lump names** (`BinaryStateLump.cs`) `[VERIFIED: .../BinaryStateLump.cs:10-33]`
- `Header.txt` (`Header`)
- `Input Log.txt` (`Input`)
- `Comments.txt`, `Subtitles.txt`, `SyncSettings.json`
- `Core.bin` binary savestate; when the default `zstdCompress: true` path is used it is written as **`Core.bin.zst`**
- `CoreText.txt` text savestate
- `Framebuffer.bmp` (with a savestate)
- plus `BizState 1.0` / `BizVersion.txt` metadata lumps

**Savestate-start detection** (authoritative per spec): the presence of a `Core*` state entry (`Core.bin`, `Core.bin.zst`, or `CoreText.txt`, basename match) makes the movie savestate-anchored even if `StartsFromSavestate` is false. Refuse on either the header flag true or such an entry present, with a message naming "savestate". `[CITED: BK2Format; VERIFIED: Bk2Movie.IO.cs:97-107,164-168; BinaryStateLump.cs:14-21]`

**Header.** UTF-8, one `Key Value` per line (space-separated; `Bk2Header.ToString` appends `' '` then value then newline). Relevant keys: `MovieVersion`, `emuVersion`, `Platform`, `GameName`, `SHA1` (may be CRC32/MD5/SHA1), `BoardName`, `Core`, `StartsFromSavestate`. PSX `Core` is `Nymashock` or `Octoshock` (`CoreNames.Nymashock`/`Octoshock`). Identity keys are **not** used for import; the run's own content/disc identity comes from the CLI. `[VERIFIED: Bk2Header.cs; HeaderKeys.cs; CoreNames.cs:47-49]`

**Input Log.txt.** `WriteInputLog` writes:
```
[Input]
LogKey:#<console controls>|...#<P1 controls>|...#<P2 controls>|...
|<frame 0 fields>
|<frame 1 fields>
...
[/Input]
```
`[Input]`, `[/Input]` and the `LogKey:` line are ignored by BizHawk's own loader except for the LogKey; **lines starting with `|` are the frames**, and frame count = number of such lines. `[VERIFIED: Bk2Movie.InputLog.cs:13-25,46-71; CITED: BK2Format]`

**Grammar correction from the pinned source (planner re-read).** The LogKey is not comma-separated: each group is introduced by `#`, and control names within a group are separated by `|`; a name may itself contain a comma (`Left Stick, Button` does). `Bk2Controller` splits the LogKey on `#`, then each group on `|`. A frame line starts with `|` and carries one `|` after each group's values; `SetFromMnemonic` skips any run of `|` before each control. Do not split names on commas. `[VERIFIED: Bk2LogEntryGenerator.cs:25-39,46-70; Bk2Controller.cs:64-105]`

**Per-frame grammar.** A line starts with `|`. It then carries the groups' values in LogKey order, with one `|` after each group; `SetFromMnemonic` skips any `|` before the next control, so the separators may be treated as skippable delimiters. Within a group, controls appear in LogKey order:
- boolean control: exactly one character; **any character other than `.` means pressed** (do not interpret the character);
- analog control: a decimal number up to the next `,` (written left-padded to 5 spaces, but parse generically), then a comma.

This is exactly `Bk2LogEntryGenerator.CreateLogEntry` (write) and `Bk2Controller.SetFromMnemonic` (read). `[VERIFIED: Bk2LogEntryGenerator.cs:41-70; Bk2Controller.cs:64-105]` The LogKey's first group is the console controls because `GenerateLogKey` emits a `#` before every group; position-based mapping (group 0 = console, group 1 = P1, group 2 = P2) is the robust rule. `[VERIFIED: Bk2LogEntryGenerator.cs:25-39; Bk2Controller.cs:89-105]`

**Record → frame mapping:** frame line index `i` (0-based, first `|` line) → our event frame `i + 1`.

---

### 3. Mnemonic-to-glyph table

**Key insight:** the per-frame boolean character is *not* the mnemonic table; BizHawk treats any non-`.` as pressed. The mapping is **LogKey control name → our glyph/axis**. This makes the importer robust to BizHawk's per-button mnemonic characters and to the Octoshock↔Nymashock changes. `[VERIFIED: Bk2Controller.cs:88-101; Bk2LogEntryGenerator.cs:59-64]`

Our glyph set (the full set, not only the context's summary) is pinned at `runner/inputs.c:521-531` and documented at `docs/runner.md:185-190`:
`U D L R` directions; `S` Start, `s` Select; `T` Triangle, `O` Circle, `X` Cross, `Q` Square; `1` L1, `2` R1, `3` L2, `4` R2; `<` L3, `>` R3; `M` DualShock analog-mode button. `[VERIFIED: runner/inputs.c:521-531]`

**Nymashock DualShock group** (current BizHawk master) `[VERIFIED: PSXSchema.cs:110-150; Nymashock.cs:18-37]`

| LogKey control name | Our target |
|---|---|
| `P{n} D-Pad Up` | `U` |
| `P{n} D-Pad Down` | `D` |
| `P{n} D-Pad Left` | `L` |
| `P{n} D-Pad Right` | `R` |
| `P{n} Start` (alias `S`) | `S` |
| `P{n} Select` (alias `s`) | `s` |
| `P{n} □` | `Q` |
| `P{n} △` | `T` |
| `P{n} ○` | `O` |
| `P{n} X` | `X` |
| `P{n} L1` | `1` |
| `P{n} R1` | `2` |
| `P{n} L2` | `3` |
| `P{n} R2` | `4` |
| `P{n} Left Stick, Button` (alias `L3`) | `<` |
| `P{n} Right Stick, Button` (alias `R3`) | `>` |
| `P{n} Left Stick Left / Right` (axis) | left X |
| `P{n} Left Stick Up / Down` (axis) | left Y |
| `P{n} Right Stick Left / Right` (axis) | right X |
| `P{n} Right Stick Up / Down` (axis) | right Y |

Nymashock Gamepad names are the same button names with the `P{n} ` prefix optional in some definitions (`Up`, `Down`, …, `□`, `△`, `○`, `X`, `Start`, `Select`); strip an optional `P1 `/`P2 ` prefix before lookup. `[VERIFIED: PSXSchema.cs:153-178]`

**Octoshock DualShock group** `[VERIFIED: PSXSchema.cs:73-107]`

| LogKey control name | Our target |
|---|---|
| `P{n} Up` / `Down` / `Left` / `Right` | `U` / `D` / `L` / `R` |
| `P{n} Select` / `P{n} Start` | `s` / `S` |
| `P{n} Square` / `Triangle` / `Circle` / `Cross` | `Q` / `T` / `O` / `X` |
| `P{n} L1` / `R1` / `L2` / `R2` | `1` / `2` / `3` / `4` |
| `P{n} L3` / `R3` | `<` / `>` |
| `P{n} LStick X` / `LStick Y` | left X / left Y |
| `P{n} RStick X` / `RStick Y` | right X / right Y |

Octoshock standard has no L3/R3/axes; names are `Up`, `Down`, `Left`, `Right`, `Select`, `Start`, `Square`, `Triangle`, `Circle`, `Cross`, `L1`, `R1`, `L2`, `R2`.

**Planner re-read at the pin:** neither current nor older `PSXSchema` defines an `Analog` or `MODE` button, so no name maps to the `M` glyph; such a token is refused like any other unknown name. `[VERIFIED: PSXSchema.cs:110-150,73-107 at fc90c78]`

**Console group (recognise, normally ignore):**
- Nymashock: `Reset`, `Power`, `Open Tray`, `Close Tray` (booleans), and the `Disk Index` axis.
- Octoshock: `Disc Select` (axis), `Open`, `Close`, `Reset` (booleans). `[VERIFIED: Octoshock.cs:320-325; PSXSchema.cs:423-440]`

None has a per-frame target in our grammar except lid/disc, which the run does not require. Recognise them; if they are never active, ignore; if a press/axis change occurs, refuse naming the token (or map `Open Tray`/`Close Tray` to `lid=` and `Disk Index` to `disc=` as an optional enhancement). Optionally map `Open`/`Close` (Octoshock) to `lid=open`/`lid=closed`.

**Mnemonics with no target → refuse by name:** any name not in the tables above. The clear surprises a naive "glyph set" would miss are the console controls (`Reset`, `Power`, `Open`, `Close`, `Open Tray`, `Close Tray`, `Disc Select`, `Disk Index`) and the non-DualShock controller groups (`Mouse`, `NeGcon`, `GunCon`, `Justifier`, `Dance Pad`, `Analog Joystick`). Every one must be named in the refusal.

---

### 4. Analog axis scaling

**Source ranges**
- PJM analog (codes 05/07): 0–255, center 128. `[CITED: https://tasvideos.org/EmulatorResources/PSXjin/PJM]`
- BK2 Octoshock DualShock: `AxisSpec(0.RangeTo(255), 128)`. `[VERIFIED: PSXSchema.cs:73]`
- BK2 Nymashock DualShock: `ret.AddAxis(name, 0.RangeTo(0xFF), 0x80, ...)`. `[VERIFIED: Nymashock.cs:28]`
- BK2 Nymashock Analog Joystick (a device we refuse): 0–65535, center 32768. `[VERIFIED: PSXSchema.cs:205]`

**Our range** is already 0–255 with center 128 (`include/schwaystation.h:237`; `docs/runner.md:188-190`). For the only supported devices the map is therefore the identity. `[VERIFIED: include/schwaystation.h:237; runner/inputs.c:116-125]`

**Documented formula (use for both importers):**
```
out = clamp(round((in - src_min) * 255 / (src_max - src_min)), 0, 255)
```
with integer arithmetic and round-half-up (`(num + den/2) / den`). For `src_min=0, src_max=255` this is exactly `out = in`; for `0..65535` it is `(in * 255 + 32767) / 65535`. `[ASSUMED: the general formula; the identity case is VERIFIED by the matching 0–255 ranges]`

**Axis width edge case.** BizHawk before 2.9 exposed Nymashock PSX sticks as 0–65535; 2.9 changed them to 0–255 ("improve analog input range", issue #3528). Current master is 0–255. To read old BK2s without version parsing, detect per column: if any value in the column exceeds 255, treat that column as 0–65535; otherwise treat it as 0–255. A 16-bit recording that never leaves 0–255 is practically impossible (center is 32768). State this rule in `docs/runner.md`. `[CITED: TASVideos topic 23847; github.com/TASEmulators/BizHawk issue #3528; VERIFIED: current Nymashock.cs:28 (0–255)]`

**Axis order.** `schway_input.axes` is **RX, RY, LX, LY** (`include/schwaystation.h:237`), while the input-script grammar is **LX, LY, RX, RY** and `schway__inputs_parse_line` reorders (`runner/inputs.c:122-125`). The importer should build a canonical script line (`lx,ly,rx,ry`) and call `schway__inputs_parse_line`, never hand-fill the struct. `[VERIFIED: include/schwaystation.h:237; runner/inputs.c:108-127]`

**Reversal.** `AxisSpec.IsReversed` is a UI presentation flag; it does not alter the value the core receives, and the BK2 log stores the controller value (`AxisSpec.cs`). Do **not** invert Y. `[VERIFIED: AxisSpec.cs; Nymashock.cs:28-32]`

---

### 5. The zip reader (existing API surface)

- Vendored inflater: `host/miniz/miniz_tinfl.c` (MIT), target `schwaystation_pbp_miniz` in `cmake/Miniz.cmake:9-37`, compiled with `MINIZ_NO_MALLOC`, `MINIZ_NO_STDIO`, `MINIZ_NO_TIME`, 64-bit registers off, unaligned loads off, little-endian forced off, and symbol aliases `tinfl_decompress=schway__pbp_tinfl_decompress` etc. `[VERIFIED: cmake/Miniz.cmake:3-23]`
- Existing consumer: `host/pbp_inflate.c:24` calls the low-level `tinfl_decompress(...)` with `TINFL_FLAG_USING_NON_WRAPPING_OUTPUT_BUF` into a fixed `SCHWAY__PBP_INFLATE_MAX_OUTPUT_BYTES 0x9300` buffer. It is **not** directly reusable for a 64 MiB `Input Log.txt`. `[VERIFIED: host/pbp_inflate.c:12-30; host/pbp_inflate.h:7]`
- Available high-level helper for a one-shot decode with caller-owned buffers: `tinfl_decompress_mem_to_mem` (`host/miniz/miniz_tinfl.h:36-37`), which does not allocate and is safe under `MINIZ_NO_MALLOC`; or loop the low-level `tinfl_decompress` with the central-directory uncompressed size. `[VERIFIED: host/miniz/miniz_tinfl.h:32-42]`
- Link plumbing: `schwaystation-run` already links `schwaystation_disc_image` (`CMakeLists.txt:217`), which privately links `schwaystation_pbp_miniz` (`cmake/DiscTargets.cmake:24-25`). The importer needs the `host/miniz` include path; add `schwaystation_pbp_miniz` to `target_link_libraries(schwaystation-run PRIVATE ...)` (and to `schwaystation-run-test` and any new unit-test target) so the public include dirs and symbol aliases are visible. No new package. `[VERIFIED: CMakeLists.txt:217; cmake/DiscTargets.cmake:9-25]`
- Recommended reader shape: scan for EOCD (`0x06054b50`) in the last 65,557 bytes; read central-directory count/offset/size; walk entries (`0x02014b50`) reading method, compressed/uncompressed sizes, name, local-header offset; walk the local header (`0x04034b50`) for the data offset; support methods 0 and 8; match by basename; bound uncompressed Header (`≤ 64 KiB`), Input Log (`≤ 64 MiB`), entry count (e.g. `≤ 64`), and total; refuse ZIP64/encrypted/unsupported methods by name. Zip bomb is bounded by the declared uncompressed size cap plus the actual decode length. `[ASSUMED: the concrete reader shape — Claude's discretion D-42; the container facts are VERIFIED]`

---

### 6. Existing runner seams (exact anchors)

**The struct the recorder fills.** `schway__movie` (`runner/movie.h:45-65`) contains `schway__input_movie events; /* reusable by schway__inputs_apply_frame */` (line 59), plus profile, identity, frames, stop, lag array, and hash strings. The recorder wraps an input schedule; importers should produce only the `schway__input_movie` and let `runner_record_movie` fill the rest. `[VERIFIED: runner/movie.h:45-65; runner/main.c:3276-3281]`

**Exported shared grammar (reuse these):**
- `int schway__inputs_parse_line(char *text, uint32_t number, schway__input_event *event, int *present, const char **reason);` (`runner/inputs.h:46-49`) — the single parser both readers use. `[VERIFIED: runner/inputs.h:46-49; runner/inputs.c:172-251]`
- `size_t schway__inputs_format_line(char *out, size_t capacity, const schway__input_event *event);` (`runner/inputs.h:53-56`) — inverse; used by `schway__movie_format` (`runner/movie.c:1067-1130`). `[VERIFIED: runner/inputs.h:53-56; runner/inputs.c:567-607]`
- `schway__inputs_same` (`runner/inputs.h:51-52`) — used for conflict/delta comparisons. `[VERIFIED: runner/inputs.h:51-52; runner/inputs.c:253-266]`
- `schway__inputs_apply_frame` (`runner/inputs.h:60-62`; `runner/inputs.c:485-510`) — applies events with `frame <= current` and holds the snapshot. Delta emission is therefore valid. `[VERIFIED: runner/inputs.c:485-510]`

**Option table shape and mutual exclusion** (`runner/main.c`):
- `options` struct fields adjacent to `const char *inputs;` at `runner/main.c:422`; add `import_bk2`/`import_pjm`. `[VERIFIED: runner/main.c:407-424]`
- Option cases beside `--inputs`/`--record-movie`/`--replay-movie` at `runner/main.c:743-768`. `[VERIFIED: runner/main.c:743-768]`
- The input-source exclusivity block is in `validate_options`: `--replay-movie` refuses `--inputs` at `runner/main.c:1216-1226`. Extend it so `--inputs`, `--import-bk2`, `--import-pjm` and `--replay-movie` are pairwise exclusive, and add imports to the `--probe` refusal lists (`runner/main.c:1175,1196`). `[VERIFIED: runner/main.c:1175-1226]`
- Load happens in `run()`, beside the `--inputs` load at `runner/main.c:2324-2352`, before `schway_create` at `runner/main.c:2585`. That is the "pure translation before the instance" point. `[VERIFIED: runner/main.c:2324-2352,2585]`
- The loop applies via `if (opt->inputs != NULL || opt->replay_movie != NULL)` at `runner/main.c:2931`; the source pointer is chosen at `runner/main.c:2898-2899`; lag printing at `runner/main.c:3266`; recording uses the consumed prefix at `runner/main.c:3276-3281`. Every one needs the import flags added. `[VERIFIED: runner/main.c:2898-2899,2931,3266,3276-3281]`

**Exit status.** `runner/exit_status.h:9`:
`SCHWAY__EXIT_HANG = 8, SCHWAY__EXIT_MOVIE = 9, SCHWAY__EXIT_UNSUPPORTED = 77`
`[VERIFIED: runner/exit_status.h:9]` The quality gate at `runner/main.c:2362-2372` maps `SCHWAY__MOVIE_INVALID → 9`, `IO/MEMORY → 1`; copy that mapping. `[VERIFIED: runner/main.c:2355-2380]`

**Test registration and sorted inventory.**
- `tests/runner/inventory.txt` header: “name<TAB>labels, labels sorted and comma-separated, lines sorted in byte order.” `[VERIFIED: tests/runner/inventory.txt:1]`
- Names exist per case, e.g. `runner.movie.record`, `runner.movie.replay`; add e.g. `runner.import.bk2`, `runner.import.pjm`, `runner.import.savestate`, `runner.import.controller`, `runner.import.format` in sorted position. `[VERIFIED: tests/runner/inventory.txt:47-57]`
- Registration uses `schway_add_test(NAME ... COMMAND ... LABELS ... TIMEOUT ...)`, with case scripts dispatched by `-DCASE=`; the movie cases are at `tests/runner/tests.cmake:3683-3715`. `[VERIFIED: tests/runner/tests.cmake:3683-3715; cmake/SchwaystationTests.cmake:20-36]`
- The inventory check compares registered tests (name+labels) exactly against the union of `tests/<dir>/inventory.txt` and fails on missing/unexpected/unsorted. `[VERIFIED: cmake/SchwaystationTests.cmake:39-80; tests/cmake/inventory.cmake:1-40]`
- Python is already a fixture-generation dependency for runner cases (`-DPYTHON3=${Python3_EXECUTABLE}`), so generating a BK2 with Python's `zipfile`/`struct` is consistent with existing tests. `[VERIFIED: tests/runner/tests.cmake:37,3345-3368]`

**Docs:** add `--import-bk2`/`--import-pjm` rows to the Options table (`docs/runner.md:31-69`), the usage text (`runner/main.c:161-199`), the input/movie sections, and the exit-status table stays as is because 9 already says “a movie file was rejected”. `[VERIFIED: docs/runner.md:33-69,843-853; runner/main.c:161-199]`

---

### 7. The sync oracle

`tests/fixtures/playable.inputs` is an 8-record digital schedule: neutral at frame 1, Cross at 520/550/580/640/670/700/730 with releases. `[VERIFIED: tests/fixtures/playable.inputs; tests/fixtures/manifest.txt:8-9]`
`tests/fixtures/playable.xml` builds the `playable.bin/.cue` disc fixture; `tests/fixtures/tests.cmake:662` also builds `playable.exe` from `playable.asm`. The hosted RetroArch lane runs the disc with `--boot full --frames 1501 --inputs tests/fixtures/playable.inputs --hash-audio` (`tests/retroarch/action.yml:24-27`), and the runner produces the reference hashes. `[VERIFIED: tests/retroarch/action.yml:24-27; tests/fixtures/tests.cmake:662; tests/retroarch/run_retroarch.cmake:310-326]`

What a generated-fixture import test can assert, without retail bytes:
- Generate a BK2 (zip of `Header.txt` + `Input Log.txt`, Gamepad/Standard, 1501 frames encoding the `playable.inputs` snapshots) and a PJM (header version 2, power-on, Standard code 04, empty chunks, 1501 two-byte records plus control bytes).
- Run native: `--exe <playable.exe> --frames 1501 --inputs tests/fixtures/playable.inputs --hash --hash-audio`.
- Run import: same but `--import-bk2 <gen>` / `--import-pjm <gen>`.
- Require identical frame and audio hashes; optionally `--record-movie` from the import run and `--replay-movie` it, requiring the same hashes (D-02).
- Separate refusal cases: a PJM with flag bit 1 set and a BK2 with `Core.bin.zst`/`CoreText.txt` → exit 9 and a message matching a tolerant `savestate` regex; a PJM with port type `01` → exit 9 and a message naming `01`/`mouse`; a BK2 with an unknown LogKey token → exit 9 naming the token.
- A small synthetic analog case (e.g. 4 frames with known axis values) asserts the imported `schway_input` equals the same values parsed from an equivalent `--inputs` line; `--hash-state` can observe the latched controller state.

`--exe` avoids BIOS/disc and is faster and deterministic; the disc path is not needed for the gate. `[ASSUMED: the exe fixture is a faithful whole-game reference; VERIFIED that playable.exe is built and playable.inputs is the reference schedule]`

---

## Standard Stack

### Core
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| C17 runner modules | repo | importer, parsing | Existing style and build. |
| `host/miniz/miniz_tinfl.c` | vendored (MIT) | raw DEFLATE for BK2 entries | Already used for PBP; no new dependency. |
| `runner/inputs.c` grammar | repo | canonical snapshot parsing/formatting | Single source of truth for glyphs and axis order. |
| `runner/movie.c` v1 writer/reader | repo | record/replay and identity | The published output contract. |

### Supporting
| Library | Purpose | When to Use |
|---------|---------|-------------|
| Python 3 `zipfile`/`struct` | generate BK2/PJM test fixtures at build/test time | Tests only; never a runtime dependency. |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| New zip library | vendored tinfl | A new dependency violates the project's minimal-tree rule; tinfl suffices for DEFLATE/STORED. |
| Hand-filled `schway_input` | `schway__inputs_parse_line` | Hand-filling risks the RX/RY/LX/LY vs LX/LY/RX/RY order and skips validation. |
| Fixed LogKey column indices | Name-based mapping | BizHawk's Octoshock/Nymashock names and controller sets differ; names are the stable contract. |

**Installation:** none.

**Version verification:** no new packages. BizHawk and PSXjin are read-only format references, not dependencies.

---

## Package Legitimacy Audit

No external package is installed by this phase. The only third-party code touched is the already-vendored `host/miniz/miniz_tinfl.c` (MIT), whose notice is already recorded and whose build is already wired.

| Package | Registry | Age | Downloads | Source Repo | Verdict | Disposition |
|---------|----------|-----|-----------|-------------|---------|-------------|
| (none new) | — | — | — | — | — | — |

**Packages removed due to [SLOP] verdict:** none.
**Packages flagged as suspicious [SUS]:** none.

---

## Architecture Patterns

### System Architecture Diagram

```
--import-bk2 FILE ──► import_bk2() ──┐
                                     ├─► schway__input_movie (events, frames)
--import-pjm FILE ──► import_pjm() ──┘            │
                                                 ▼
                              run(): before schway_create()
                                                 │
                              input_source = &imported (like --inputs)
                                                 ▼
                         for frame n: apply events (frame <= n)
                                                 │
                        ┌────────────────────────┼────────────────────────┐
                        ▼                        ▼                        ▼
                 schway_run_frame          --record-movie           --hash/--hash-audio
                        │                        │                        │
                        ▼                        ▼                        ▼
                 lag accounting          schway-movie 1 text      frame/audio/state hashes
                                                 │
                                                 ▼
                                          --replay-movie (same hashes)
```

### Recommended Project Structure
```
runner/
├── import.c        # BK2 zip + PJM binary readers; shared mnemonic/axis mapping
├── import.h        # schway__import_bk2 / schway__import_pjm / status
├── inputs.c        # unchanged shared grammar
├── inputs.h        # unchanged
├── movie.c/.h      # unchanged writer/reader
└── main.c          # option table, exclusivity, load-before-instance, loop source
tests/runner/
├── test_import.c   # direct unit tests (needs tinfl include/link)
├── tests.cmake     # CASE handlers + schway_add_test registrations
└── inventory.txt   # sorted names
docs/runner.md      # option rows, import semantics, mnemonic/axis tables, refusals
```

### Pattern 1: Translate to a canonical script line, then parse it
**What:** For every source frame, build `"<n> p1=<device>:<glyphs>:<lx>,<ly>,<rx>,<ry> p2=..."` and call `schway__inputs_parse_line` in place.
**When to use:** Every emitted controller event.
**Why:** It reuses glyph validation, duplicate detection, axis-range checks, and — critically — the lx,ly,rx,ry → RX,RY,LX,LY reorder.
**Example:**
```c
/* canonical line; axes in script order lx,ly,rx,ry */
unsigned n = snprintf(line, sizeof line,
    "%u p1=dualshock:%s:%u,%u,%u,%u p2=.", frame, glyphs, lx, ly, rx, ry);
schway__input_event event;
int present = 0;
const char *reason = NULL;
if (!schway__inputs_parse_line(line, frame, &event, &present, &reason)) return refuse(reason);
if (present) emit(event);
```
(Source: `runner/inputs.c:172-251`; `runner/inputs.h:46-49`.)

### Pattern 2: Delta emission
**What:** Emit an event for frame 1 and thereafter only when the snapshot differs from the previous one (compare with `schway__inputs_same`).
**When to use:** Both importers.
**Why:** `schway__inputs_apply_frame` holds the last snapshot; a delta keeps the event array and the recorded body small and canonical, exactly like `--inputs`. Always emit frame 1 to establish device/axis defaults.
**Example:** see `runner/inputs.c:485-510` and `runner/main.c:2931-2935`.

### Pattern 3: Pre-instance gate
**What:** Read, validate and convert the whole file, then hand the schedule to the loop.
**When to use:** Always.
**Why:** Matches `schway__movie_load` and guarantees "refuse before frame one".
**Example:** `runner/main.c:2324-2352` (inputs/replay load) before `runner/main.c:2585` (`schway_create`).

### Anti-Patterns to Avoid
- **Reading the per-frame boolean character as a mnemonic.** BizHawk only tests `!= '.'`; the character is cosmetic. Map the LogKey name instead.
- **Filling `schway_input.axes` directly in lx,ly,rx,ry order.** The struct is RX,RY,LX,LY. Use the parser.
- **Hard-coding PJM header length at 0x38.** It is `0x34 + authorLength`; use the controller-data offset.
- **Assuming BK2 entry paths are top-level.** Unix-created zips prefix `BizState/`; match basenames.
- **Assuming the savestate is only the header flag.** BK2's authoritative signal is the `Core*` entry; PJM's is flag bit 1.
- **Trusting zip sizes or emitting one event per frame for 1M frames.** Bound sizes and emit deltas.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| DEFLATE | a new inflater | vendored `tinfl` | MIT, already built, already linked. |
| Input grammar / glyph validation | another parser | `schway__inputs_parse_line` | Duplicate-detection, axis order and error text already correct. |
| Axis reorder | manual index copy | `schway__inputs_parse_line` | Prevents the RX/RY/LX/LY swap. |
| Movie output | a new serializer | `--record-movie` + `schway__movie_format` | Published `schway-movie 1` contract; replay already proves it. |
| Frame loop / lag / hashes | a second executor | existing loop | D-01's costly reversal. |
| Exit-status mapping | new codes | `SCHWAY__EXIT_MOVIE` (9) | Documented and tested. |

**Key insight:** This phase is a parser and a table. Every execution concern already has one owner; the importers must terminate at the `schway__input_movie` boundary.

---

## Common Pitfalls

### Pitfall 1: Off-by-one frame mapping
**What goes wrong:** The run desyncs at the first input change.
**Why it happens:** Source frame 0 (BizHawk/PSXjin) is the first input; our first latch is frame 1 and `--inputs` frame numbers are one-based.
**How to avoid:** Emit `event.frame = source_index + 1`; test the first changed frame explicitly.
**Warning signs:** Native and imported hashes match until the first button edge.

### Pitfall 2: Axis XY order
**What goes wrong:** Analog input is mirrored/rotated.
**Why it happens:** Struct order is RX,RY,LX,LY; script order is LX,LY,RX,RY.
**How to avoid:** Build a script line and parse it; compare an analog unit case to the same line loaded via `--inputs`.
**Warning signs:** Only analog games diverge; digital titles sync.

### Pitfall 3: BK2 zip path prefix
**What goes wrong:** “Input Log.txt not found” on a valid BK2.
**Why it happens:** Unix hosts write `BizState/Input Log.txt`.
**How to avoid:** Compare basenames, not full paths.

### Pitfall 4: Savestate detection too narrow
**What goes wrong:** A savestate-anchored BK2 is imported and produces a wrong run.
**Why it happens:** `StartsFromSavestate` is only a convenience property.
**How to avoid:** Refuse when `Core.bin`, `Core.bin.zst`, or `CoreText.txt` is present, regardless of the header flag; PJM bit 1.
**Warning signs:** Missing refusal test.

### Pitfall 5: 16-bit vs 8-bit BK2 axes
**What goes wrong:** Old movies read near-center or saturated.
**Why it happens:** BizHawk < 2.9 used 0–65535; ≥ 2.9 uses 0–255.
**How to avoid:** Per-column width detection (any value > 255 ⇒ 0–65535) and the documented scaling formula.
**Warning signs:** All axis values from an old movie look like tiny deflections.

### Pitfall 6: Unbounded decompression
**What goes wrong:** A hostile BK2 zip bomb exhausts memory before validation.
**Why it happens:** Trusting the central directory or allocating the declared size without a cap.
**How to avoid:** Cap Header (64 KiB), Input Log (64 MiB), entry count, and reject ZIP64/encrypted/unsupported methods.
**Warning signs:** No size caps in the reader.

### Pitfall 7: Forgetting the other option paths
**What goes wrong:** Import works but `--record-movie`, `--input-display`, lag printing or `--probe` exclusivity misbehaves.
**Why it happens:** The existing conditions check only `opt->inputs` and `opt->replay_movie`.
**How to avoid:** Audit every `opt->inputs != NULL` site in `runner/main.c` (lines 2931, 3266, 3276) and add the import flags; update the load/source pointer at 2898.

### Pitfall 8: Unsupported device silently mapped
**What goes wrong:** A Mouse/Negcon/GunCon/Analog-Joystick movie produces a plausible but wrong run.
**Why it happens:** Treating the 6-byte analog record as DualShock.
**How to avoid:** Refuse by device/type code before reading frames; name the code.

---

## Code Examples

### Load and validate beside `--inputs`
```c
schway__input_movie imported;
memset(&imported, 0, sizeof imported);
if (opt->import_bk2 != NULL || opt->import_pjm != NULL) {
    schway__movie_error error;
    memset(&error, 0, sizeof error);
    schway__import_status s = opt->import_bk2 != NULL
        ? schway__import_bk2(opt->import_bk2, &imported, &error)
        : schway__import_pjm(opt->import_pjm, &imported, &error);
    if (s != SCHWAY__IMPORT_OK) {
        /* print like schway__movie_load: path, line, message */
        return s == SCHWAY__IMPORT_INVALID ? SCHWAY__EXIT_MOVIE : SCHWAY__EXIT_FAILURE;
    }
}
```
(Source: the `schway__movie_load` pattern at `runner/main.c:2355-2380`.)

### Select the input source
```c
const schway__input_movie *input_source =
    opt->replay_movie != NULL ? &replay.events :
    (opt->import_bk2 != NULL || opt->import_pjm != NULL) ? &imported :
    &movie;
int have_input_source = opt->inputs != NULL || opt->replay_movie != NULL ||
                        opt->import_bk2 != NULL || opt->import_pjm != NULL;
```
(Source: `runner/main.c:2898-2899`, `2931`, `3266`, `3276`.)

### Refusals that name the reason
```c
if ((pjm.flags & 0x0002u) != 0u)
    return invalid(error, 0, "the movie starts from a savestate and cannot be imported");
if (port_type != 4u && port_type != 7u)
    return invalid(error, 0, "unsupported PJM controller type 0x%02x", port_type);
if (bk2_has_state_entry)
    return invalid(error, 0, "the movie starts from a savestate and cannot be imported");
```
(Source: PJM spec bit 1; `Bk2Movie.IO.cs`/`BinaryStateLump.cs`; `runner/main.c:2355-2380`.)

---

## Testing (rule 5; nyquist_validation is false, so no Validation Architecture section)

| Behavior | Test type | Where |
|---|---|---|
| PJM header/flags/savestate refusal | unit | `tests/runner/test_import.c` (direct) |
| PJM controller codes refused by name | unit | same |
| BK2 zip entries (stored + deflated, top-level + `BizState/`) | unit | same |
| BK2 LogKey name mapping (Nymashock + Octoshock + console) | unit | same |
| Unknown token refused by name | unit | same |
| 1:1 frame offset and delta emission | unit | same |
| Analog 0–255 identity and 0–65535 scaling | unit | same |
| BK2 whole-game sync vs native `--inputs` | e2e | `tests/runner/tests.cmake` CASE |
| PJM whole-game sync vs native `--inputs` | e2e | same |
| `--record-movie` + import then `--replay-movie` same hashes | e2e | same |
| Mutual exclusion (`--inputs`, `--replay-movie`, each other) | integration | `-DCASE=` usage case |
| BK2/PJM savestate refusal names the reason | integration | exit 9 + tolerant regex |

Every new test name goes into `tests/runner/inventory.txt` in sorted byte order with sorted comma-separated labels, and is registered with `schway_add_test`. `[VERIFIED: tests/runner/inventory.txt:1; cmake/SchwaystationTests.cmake:20-80]`

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|---|---|---|---|
| Octoshock PSX mnemonics (`P1 LStick X`, `P1 Up`) | Nymashock mnemonics (`P1 Left Stick Left / Right`, `P1 D-Pad Up`, `P1 △`) | BizHawk 2.9 / PR #3093 | Support both by name; current core is Nymashock. |
| Nymashock 16-bit stick axes (0–65535) | 8-bit (0–255) | BizHawk 2.9, issue #3528 | Width-detect or version-gate; current matches ours. |
| `.bkm` movies | `.bk2` zip | BizHawk 1.7.2+ | Out of scope. |

**Deprecated/outdated:** none relevant.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | The `playable.exe` route is an acceptable whole-game sync oracle (vs the disc route). | §7 | If the gate must use the disc, add BIOS + fixtures and a longer test. |
| A2 | Frame offset is exactly +1 (source index 0 → our frame 1). | §1, §2, Pitfall 1 | Off-by-one desync; pin with a dedicated first-edge test and a real BK2 if available. |
| A3 | Current BK2 DualShock axes are 0–255; older movies may be 0–65535, handled by width detection. | §4 | Wrong scaling on old movies; keep the version/width note in docs. |
| A4 | LogKey group order is console, P1, P2; names may or may not carry the `P1 ` prefix. | §3 | Misassigned ports; strip optional prefixes and use position. |
| A5 | BK2 savestate entries are named `Core.bin`/`Core.bin.zst`/`CoreText.txt`. | §2 | Missed savestate refusal; also honour the header flag. |
| A6 | Supporting Octoshock mnemonics is in scope (the phase says “BizHawk's PSX core”, current = Nymashock). | §3 | Extra table; refusing Octoshock would exclude older movies. |
| A7 | Text-format PJM (flag bit 6) can be refused by name rather than parsed. | §1 | A valid text PJM would be rejected; the layout is pinned if the planner chooses to support it. |
| A8 | Console controls (Reset/Power/tray/disc index) may be recognised and ignored when inactive, refused when active. | §3 | A movie using lid/disc controls is refused rather than imported; optional lid mapping mitigates. |

**If this table is empty:** not applicable.

---

## Open Questions (RESOLVED)

1. **Does the whole-game oracle run the disc or the exe?**
   - What we know: `playable.exe` is built and `playable.inputs` is the reference schedule; the RetroArch lane uses the disc.
   - What's unclear: whether the phase gate should match the disc lane exactly.
   - Recommendation: use `--exe playable.exe` for a fast, BIOS-free, deterministic gate; record the disc route as the existing integration lane, not a new gate.
   - **RESOLVED:** the phase gate uses `--exe playable.exe` (plans 23-01 and 23-02); the disc lane stays the existing integration lane and is not duplicated as an import gate.

2. **Should `--frames` be required with an import, or default to the movie length?**
   - What we know: D-01 says behave like `--inputs`; `--inputs` requires `--frames` unless `--exe`/`--bios` supplies the 600 default.
   - What's unclear: whether convenience justifies taking the length from the file.
   - Recommendation: keep `--inputs` semantics (explicit `--frames`); the importer still validates the whole file. Document that records past `--frames` are validated but not applied.
   - **RESOLVED:** keep `--inputs` semantics with an explicit `--frames`; the importer validates the whole file and applies only records up to the requested frame count (plans 23-03 and 23-04).

3. **Text PJM.**
   - What we know: the layout is pinned from source (15/33/12-byte records, 4-byte control field).
   - What's unclear: whether the criterion expects text PJM.
   - Recommendation: implement binary (the documented and common path); if budget allows, add the text parser using the pinned layout; otherwise refuse by name.
   - **RESOLVED:** parse only the binary layout and refuse a text-format PJM by name, naming `text` (plans 23-01 and 23-03).

4. **Lid/disc console controls.**
   - What we know: both formats carry them; our grammar supports `lid=`/`disc=`.
   - Recommendation: refuse non-zero control/console activity by name in the first implementation; add toggle tracking as a follow-on if a real movie needs it.
   - **RESOLVED:** recognise the console controls, ignore them when inactive, and refuse any active value naming the control (plans 23-02 and 23-03).

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|---|---|---|---|---|
| C17 compiler | build | ✓ | Apple clang 21.0.0 | CI matrix toolchains |
| CMake | build/tests | ✓ | 4.4.3 (presets require the repo minimum) | CI image |
| Python 3 | generated BK2/PJM fixtures | ✓ | 3.15.2 | C-generated fixtures (more code) |
| `playable.exe` fixture | sync oracle | built by `schway__fixture` | — | disc path needs BIOS |
| tinfl (vendored) | BK2 DEFLATE | ✓ | vendored MIT | — |

**Missing dependencies with no fallback:** none.
**Missing dependencies with fallback:** Python 3 (C fixture generator), playable disc (exe route).

---

## Security Domain

`security_enforcement` is not disabled in `.planning/config.json`, so this section applies. The importer parses hostile input on the host (not the core); no network, no writes, no environment reads.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---|---|---|
| V2 Authentication | no | — |
| V3 Session Management | no | — |
| V4 Access Control | no | — |
| V5 Input Validation | yes | bounded parsers: fixed signature/version, size caps, entry-count caps, integer-overflow checks, method allow-list (0/8), no path extraction |
| V6 Cryptography | no | no crypto in this phase (SHA-256 only via existing movie path) |

### Known Threat Patterns for a movie importer

| Pattern | STRIDE | Standard Mitigation |
|---|---|---|
| Zip bomb / decompression bomb | Denial of service | cap declared and actual uncompressed sizes; cap entry count; reject ZIP64/encrypted |
| Malformed lengths/offsets in the zip | Tampering | bounds-check EOCD/central/local headers against file size; reject on inconsistency |
| PJM offsets/frame count overflow | Tampering | validate `0x34 + authorLength`, offset ordering, `totalFrames × bytesPerFrame` against file size with overflow checks |
| Path traversal | Tampering | never extract to disk; match basenames in memory |
| Hostile text (BK2) | Tampering | ASCII/UTF-8 validation, line length caps, integer parse bounds, unknown token refusal |
| Unbounded allocation | DoS | frame cap (≤ 1,000,000), delta emission, MEMORY → exit 1 |

---

## Sources

### Primary (HIGH confidence)
- TASVideos BK2 Format, last edited 2023-10-19, accessed 2026-12-15 — https://tasvideos.org/BizHawk/BK2Format
- TASVideos PSXjin PJM, last edited 2015-07-25, accessed 2026-12-15 — https://tasvideos.org/EmulatorResources/PSXjin/PJM
- BizHawk source at `fc90c78bc63a41b6af394e32d019d0e15d04c4d3` (2026-12-10): `Bk2Header.cs`, `Bk2Movie.InputLog.cs`, `Bk2Movie.IO.cs`, `Bk2Controller.cs`, `Bk2LogEntryGenerator.cs`, `BinaryStateLump.cs`, `ZipStateSaver.cs`, `FrameworkZipWriter.cs`, `Nymashock.cs`, `PSXSchema.cs`, `HeaderKeys.cs`, `CoreNames.cs` — https://github.com/TASEmulators/BizHawk
- PSXjin source at `534fd3856913c3198e649806a91db5c232e4d34a` (2013-11-04), movie reader/writer only: `psxjin/movie.cpp`, `movie.h`, `PsxCommon.h`, `PSEmu_Plugin_Defs.h` — https://github.com/Nitrofski/psxjin
- In-repo sources quoted in the sections above (`runner/inputs.c`, `runner/movie.h`, `runner/main.c`, `runner/exit_status.h`, `include/schwaystation.h`, `cmake/Miniz.cmake`, `cmake/DiscTargets.cmake`, `host/pbp_inflate.c`, `tests/runner/*`, `docs/runner.md`).

### Secondary (MEDIUM confidence)
- TASVideos topic 23847 (Octoshock↔Nymashock input conversion, axis ×256 and neutral) — https://tasvideos.org/Forum/Topics/23847
- BizHawk issue #3528 (Nymashock analog range change) and BizHawk 2.9 changelog.
- `replayr` BK2/PJM reader docs (cross-check of LogKey and header fields).

### Tertiary (LOW confidence)
- None used as a basis for a locked decision; the version-dependent analog-width rule is the only inference and is stated as an explicit rule/test.

---

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — no new dependencies; vendored tinfl and the runner seams are read directly.
- Architecture: HIGH — the input-source seam and load-before-instance pattern are explicit in `runner/main.c`.
- PJM facts: HIGH — official spec plus the reader/writer source agree.
- BK2 container/lump facts: HIGH — official spec plus current BizHawk source agree.
- BK2 mnemonic table: MEDIUM — current source is authoritative for both cores, but mnemonic spellings have drifted across versions and some names are built dynamically.
- Analog width across versions: MEDIUM — current source says 0–255, documentation of the pre-2.9 range says 0–65535; the width-detection rule covers both but needs a test.

**Research date:** 2026-12-15
**Valid until:** ~2027-01-14 (format stable; BizHawk mnemonic spellings may drift).
