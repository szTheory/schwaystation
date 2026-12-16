# Importing BK2 and PJM movies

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

An import is exclusive with `--inputs` and with `--replay-movie`: exactly one input source may be given.

## BK2 movies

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
before a port control is looked up. The button names map onto the [input-script](runner.md#input-scripts)
glyphs:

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

## PJM movies

A PJM starts with a fixed little-endian header. Its records begin at the controller-data offset at `0x02C`,
which is authoritative; the header itself is `0x34` bytes plus the author-name length. Only version 2 binary
is accepted. The controller types are `0x04` Standard (a 2-byte button mask per frame), `0x07` Analog (a
2-byte mask followed by four 0..255 axes: left X, left Y, right X, right Y, centre 128) and `0x08` None (no
bytes). Any other controller type is refused naming its code. One control byte follows all ports in each
frame record; any non-zero control byte is refused naming the first set function. The savestate flag, a
non-zero savestate offset and the text-format flag are each refused by name. A button mask with the undefined
byte-0 bits 1 or 2 set is refused by name.

## Analog rescale

The rescale is stated once, for both formats:

```text
out = clamp((in * 255 + maximum / 2) / maximum, 0, 255)
```

The arithmetic is integer with round-half-up, and the clamp is by construction. A column whose values never
exceed 255 is a 0..255 column, for which the formula is the identity. A column is treated as 0..65535 when any
value in it exceeds 255, which covers BK2 movies recorded before BizHawk 2.9.

## Examples

```sh
schwaystation-run --exe playable.exe --frames 1501 --import-bk2 run.bk2 --hash --hash-audio
schwaystation-run --exe playable.exe --frames 1501 --import-pjm run.pjm --record-movie run.movie
```

## Optional owner-media check

A retail TASVideos BK2 can be tried against the owner's own matching disc and BIOS, but that is an optional
one-off with owner media and is not part of the automated gate. The automated sync proof uses the generated
`playable` fixture.
