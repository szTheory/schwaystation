# Timing block

`schwaystation-run --bench N --timing` adds a four-line block to the [bench report](runner.md#bench-report)
that measures emulated work and effective speed, not only host frame time. It is additive: `--bench N` without
`--timing` prints the documented nine lines and nothing else. `--timing` without `--bench` is a usage error and
runs no frame.

The host frame times in the nine-line report answer "how long did this machine take?". The timing block answers
"how much console time did that work buy, and how fast was the emulator relative to the console?" The two are
independent: a build can be fast on the host and still advance the guest more slowly than console speed, or the
reverse.

## The block

The four lines follow `max_rss_kib`, in this order, one whole number each:

```text
ticks_total 16986120
ticks_per_frame 566204
emulated_us_per_frame 16718
speed_permille 1000
```

| Key | Value |
|---|---|
| `ticks_total` | emulated ticks advanced over all timed frames |
| `ticks_per_frame` | the rounded average ticks per frame, from `schway_run_result.ticks` |
| `emulated_us_per_frame` | one frame's emulated time in microseconds, from the core's frame-rate rational |
| `speed_permille` | emulated time divided by measured host time; `1000` is console speed |

`ticks_total` and `ticks_per_frame` come from the core's own counter. Each timed frame's `schway_run_result.ticks`
is cumulative since power-on, so the runner subtracts the previous value and adds the difference. The average is
rounded to nearest, not truncated.

`emulated_us_per_frame` uses the core's `fps_num`/`fps_den` rational, read once before the first frame. It is
never a nominal broadcast rate: NTSC reports `16718` and PAL reports `20102` microseconds. `speed_permille` is
the whole block's emulated microseconds multiplied by 1000 and divided by the measured host microseconds. With
`1000` the run took exactly as long as the console would have; `500` means it ran at half console speed; a value
above `1000` means the host is faster than the console and the frontend, not the core, must pace it.

Every value is an integer. The runner uses 64-bit intermediates, guards zero frames and a zero frame rate, and
saturates each reported value at `UINT32_MAX`. A block that cannot be derived reports zeros.

## Example

```sh
schwaystation-run --bench 600 --timing
schwaystation-run --bios ./openbios.bin --disc ./game.cue --bench 600 --timing
```

The same block is printed for a BIOS-disc run: the derivation path is the same one the built-in test card uses.
The block is a measurement, not a contract on the guest: hashes are unchanged, and `--timing` changes nothing
the core sees.
