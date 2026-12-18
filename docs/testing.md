# Testing

Last updated 2026-12-05.

Every check CI runs, a contributor can run with one command. This page covers that command, the lanes, the test
inventories, how to add a test, the negative controls, the budgets and the performance gate.

## The entry point

```sh
cmake --workflow --preset ci
```

It needs CMake 4.3 or later (the presets' minimum; the library alone configures with 3.25), Ninja and a C and
C++ compiler. The workflow configures into `build/ci` (Release, warnings as errors, macOS deployment target 10.13),
builds, and runs every test except those labelled `release`, writing `build/ci/junit.xml`. The `release` tests
check the packaged archives and run after the package step, with `ctest --preset ci-release`.
For command-line usage and runner options, see the [runner guide](runner.md).

`ctest --test-dir build/ci -R <regex> --output-on-failure` reruns part of the suite after a build;
`ctest --test-dir build/ci -L <label>` selects by label. `-L` takes a regular expression that matches anywhere in a
label, so `-L gte` would also select any longer label that contains it; write `-L '^gte$'`, `-L '^dma$'` and
`-L '^timers$'` to select exactly one.

Test presets stop scheduling new tests after the first failure. A green run still covers its full selected
inventory; a red run avoids spending time on unrelated checks after a blocking failure, while tests already
running are allowed to finish.

**Reconfigure after each commit.** Some checks read git's list of tracked files, and the runner's revision is
embedded when CMake configures. A new file is seen only once git tracks it, and `build.revision_matches_head`
fails when the embedded revision is not `git rev-parse HEAD`. After committing, rerun the whole workflow preset,
which reconfigures, rather than `ctest` alone.

## Lanes

Most lanes are one workflow preset, `cmake --workflow --preset <name>`, building into `build/<name>`. The hosted
WASI lane splits configure/build from test execution so it can measure the linked module and run a focused card
persistence preflight before the longer portable suite.

| Preset | What it proves | Inventory | Tests run |
|---|---|---|---|
| `dev` | A Debug build passes, for day-to-day work. | `ci` | all but `release` |
| `ci` | The workflow above. Every Linux and macOS leg runs it. | `ci` | all but `release` |
| `ci-msvc` | The same with MSVC and the static C runtime. | `ci` | all but `release` |
| `hygiene` | The repository is clean: tree scan, BIOS and executable bytes, the integer-only text scan, titles, the publish script, the workflow's timeouts and action pins, and the repository-check line budget. | `hygiene` | `hygiene` |
| `asan` | No memory or undefined-behaviour fault, with clang-21's AddressSanitizer and UndefinedBehaviorSanitizer; any finding stops the test. | `ci` | all but `abi` and `release`, whose binary-shape checks the instrumentation changes |
| `fuzz` | The executable loader and twelve parser campaigns, built with clang-21, AddressSanitizer and UndefinedBehaviorSanitizer. Configure and build only: the nightly job runs the binaries. | `asan` | none |
| `nofp` | The core uses no floating point: GCC's `-mgeneral-regs-only` rejects any floating-point type in it. | `nofp` | `abi` |
| `be32` | 32-bit PowerPC under `qemu-ppc`; checks hashes and `portable`. Same private CHD-on setup: broad excludes `libretro.host`/`libretro.input.movies`; media runs both. Merge JUnit against inventory. | `ci` | `portable` |
| `wasm32` | The same hashes in WebAssembly: clang-21 for `wasm32-wasi` (`cmake/toolchains/wasm32-wasi.cmake`) under the pinned wasmtime. CI runs `cmake --workflow --preset wasm32-build`, measures the linked module, then runs `ctest --preset wasm32-preflight` and the full `ctest --preset wasm32` suite. WASI cannot load a libretro core, so this lane builds none. | `wasm32` | `portable` |
| `nightly` | Runs all 55,000 public single-step vectors, ten GPU capture references, three GPU log predicates, the pinned SPU transfer guest, and CD-ROM/MDEC references. v1.0 verifies pinned 4-bit output and owned STR; exact 8-bit hardware and full external frame/movie conformance are unclaimed. | `nightly` | `gpu.reference.*`, `vectors.r3000.full`, `spu.reference.memory_transfer`, `cdrom.reference.*`, `mdec.reference.*` |
| `perf` | A Release build for the instructions-per-frame job. Configure and build only. | `ci` | none |

The `gte`, `dma` and `timers` directories are in the `ci`, `asan` and `wasm32` inventories. The `nofp`,
`hygiene` and `nightly` inventories do not run them. Under `asan` the
register sweeps of `gte` and `dma` (`gte.regs.sweep`, `dma.regs.sweep`) are the bounds proof.

### MDEC acceptance and successor selectors

Phase 6 accepts deterministic integer decoding with the available verified
coverage: exact pinned `mdec.guest_4bit`, a separately named
`mdec.guest_8bit_regression` against a frozen implementation baseline, and the
existing direct status, colour, FIFO, packing, bounds and display model checks.
The original 8-bit hardware bytes remain pinned evidence; their 16-pixel
mismatch is not reclassified as a passing hardware comparison. The status guest
requests 7,680,000 delay cycles against the fixed 4,915,200-cycle cap. Compressed
input preflight verifies the complete frame source (300 macroblocks) and movie
first frame (240 macroblocks). Earlier 296/162 counts were decoder output
progress, not source coverage. Their full guest output remains unresolved; the
frame display probe fails the existing pixel comparison, while movie DMA1 has
no corresponding hardware capture. Exact 8-bit rounding and full external
frame/movie conformance are not claimed. The complete owned `disc_boot` STR route and raw
MDEC hash before DMA1 reordering passed; see the
[v1.0 milestone audit](../.planning/milestones/v1.0-MILESTONE-AUDIT.md).

Plan 06-43 registered these selectors. The MDEC model label passed 12/12, the
nightly MDEC reference label passed 12/12, and the same 12 MDEC name/label rows
were checked in normal nightly, MDEC-only and CD-ROM-only configurations. The
CD-ROM-only configuration keeps placeholder registrations and does not fetch
the unselected MDEC corpus. Phase 6's local and hosted acceptance passed under
the approved scope; DISC-03 is complete, with MDEC evidence limits recorded in
the audit. Main-CI MDEC gates retain the direct model controls and exact 4-bit
guest while adding `mdec.input_coverage` and `mdec.guest_8bit_regression`.
Nightly media checks retain `mdec.reference.4bit`,
`mdec.reference.8bit_regression`, `mdec.reference.color_assets`,
`mdec.reference.color_controls` and `mdec.reference.controls`; the old full
image selectors become `mdec.reference.coverage_frame15`,
`mdec.reference.coverage_frame24`, `mdec.reference.coverage_movie15` and
`mdec.reference.coverage_movie24`. The preflight and budget controls are
`mdec.reference.input_preflight`, `mdec.reference.coverage_controls` and
`mdec.reference.status_budget`. The model inventory keeps `mdec.status`,
`mdec.bounds`, `mdec.color`, `mdec.display`, `mdec.fifo`, `mdec.stream`,
`mdec.vectors` and `mdec.words`. Full external frame/movie output is not
claimed; the complete owned STR integration is verified.

### SPU audio evidence

Audio checks cover named hardware transfer cases, cited noise/reverb facts, authored PCM/BRR regressions, runner
hashes and batch/single callback parity. The required RetroArch smoke uses generated inputs and isolated frontend
directories; see [playability-testing.md](playability-testing.md). Model digests are regressions, not a complete
silicon waveform or retail compatibility claim.

`spu.reference.memory_transfer` checks seven named hardware cases. `spu.noise` follows the cited
[psx-spx noise update](https://github.com/psx-spx/psx-spx.github.io/commit/3717718f642ce2ca9ff590b65918fb3a46279cc4);
`spu.reverb` checks delay, channel alternation and saturation against the
[SCPH-1001 measurement](https://github.com/psx-spx/psx-spx.github.io/commit/a37f2fec163e149f4e3e39599eb43c65c21181a8),
with exact stage rounding unresolved. `spu.fixture` checks pair counts, ENVX and guest frame against an authored
BRR replay; its digest and the frame-600 lane hashes are deterministic model regressions.

`libretro.frame_budget.recovery` and `libretro.frame_budget.repeated` use an authored guest with no BIOS or retail
media. Incomplete calls must advance reset/progress state without advancing the frame or delivering video/audio
callbacks. After an owned RAM-mailbox release, the same guest restores display and SPU output. Each completed
reference frame drains `schway_get_audio` with `info.max_audio_frames` on the module's frame schedule and compares
all pair counts and PCM exactly, including retained silence. The first two recovered callbacks are nonempty but
may be silent because the 3,548-pair FIFO still contains pre-tone samples. No pair was dropped in these runs.

The fixed tone bound counts the generated release-to-key-on path: 51 static instructions through key-on, 15 extra
seven-instruction BRR iterations, 4,095 extra three-instruction delay iterations and a conservative 34-instruction
prefix from any reset/poll point to the recovery entry, or 12,475 total. At 1,024 cycles per instruction that is
12,774,400 cycles, or 16,634 pairs at 768 cycles per pair. Add the full FIFO, one regional field for tone startup
and one drain to observe it:

| Region | Pair bound | Minimum pairs per field | Drain ceiling | Measured first tone |
|---|---:|---:|---:|---|
| NTSC | 21,658 | 737 | 30 | Frame 3, cumulative pair 1,492 |
| PAL | 21,956 | 886 | 25 | Frame 3, cumulative pair 1,790 |

The region/audio matrix reaches tone by frame 3 in batch and single-sample modes, with and without the log interface.
Logging reports one budget stop, suppresses its duplicate and reports restored video; removing it leaves guest
progress and delivery unchanged. These controls establish generic guest and host behavior only; same-session retail
gameplay and compatibility remain unverified.

### OpenBIOS and media inputs

The required CI run builds the pinned OpenBIOS shell once and checks both ROM digests. It saves only those two
files under an Actions cache key containing the repository, run ID, attempt, checked-out source revision and
OpenBIOS/GCC pins. Each consumer restores that exact key, fails on a miss, and checks both digests again. There is
no cross-run fallback; the cache service applies its normal retention and eviction policy. Packaging installs only
the library, runner and libretro components, so firmware never enters a product archive.

Each media consumer builds the pinned x86_64 FFmpeg 8.0.3/psxavenc closure and generates its own media under its
job's `build/` directory. Before CMake configure, the helper checks the LGPL-only encoder identity, verifies all
four media file hashes against the frozen baseline and checks the authored source counts. The six build-matrix
legs register `fixtures.disc.media_reproducible`; Linux x64 imports the authenticated historical text hashes and
performs independent A/B generations and fixture builds, while the other five legs skip only that duplicate A/B
test after their local hashes have passed. The media and historical-baseline bytes are never uploaded as Actions
artifacts.

`built.openbios.shell` boots the checked image in NTSC-U to frame 240 and checks the independently inspected
shell-frame hash. `built.openbios.shell_controls` boots it for one frame under NTSC-J and PAL, then rejects a
missing lane, missing shell tuple or wrong native hash. The hash file adds that named profile/frame tuple to the
eight-lane comparison; a local build-only run without the firmware writes an explicit not-applicable row.
`built.openbios.handoff_corruption`, `built.openbios.handoff_missing` and `built.openbios.digest_corrupt` retain
their changed, missing and same-size digest controls. A transfer or digest failure is an infrastructure failure,
not an emulation result.
The shell test is a CTest fixture setup for `runner.hashes_file`. It clears the tuple before booting, and the hash
writer requires the tuple created by that current test run. Selecting only `runner.hashes_file` automatically runs
the shell setup first: `ctest --test-dir build/ci -R '^runner\.hashes_file$' --output-on-failure`.

`SCHWAYSTATION_TIMEOUT_SCALE` multiplies every test timeout: 3 for `asan`, 8 for `be32` and 5 for `wasm32`.

### Lanes that need tools only CI has

`dev`, `ci` and `hygiene` run on any Linux or macOS host with the tools above. The others need:

- `nofp`: GCC itself, since configure stops for any other compiler (on macOS, `gcc` is clang);
- `asan` and `fuzz`: `clang-21` with its sanitizer runtimes (and, for `fuzz`, its libFuzzer runtime);
- `be32`: a PowerPC cross compiler and `qemu-ppc`;
- `wasm32`: clang-21, lld-21, `wasi-libc`, the wasm32 compiler runtime, and wasmtime in `build/pins/wasmtime`;
- the `perf` job: Valgrind (Cachegrind);
- the RetroArch end-to-end job: a pinned RetroArch on a macOS runner.

On Ubuntu these come from the distribution's packages. Where a host lacks them, CI's run of that lane is the
evidence; the workflow is the same command.

### The full vectors

The `nightly` lane needs the 55 upstream vector files, which are never committed, cached or uploaded. `pins.txt`
names each by its git blob SHA-1 (`r3000-<NAME>` rows). Fetch a file with
`gh api repos/SingleStepTests/r3000/git/blobs/<sha> -H 'Accept: application/vnd.github.raw'` into
`build/sst/<NAME>.json.bin` and check it with `git hash-object`; configure fails naming any file
`SCHWAYSTATION_SST_DIR` lacks, so the lane never skips. The harness's `--upstream DIR --prefix-of SAMPLE` reads
them and fails unless the first records of each equal the committed sample. The `vectors-full` job in
`nightly.yml` does this on a schedule; it reports through the nightly issue and is not part of `CI required`. The
workflow's other jobs, the benches and the bounded fuzz campaigns below, report the same way and also sit outside
`CI required`.

### GPU hardware references

The required `gpu-reference` CI job configures the nightly inventory with `SCHWAYSTATION_GPU_REFERENCE_ONLY=ON`,
so it does not need the CPU vector corpus. It builds only the runner and GPU judge, runs the ten capture tests and
three log-backed register tests, then checks that every `gpu` inventory entry ran once. The scheduled `nightly`
lane runs the same GPU references together with all 55,000 vectors.

The `ps1-tests` build-158 archive named in `pins.txt` is SHA-256 checked before extracting only selected
executables, `vram.png` files and the `gp0-e1` and `mask-bit` logs into the build tree. The `gpustat` log is fetched
from the pinned public source commit by its SHA-256. The capture tests cover clipping, lines, rectangles,
transparency, quad, triangle, UV interpolation, texture overflow, overlapping VRAM copies and CLUT caching. The host's Python standard library decodes the bounded capture formats into temporary
little-endian RGB555 files; alpha is ignored and no color management, compositing or rescaling is applied.

Each guest draws before entering its `VSync(0)` loop. The judge uses fixed `schway_run_frame` bounds derived from
the pinned sources: one call for clipping, lines, transparency, quad and triangle; two for UV interpolation (768
polygons), texture overflow (two texture uploads), and CLUT caching (3,712 uploaded halfwords); 32 for rectangles;
and 24 for overlapping VRAM copies (27,657 individual writes and 147 copies). The rectangle bound allows 31 fixed
repeated-draw steps, the maximum needed for a monotone 5-bit blend recurrence, plus an initialization margin. It
does not search for a matching frame. The overlap bound is separately supported by the guest-progress witness below.
Every call must advance ticks without a fault. The judge accepts only the bounded `FRAME` or no-fault `BUDGET` stop,
then compares all 524,288 VRAM words after clearing only bit 15.

`tests/gpu/allow.txt` contains two exact source-variant rules, keyed to the pinned build-158 archive digest. The line
rule permits only the 64 calculated samples at `(150+r,140+r)` and `(210+r,140+r)`, `r=0..31`, where the guest leaves
its fourth Gouraud color unset; the allowance computes each RGB555 alternate from the zero-color packet, the
documented dither matrix, and ABR0. The transparency rule permits only the 447,488 untouched words outside the
320x240 drawing area to differ from captured white (`7fff`) to runtime black (`0000`). All other pixels still match
exactly. The judge rejects wrong colors, nearby pixels, other cases, missing policy files, unused rules, and wrong
variant counts. The archive, executables, PNGs and decoded pixels are build inputs only: none is committed, uploaded
or packaged. The two alternatives also require the exact reviewed executable SHA-256 values in the judge; a replaced
executable is rejected before an allowance can apply. A fetch or digest error is reported separately from a raster
mismatch.

The overlap case also has a separate one-shot IRQ progress witness. Its source-derived 24-advance budget completes
all 27,657 individual 1×1 uploads and 147 VRAM-copy operations, then observes repeated reads of the guest's VSync
counter followed by further IRQ0 callbacks. The original eight-advance image-comparison bound remains unchanged;
the progress witness proves guest control flow and does not judge pixel agreement.

### The GTE, DMA and timer checks

Three directories hold the checks of the geometry engine, the DMA controller and the root counters. Each has one
test executable that runs the case named on its command line (`schwaystation-test-gte`, `schwaystation-test-dma`,
`schwaystation-test-timers`), reaches the device's register and step entry points directly, and carries the label of
its directory and `portable`.

```sh
ctest --test-dir build/ci -L '^gte$' --output-on-failure
ctest --test-dir build/ci -L '^dma$' --output-on-failure
ctest --test-dir build/ci -L '^timers$' --output-on-failure
```

**The 1,150 cases.** `gte.vectors.ps1tests` replays `tests/vectors/gte/ps1tests-1150.bin`, the hardware cases of the
ps1-tests GTE run transcoded by `tools/gte2bin.py` (see [Maintaining](maintaining.md)), in the upstream order. The
harness checks the file's histogram (50 register-only cases and 50 of each of 22 commands) and `--expect 1150`, which
is the zero-case guard. Its controls: `gte.vectors.empty.self_test` and `gte.vectors.truncated.self_test` feed it an
empty file and the first 1,000 bytes, and `gte.vectors.flipped.self_test` flips one expected bit of case 600 and must
fail naming that case. The quirk tests (`gte.quirk.*`, `gte.nclip_fake_bits`, `gte.unlisted_noop`, `gte.unr_table`)
pin what the hardware cases reach only in a few encodings.

**Two reference models.** A test that compares an implementation with a model written apart from it is only as good as
the model, so each has its own seed and case count, printed with every run so a failure replays.

| Test | Model | Seed | Cases |
|---|---|---|---|
| `gte.ref.property` | A straight C model of the GTE in `tests/gte/ref.c`, written from the public hardware description and not from the engine, replayed first over the 1,150 cases (`gte.ref.vectors`) | `0x6774652D70726F70` | 22 commands of 1,000 cases each, comparing all 64 registers (FLAG included) and the cycles |
| `timers.reference.random` | A per-cycle counter model in `tests/timers/ref.c`, against which the lazy one that the core runs is compared | `0x7154F4B1E5C0DE05` | 20,000 operations, comparing every read and every interrupt bit |

`gte.ref.property.self_test` flips one bit of one engine-side read and must fail with `engine differs from the model`.

**The `gte_vectors` guard.** `fixtures.gte_vectors.guard` recomputes every `gte_vectors` row of
`tests/diag/expected.csv` from the vector file in C and compares it with the CSV, so an expected value cannot drift
from the file it cites.

**Where a value comes from.** A row or a band is marked by its source. `hw` means the value is copied from a
hardware-captured artefact of an MIT-licensed upstream test at the pinned commit, with the file and the case or line in
the citation: it is hardware-captured per upstream, not verified here, and a value produced by this core or by another
emulator is never `hw`. `doc` means the published hardware description supplies the rule or constant; an exact value
derived from those documented constants remains `doc`, with the calculation included in its citation. `derived` means
a fitted model gives it; the DMA tests keep those as bands (a window, a block cost, the CPU slowdown of a looping list)
and never as exact pins. The timer records are `doc`: the expected line and dot counts follow the documented beam ratio,
line length and counter sources, rather than a measurement copied from this core or another emulator.

**The per-profile judge.** The legacy `timers_lines.exe` records keep their documented interrupt-latency bands and run
on NTSC-U, NTSC-J and PAL. The timing variants configure each dot divider and choose a phase-restoring window: the
window is the divider in NTSC; in PAL it is 5, 2, 7, 5 and 1 frames for dividers 10, 8, 7, 5 and 4. Timer 0 counts
GPU dots and Timer 1 counts HBlank edges. The fixture records the VBlank count, total dots, HBlanks per frame and total
HBlanks. Their exact totals are the documented line clock times 263 or 314 lines times the window, divided by the
selected dot divider; the windows make that division integral. The judge reads the common and matching profile rows
in record order, rejects missing, extra or duplicate record IDs, checks the mailbox status and count, and verifies the
record CRC before judging. A one-count-shift control must fail the dot and line records; a separate control rejects a
duplicate ID.

The fixture reads I_STAT twice before Timer 0 COUNT, then Timer 1 COUNT and I_STAT again. Tracing the PAL /4 case showed
the Timer 0 bus read 14 CPU cycles after both VBlank edges. At those edges the ratio carries are 75,185 and 203,030
modulo 451,584. An 8-cycle sample would advance 12 GPU clocks at one endpoint and 13 at the other; the fixed 14-cycle
sampling path advances 22 at both. This explains the earlier one-dot-short result as CPU instruction/IRQ endpoint
latency. It keeps the expected dot total derived from the documented beam model instead of fitting the oracle to the
observed output.

**The state lines.** With no picture yet, the ordinary frame hash is the test card whatever the CPU and devices did, so
`hashes.txt` carries frame 30 and state hashes for `hello`, `gte_vectors`, `dma_chain` and `timers_lines`. It also carries
`gpu_motion.exe` frame hashes at 60, 120 and 180 and state hashes at 150 and 180. This fixture draws moving pixels
through GP0 and DMA2, so its frame digest covers rendered output; its saved-state digests cover the serialized state
needed to continue after frame 150. Format 18 records the card protocol's pending-error latches, and format 19 adds the
selected board identity. Those state pins change while the rendered frame pins stay fixed; card bytes and generation
counters remain host-owned. `hash-equality`
compares every row across all eight lanes, including generated
media-file digests and the owned-disc predicates (boot at frame 600; mailbox, audio and frame at frame 900 for both
no-input and Cross-input runs), as well as the portable be32 lane.

### The vectors harness

`schwaystation-test-vectors` replays public single-step vectors through the CPU's one-instruction entry, replaying the
bus from each case's recorded cycles and comparing the final state field by field.

```text
schwaystation-test-vectors FILE --expect N [--only NAME,...] [--allow FILE] [--flip-expected FIELD[@NAME]]
schwaystation-test-vectors --upstream DIR --prefix-of SAMPLE --expect N [--allow FILE]
```

| Option | Meaning |
|---|---|
| `FILE` | The committed sample, `tests/vectors/r3000/sst-sample.bin`: the first 100 cases of each of the 55 upstream files. |
| `--expect N` | Fail unless at least N cases ran, so a run that read nothing or part of a file cannot pass. |
| `--only NAME,...` | Run only the named slices; a name that does not exist is an error. |
| `--allow FILE` | Accept the listed failing cases. A line is `YYYY-MM-DD NAME CASE-HEX ISSUE-URL`; a line that matches no failing case is an error, so an allowance goes when its failure is fixed. `tests/vectors/r3000/allow.txt` holds no entry. |
| `--flip-expected FIELD[@NAME]` | Invert one bit of one case's expected final field, the first case of slice `NAME` if one is named; the negative controls use it. |
| `--upstream DIR` | Replace each slice by the whole upstream file `DIR/NAME.json.bin`, which must begin with the sample's records byte for byte. Goes with `--prefix-of SAMPLE`, and then no positional `FILE`. |

The exit status is 0 when every case passed and `N` or more ran, 1 for a failure or a malformed file and 2 for a bad
command line. Two named rules, each counted in the output and each with its own control, adjust the comparison for
what the vectors record: a misaligned halfword or word access is compared by the exception it must raise, and the
unaligned loads and stores (LWL, LWR, SWL, SWR) by the set of bytes they cover. `vectors.r3000.sample` runs the sample on
every lane; `vectors.r3000.full` runs all 55,000 cases in the `nightly` lane.

### Fuzz targets

`tests/fuzz/exe.c` loads complete PS-X EXEs into reset instances. It checks probe/load agreement, no RAM changes
on rejection, accepted writes confined to text and launch ranges, and two bounded stop-on-fault frames.
`tests/fuzz/seeds.c` generates boundary inputs in memory, so no executable bytes are committed.

Each portable `fuzz.regress.*` test replays its generated seeds and any `tests/fuzz/regress/*.hex` inputs without
libFuzzer, including on `be32` and `wasm32`. The Nightly `fuzz` job checks fixtures, selectors, seed counts,
names and byte caps before its bounded campaigns. It runs the EXE target and twelve parser targets for 60 seconds
each: CUE 5/`65536`; CNF 5/`4096`; M3U 7/`65536`; CD-ROM 15/`16384`; CHD 12/`16384`; MDEC 6/`262144`; PBP
14/`256`; ECM 10/`2101249`; CloneCD 10/`65536`; SBI 7/`65536`; PPF 14/`65536`; and cheat 10/`2048`.
PPF uses an immutable generated 17-sector raw source and covers PPF1/2/3, BPS, identity, block, record and CRC
rejection. Cheat inputs cover the 30/80 write subset and line, text, range and global-table caps; the replay checks
canonical table bytes and bounded ordered writes against a generated RAM instance. Neither target opens a
fuzz-controlled path. ECM seeds are capped at 2,099,201 bytes and CloneCD seeds at 65,541 bytes. A crash fails
Nightly and opens or updates its report issue.

To keep a crasher, minimise it (`schwaystation-fuzz-exe -minimize_crash=1 -runs=100000 FILE`), commit it as
`tests/fuzz/regress/<name>.hex` (hexadecimal text; whitespace and `#` comments are skipped) with its fix, and add its
row to `tests/fixtures/manifest.txt`: path, `own generated bytes`, `-`, `MIT`, its SHA-256 and `-`.

## Libretro metadata claims

`tests/cmake/info_claims.cmake` checks `libretro.info` at configure and in CTest. Each true functional key must map
to a behavior test, not just an inventory row. Its self-tests reject missing/duplicate keys,
malformed/unsupported claims, removed rows and ungrounded `camera=true`.

| Claim | Behavior cases |
|---|---|
| supports_no_game | libretro.host, libretro.host.pal load without content and check the test-card path. |
| needs_fullpath | libretro.content.no_bios, libretro.content.psexe, libretro.content.lifecycle load by path. |
| core_options | libretro.host, libretro.host.pal check the v2 interface and the older variables fallback. |
| input_descriptors | libretro.input.descriptors checks both ports, all button and axis IDs and labels, plus table lifetime through load, run, unload and deinit. |
| memory_descriptors | libretro.memory.aliases, libretro.memory.boundaries resolve RAM and scratchpad addresses, holes, lifecycle and unavailable callbacks. |
| supported_extensions | libretro.content.no_bios runs .exe; libretro.content.psexe copies the real fixture to mixed-case .PsExE and runs it through the same fullpath loader. |
| savestate | libretro.cheats.state, libretro.state.deterministic, libretro.state.no_alloc round-trip, repeat and reject envelopes with a constant size and an allocation-free load. |

is_experimental stays true until v2.0. `load_subsystem` stays false because that capability is not advertised by
this phase.

## Local libretro diagnosis

Read only live `content profile` and `runtime` lines; never retain/share logs or captures or expose paths, serials
or guest data. Profile fields are region; source (serial/licence/exe/override/fallback); probe
(not-attempted/ok/failed); and board. Runtime states distinguish execution/video errors,
disabled scanout (black video; normal audio) and video delivery. NTSC-U fallback with `probe=failed` is consistent
with ~59.82 FPS, not proof of play; forced PAL leaving black is no region diagnosis. Errors can skip callbacks.

Use session `Region (reload content)`, restore `auto`, and leave app config untouched. Menu: F1 + Right Control;
check macOS F1/Fn before changing bindings. Use the [local driver](runner.md#local-compatibility-library) for
asset scans; never read `.env.local`.

`tests/retroarch/` gates run-ahead on the real host, and `libretro.state.cost` is the one-shot measured producer
behind the documented save and load cost. Rewind is a one-shot local command and exit status with no CI test;
the run-ahead check under `tests/retroarch/` is gating.

### Libretro movie frame canaries

`libretro.input.movies` runs four input variants under both controller layouts for 300 frames each. The reference
captures each frame's dimensions independently. Before each module frame, the host poisons exactly the validated
packed `width * height` active-pixel extent; if either expected dimension is zero or exceeds the 640 by 576 host
buffer, it poisons the full buffer instead. Other host paths continue to use the full-buffer `run_one` fill.

The video callback packs each delivered row by its delivered width. The movie comparator first requires those
dimensions to match the reference, then checks every active pixel in the captured RLE runs and verifies the total
pixel count. Thus the canary still detects a missing write anywhere in the expected active image, while writes to
the unused trailing allocation are not repeated. Throwaway instrumentation measured 589,824,000 poisoned bytes
over the 2,400 module movie frames, compared with 3,538,944,000 bytes for full-buffer fills. This byte count
describes removed writes; it does not establish a runtime speedup or explain a hosted timeout.

## The inventories

The tests a lane registers are listed in two levels of plain text:

- `tests/inventory/<preset>.txt` selects directories, one per line (`ci.txt`, `hygiene.txt`, `nightly.txt`,
  `nofp.txt`, `wasm32.txt`); lines starting with `#` are comments.
- `tests/<dir>/inventory.txt` lists that directory's tests, one `name<TAB>labels` line each, labels sorted and
  comma-separated, lines sorted in byte order.

Configure fails when the registered tests, with their labels, differ in either direction from the union of the
selected directories' inventories (`cmake/SchwaystationTests.cmake`, reading them through
`tests/cmake/inventory.cmake`). The message lists each test that is listed but not registered and each that is
registered but not listed. A test cannot be dropped, renamed or registered on one platform only without its
inventory changing in the same commit, and two pull requests adding tests to different directories never touch
the same file.

The compatibility directory is included only when the selected inventory lists `compat`. The native CI and
BE32 presets select `ci`, so they retain every compatibility case; ASan and WASI use inventories that omit it.
The runner and host disc probes use private read-only openers that call `fopen_s` on MSVC and `fopen` elsewhere.
Selected test callers use `tests/test_open.h` for the same CRT-specific spelling while preserving their original
mode strings and NULL-on-open-failure behavior. The libretro content and BIOS readers likewise use a private
read-only opener. This avoids global warning suppression and keeps Windows `/WX` intact. Windows and GCC
cross-compiler acceptance is established by the hosted matrix, not by a native configure.

### Disc media preflight

The provider preflight, deterministic CHD fixture, media bounds and local test commands are documented in
[Media testing](media-testing.md).

Compatibility scripts prefix each raw helper and runner call with the complete `CMAKE_CROSSCOMPILING_EMULATOR`
argument list. The shell library accepts one runner executable, so cross-emulated library checks use generated
build-tree launchers that quote the emulator arguments and pass runner arguments through unchanged.

| Label | Tests |
|---|---|
| `core` | The library's behaviour: the API contract, sizes, allocation, faults, state, the frame and the test card. |
| `portable` | Tests that hold on every platform, including the frame hashes; the emulated lanes run these. |
| `abi` | The public header compiled alone as C17 and C++17, the API test, and the library's symbols. |
| `runner` | `schwaystation-run` options, movies, output, exit statuses and PNG. |
| `cpu` | The R3000A core: instruction behaviour, exceptions, delay slots and the first-fault trace. |
| `bus` | The address map: physical decode, RAM mirrors, memory control, the I-cache, the scratchpad and the interrupt registers. |
| `vectors` | The committed sample of public single-step vectors, run case by case against the core. |
| `gte` | The geometry engine: the 1,150 hardware cases, the model comparison and the quirks, and the `gte_vectors` rows. |
| `dma` | The seven DMA channels: registers, costs, chopping, linked lists, the order-table channel and the CPU stall. |
| `timers` | The three root counters: modes, targets, the write hold, interrupts, and the `timers_lines` records per profile. |
| `fuzz` | The executable loader's committed fuzz seeds, replayed on every leg; the time-boxed campaign runs nightly and only reports. |
| `exe` | Loading a PS-X EXE under the stub kernel and `--probe`, including the rejected headers. |
| `fixtures` | The fixture toolchain: pinned downloads, the committed stub kernel's source, the manifest rows and the fixtures that run to a sealed mailbox. |
| `libretro` | The libretro core in an in-process host and its `.info` file. |
| `install` | The library installed and found by an outside project. |
| `perf` | Allocation-free frames and the instructions-per-frame gate's own logic. |
| `policy` | Rules about the repository, the documents and the tests themselves. |
| `release` | The packaged archives, run after the package step. |
| `hygiene` | The hygiene lane's checks. |

The directories `cpu`, `bus`, `vectors`, `fuzz`, `exe`, `fixtures`, `gte`, `dma` and `timers` each hold an
`inventory.txt` and carry the label of the same name. `tests/diag/` is a data directory, with no tests of its own: it holds the judged fixture rows
and their dated changes.

### The JUnit check

A zero exit from CTest does not prove that each test ran. After each test step CI runs, for example:

```sh
cmake -DJUNIT=build/ci/junit.xml -DINVENTORY=tests/inventory/ci.txt -DEXCLUDE=release \
  -P tests/cmake/check_junit.cmake
```

It fails unless every selected inventory test whose labels match `LABELS` and not `EXCLUDE` appears exactly once,
ran, and did not fail, error or skip. `policy.no_skip` fails when any test file sets a skip return code, a skip
regular expression or disables a test, so no test is ever conditional.

## The fixtures toolchain

The PS-EXE fixtures are programs written in MIPS assembly for the pinned armips, an MIT-licensed assembler. Their
sources are in `tests/fixtures/src` (`header.inc` and `mailbox.inc` are shared by all of them), and the stub kernel's
is `tests/fixtures/src/stub/stub.asm`.

- `pins.txt` has one `armips` row: a version, the URL of the archive of one full 40-character commit, and its
  SHA-256. `cmake/Armips.cmake` downloads the archive into `build/<preset>/pins`, fails configure unless the digest
  matches, and builds armips for the host. Nothing is installed on the machine. `fixtures.armips_pin.self_test` feeds
  the check a wrong digest.
- The `asan` and `fuzz` presets enable fixture production for their selected libretro consumers. Inventory selection
  still controls standalone test registration: CI keeps all 74 fixture cases, while ASan and fuzz register no
  standalone fixture cases and retain all 18 libretro cases.
- `tests/fixtures/tests.cmake` assembles each source into `build/<preset>/fixtures`; no fixture is committed. The
  one generated file that is, `src/stub_kernel.c`, is the stub kernel as a byte array, listed in
  `tests/fixtures/manifest.txt`; `fixtures.stub_drift` compares it with the freshly assembled image on every lane.
  [Maintaining](maintaining.md) has the commands to rebuild it.
- A test names the fixture it runs: `schwaystation-run --exe FIXTURE ...` for what the runner reports, and
  `schwaystation-test-boot CASE` for what only the core can show (the launch block, the stub's exception record, the
  debug-port bytes). The `nightly` preset sets `SCHWAYSTATION_FIXTURES=OFF` and never builds armips.
- Every hosted leg and every local build uses the same assembler, so a fixture's bytes, and with them the `exe` lines
  of `hashes.txt`, are the same everywhere.

## Judged fixtures

A fixture measures and never judges itself. It writes its results as records into the mailbox at the start of its
image and seals it; `tests/diag/expected.csv` holds the verdicts. A test such as `fixtures.exc_matrix` runs
`schwaystation-run --exe FIXTURE --stop-on mailbox --frames F`, so the mailbox is read at frame F, and the runner prints
one `mailbox ID=VALUE` line per record (see [the runner page](runner.md#mailbox)). The test then reads the
fixture's rows.

| Column | Meaning |
|---|---|
| `fixture` | the fixture's name, `exc_matrix` for `exc_matrix.exe` |
| `test` | the record's name |
| `profile` | the machine profile the row holds for, `*` for any; a test that names one (`-DPROFILE=pal`) judges only the rows for `*` and that profile, and numbers them in order |
| `expected` | eight hex digits, or `lo..hi` for a range |
| `source` | `doc` when a document gives the value, `hw` when a hardware capture does (see [where a value comes from](#the-gte-dma-and-timer-checks)) |
| `citation` | the document or the hardware capture behind the value, with its file and case or line, and no comma |

The nth row of a fixture judges the record with id n, so the order of the rows is the order of the records. A line
that starts with `#` is a comment. The test fails on a record outside its row, a row with no record, a record with no
row, a runner that does not exit 0, and a row whose source is not `doc` or `hw`. A row is `hw` only when a hardware
result exists to cite.

A value may change only through `tests/diag/allow.txt`: a dated line `YYYY-MM-DD fixture row value evidence` that names
the row, the new value as hex and the evidence for it. The test accepts that value for that row. A line that
applies to no record, because the row does not exist or the record has another value, is an error.

## Adding a test

1. Register it in its directory's `tests/<dir>/tests.cmake`:

   ```cmake
   schway_add_test(NAME runner.example
     COMMAND schwaystation-run --frames 1
     LABELS runner TIMEOUT 10)
   ```

   `NAME`, `COMMAND`, `LABELS` and `TIMEOUT` are required; `PASS_REGEX` makes the test pass only when its output
   matches and its command exits 0 (the helper runs it through `expect_fail.cmake` with `CODE` 0, because CTest's own
   pass pattern would override a non-zero exit), and `COST` orders long tests first. A comment above it names the fault the test prevents.
2. Add `runner.example<TAB>runner` to `tests/<dir>/inventory.txt` at its sorted place.
3. Run `cmake --workflow --preset ci`. If configure fails, its message names the difference between what was
   registered and what the inventories list.

A new directory also needs a line in each `tests/inventory/<preset>.txt` that should run it, and an `include()` in
`tests/tests.cmake`. Every lane registers the same tests for its inventory; a check that only one platform can
perform runs there as a CI step instead.

## Negative controls

A check that cannot fail proves nothing, so each repository check has a self test that feeds it a known fault.
`tests/cmake/expect_fail.cmake` runs a command and passes only when it exits with exactly the expected code and its
output matches the expected regular expression; a crash or a missing file does not count as the expected failure.
A test never uses CTest's bare `WILL_FAIL`, which passes on any failure at all.

```cmake
schway_add_test(NAME policy.no_skip.self_test
  COMMAND ${CMAKE_COMMAND} "-DCMD=${cmd}" -DCODE=1 "-DREGEX=CMakeLists.txt:1: ..."
    -P tests/cmake/expect_fail.cmake
  LABELS policy TIMEOUT 10)
```

`CMD` is a CMake list; replace its `;` with `$<SEMICOLON>` before passing it. Fixtures that would trip the
repository's own scans (a home directory path, an executable signature, a skip property) are built in pieces or
written into the build tree when CMake configures, so no tracked file holds them.

## Release firmware scan

The release-labeled release.firmware_scan check reads the retail BIOS MD5 and SHA-1 pairs from the same
src/bios_table.inc table used by the core. It scans every tracked file and every file member extracted from
each release archive, regardless of the member name or suffix. It rejects a listed BIOS digest, an exact
524,288-byte member, the PS-X EXE signature at offset 0, CD001 at the 2048-byte or raw-sector offset, or a
32-byte window of the Sony licence marker. Signatures and licence windows are compared as hex. Extraction
happens in a unique temporary directory outside the tracked tree and archive directories. A missing archive,
malformed table, failed extraction, or archive with no file members is an infrastructure error.

The registered release.firmware_scan.self_test creates synthetic bytes and a separate one-row digest table in
the build directory. It verifies that a matching tracked file and an archive member are rejected; the synthetic
row is never added to the production BIOS table. The archive-edge test also checks a nested matching member,
a one-byte-changed clean input, each prohibited content signature, a zero-file archive, and a malformed
archive. A separate BIOS test runs the synthetic all-zero key through the production identification binary
and confirms that it remains unknown. No retail firmware bytes are needed or used.

## Pinned OpenBIOS CI build

The Linux x64 CI job builds the public `pcsx-redux/nugget` source at
[`9db6d88d23c4da7a39b1a4b9729f1e5fff80dec9`](https://github.com/pcsx-redux/nugget/commit/9db6d88d23c4da7a39b1a4b9729f1e5fff80dec9)
with the PSn00bSDK GCC 12.3.0 Linux archive pinned in `pins.txt` by SHA-256
`228f031a25cf2687d8845fd1421f625bafc211fa27da428e458e80d030a726f8`. Its OpenBIOS Makefile supports
`OPENBIOS_SHELL=shell`, the older C shell. CI selects that option to build the pinned ROM without the separate
`shello`/psyqo C++ target, which requires a `<utility>` header absent from the pinned compiler archive. Source
files remain unchanged. Plan 04-40 carries the later shell-specific checks.

The build command is `make -C openbios -j2 BUILD=Release BOARD=psx BOOT=rom OPENBIOS_SHELL=shell`. The output
stays in the hosted Linux runner's temporary directory. CI checks the size and expected SHA-256 with:

```sh
cmake "-DOPENBIOS_INPUT=$RUNNER_TEMP/nugget/openbios/openbios.bin" \
  -DEXPECTED_FILE=tests/built/expected.txt -P cmake/OpenBIOS.cmake
```

The image must be exactly 524,288 bytes and match SHA-256
`92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8`. The registered
`built.openbios.digest` and `built.openbios.digest_corrupt` tests exercise matching and one-byte corrupted
synthetic copies in the build tree; neither test stores firmware bytes in the repository.

The measured Linux step exited 0 in [workflow run 43060258449](https://github.com/szTheory/schwaystation/actions/runs/43060258449).
The ROM is neither committed, uploaded, nor reused across runs.

## Budgets

**Documents.** `docs.budgets` keeps `README.md` under 16,384 bytes, `include/schwaystation.h` under 40,960 bytes and
each `docs/*.md` and `docs/*/*.md` page under 61,440 bytes, each strictly below its limit, and names every file at or over it with
its size. Run it by hand with `cmake -DROOT=. -P tests/cmake/budgets.cmake`.

**Gate code.** Repository-check code is CMake `-P` scripts or POSIX sh. `policy.gate_budget` counts every line of
`scripts/*.sh`, `tests/cmake/*.cmake` and `.githooks/*`. Phase 7 ratcheted the ceiling to its measured 3,901 lines;
Phase 16 raised the current approved ceiling to 4,694 lines; Phase 18 set 4,714 measured lines to cover the
timing-fingerprint controls; Phase 21 set 5,500 measured lines to cover the save-state claim and host-check gates.
The active ceiling is now 5,583 measured lines, raised from Phase 21's 5,500 to cover the Main proof identity
controls and their job-name drift gate, and it ratchets to the measured total at ship. Real-host RetroArch test
logic stays under `tests/retroarch/` and receives ordinary code review for duplication, cohesion and maintainability.
Its line
count is not a quality gate because no evidence ties a fixed threshold to a specific recurring fault. Run the
repository-check count preflight from the repo root:

```sh
cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=5583 -P tests/cmake/line_budget.cmake
```

A gate that does not fit replaces or folds an older one. Gate logic stays in the counted files; it is not moved
into `tests/<dir>/tests.cmake`, `cmake/` or workflow YAML to fit.

**End-to-end code.** Keep all RetroArch host-test logic under `tests/retroarch/`. Review each change for clear
responsibilities, duplicate parsing or validation, and maintainable control flow while preserving all named
predicates. Do not split files or compress code solely to meet a line count.

## Performance

**Instructions per frame.** CI's `perf` job counts the instructions `schwaystation-run` executes per frame under
Cachegrind. Test-card Ir per frame = (Ir at 360 frames − Ir at 60) / 300. The CPU/GPU `gpu_motion` fixture uses
(Ir at 60 frames − Ir at 10) / 50 to keep the Cachegrind workload within the measured job budget. Both compare
against the same fixture on the control commit. A pull request's head is measured once and its base twice, then
`tests/cmake/perf_compare.cmake` prints one line per fixture:

```text
perf testcard head=<n> base=<n> delta_bp=<n> verdict=PASS
perf gpu_motion head=<n> base=<n> delta_bp=<n> verdict=PASS
```

`delta_bp` is the change in basis points. `PASS` means at most 1.00 % slower (exactly +1.00 % passes); `FAIL` more
than that or more than the allow file permits; `UNSTABLE` the two base measurements differ; `NO_BASE` the base has
no `perf` preset. An empty or non-numeric measurement is an input error, never a pass.

Current bounds and producer links are in [`quality.json`](../quality.json). The [Phase 17 producer report](../.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md)
records exact results, units, configurations and dates where available; the current hosted WASI check confirms the
retained interval without exposing an exact byte count. The [Phase 7 baseline](../.planning/milestones/v2.0-phases/07-faster-and-more-trustworthy-ci/07-BASELINES.md)
and [cohort](../.planning/milestones/v2.0-phases/07-faster-and-more-trustworthy-ci/07-CI-EFFICIENCY.md) retain historical samples.
The active CI critical-path bound and fingerprint are in `quality.json`. The [Phase 17 cohort](../.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-CI-EFFICIENCY.md)
has no repeated matching full-CI workload and establishes no current speedup.

CI measures these through different live producers: the `perf` job checks the current fixture instructions;
the Linux x64 build reads `state.stable_bytes`; the WASI lane measures the linked `schwaystation-run` module
immediately after build and before its preflight and full portable suite; and
`CI required` measures the longest completed path in the exact Actions attempt; only matching workload fingerprints
are comparable. Its in-progress job has no completion time. PR #29's required run
[44476990492](https://github.com/szTheory/schwaystation/actions/runs/44476990492) passed in about 70 seconds with
heavy-matrix skips. Its merge-ref SHA is missing, so no speedup comparison follows; see [Phase 7's closeout](../.planning/milestones/v2.0-phases/07-faster-and-more-trustworthy-ci/07-DELIVERY-EVIDENCE.md).

Low-power rates in [ENGINEERING.md §8](../.planning/preparation/ENGINEERING.md) are assumptions awaiting named-device
evidence. The WASI lane uses pinned Wasmtime 48.0.7 for portable hash determinism; it does not measure browser speed.

**Gate mode.** CI sets `SCHWAYSTATION_PERF_MODE` to `gate`: `FAIL`, `UNSTABLE` and `NO_BASE` exit 1. The script
also accepts `report`, which prints the verdict and exits 0; bad input always fails. A manual run without inputs
measures both fixtures three times and reports their spread. A manual run with `control_ref` set to a full commit
SHA compares both fixtures on the current commit with that exact control. Before arming the GPU-motion row, run
42980564011 measured control commit `c87f40b` at 137,678,337 instructions per frame on all three GPU-motion
repeats (spread 0), and 1,620,845 on all three test-card repeats (spread 0). With the shorter GPU-motion window,
control run 42984345515 measured 137,678,369 on three repeats (spread 0). The final comparison run 42985306022
compared head `3bb84fa` against control `045b76a`:

```text
perf testcard head=1620845 base=1620845 delta_bp=0 verdict=PASS
perf gpu_motion head=137678369 base=137678369 delta_bp=0 verdict=PASS
```

The `perf` job took 1m39; `be32` was the slowest required job at 4m20, and the complete workflow took 4m48. The
comparison is at [Actions run 42985306022](https://github.com/szTheory/schwaystation/actions/runs/42985306022).
These are historical gate-arming controls, not the current absolute Ir/frame measurements above.

**Exceptions.** A pull request that must be slower adds a line to `tests/perf/allow.txt`:
`<fixture> <max % × 100> <expiry YYYY-MM-DD> <reason>`. It raises that fixture's limit through its expiry, at most
60 days away, and is removed after the pull request merges.

The `perf.gate.*` tests feed the comparison its edge cases on synthetic measurements, so they run on every lane
without Valgrind: identical runs, exactly +1.00 %, +1.01 %, an allowed and an expired exception, unstable bases, no
base, a missing measurement and an unset mode. A separate slow `gpu_motion` synthetic row must fail above +1.00 %.

The `nofp` job has a three-minute floor because its one-minute timeout cancelled the same release commit twice
while hosted checkouts/images were starting: runs [42840838785](https://github.com/szTheory/schwaystation/actions/runs/42840838785)
and [42841474140](https://github.com/szTheory/schwaystation/actions/runs/42841474140). The release commit then passed
on `main` in 9 seconds and an isolated rerun passed in 10 seconds, confirming that the cancellation was startup
contention rather than a core failure. Both no-fp legs passed again in the final hosted run above.

## CI jobs

`.github/workflows/ci.yml` runs on every pull request, every push to `main`, by hand, and when `release.yml` calls
it with a commit. Each job runs the same workflow preset a contributor runs, then the JUnit check above.

### Fast feedback for workflow changes

For classifier or workflow edits, run the small local checks before the whole hygiene workflow:

```sh
cmake --preset hygiene
ctest --test-dir build/hygiene -R '^ci[.](classify|classify_policy)$|^policy[.]gate_budget$' --no-tests=error --output-on-failure
actionlint -shellcheck= -pyflakes= -ignore 'label "ubuntu-26\.04(-arm)?" is unknown' -ignore 'unexpected key "queue" for "concurrency" section' .github/workflows/ci.yml .github/workflows/release.yml .github/workflows/nightly.yml
cmake --workflow --preset hygiene
```

`ci.classify` extracts and runs the actual `changes` shell block against local Git fixtures, including push endpoint,
rename, unusual-path, failure, release-call, manual-run and pull-request controls. A failed pull-request file listing
keeps both heavy CI and release rehearsal enabled. The gate-budget check catches growth in the counted repository-check
files. If Docker and `act` are already installed, an optional job-scoped dry
run can check workflow wiring with an explicit platform mapping and a writable temporary action cache:

```sh
act --dryrun --container-architecture linux/arm64 --action-cache-path /tmp/schwaystation-act-cache \
  -P ubuntu-26.04=catthehacker/ubuntu:act-latest -j changes -W .github/workflows/ci.yml
```

The dry run does not execute the job's tests or prove GitHub-hosted matrix, artifact or RetroArch behavior. It does
not replace the required hosted checks on the pull request and resulting `main` commit.

| Job | What it runs | Required |
|---|---|---|
| `changes` | Complete PR paths or an exact push diff. The light route accepts bounded `.planning/` changes plus `docs/testing.md` and `docs/maintaining.md`, and checks workflows, inventories, gate budget, disc registration and doc budgets. The release-App route verifies exact metadata and live identity, refs, SHAs, count and file-list stability. Mixed or uncertain paths take the heavy route. | yes |
| `hygiene` | The `hygiene` preset and its JUnit check. | yes |
| `title` | `scripts/check-title.sh` on the pull request's live title and body (pull requests only). | yes |
| `gpu-reference` | The selected pinned GPU oracle tests on Ubuntu; JUnit checks the exact GPU inventory. | yes |
| `openbios` | Builds and digest-checks OpenBIOS, then saves only the two ROMs in an exact-run cache. Every media consumer builds and verifies its own generated media. | yes |
| `build` | The `ci` preset on `ubuntu-26.04`, `ubuntu-26.04-arm`, `macos-15` and `macos-15-intel`, `ci-msvc` on `windows-2025` and `windows-11-arm`. Pull requests also check out exact base compatibility files for the ratchet. Runs both JUnit checks, measures serialized state on Linux x64, runs the README installer and flipped-byte control on macOS arm64, then uploads archives and hashes. | yes |
| `asan` | The `asan` preset; JUnit check without `abi` and `release`. | yes |
| `nofp` | The `nofp` preset on both Linux legs. | yes |
| `be32 (broad)`, `be32 (media)` | Broad: 692 portable tests and `hashes-be32`. Media: both libretro tests on CHD-on PowerPC. Merge reports for inventory check. | yes |
| `hash-equality` | Checks the merged 694-test BE32 report and compares eight hashes from six builds, broad BE32, and wasm32 (media/OpenBIOS/disc rows). | yes |
| `wasm32` | The `wasm32` preset with the pinned wasmtime; uploads `hashes-wasm32` for the eight-lane comparison. | yes |
| `retroarch` | The pinned RetroArch 1.22.2 runs the macOS arm64 core with no content for 5 frames; its screenshot must equal `schwaystation-run --frames 5 --png 5:FILE` pixel for pixel at `320x240`. Pixel and wrong-dimension controls must fail. It boots `spu_tone.exe` and `disc_boot.cue`, replays `pad_counter.exe` at guest frame 60, and preserves the card checks. The owned game runs twice from the generated disc through OpenBIOS, with named video, PCM and input results matched to each other and the runner; see [playability-testing.md](playability-testing.md). | yes |
| `perf` | Cachegrind instructions per frame for testcard and `gpu_motion`, checked against `quality.json` and compared with the merge base in gate mode on pull requests. A manual run performs the comparison only when an explicit control commit is supplied; exact-head validation runs without one skip this report-only sampler. | yes |
| `rehearsal` | Rehearses publication on same-repository pull requests that change release inputs, signing a `rehearsal-*` release. See [maintaining.md](maintaining.md). | yes, when applicable |
| `cleanup` | Runs whatever the rehearsal did, once it started, and deletes the rehearsal release and its tag. See [maintaining.md](maintaining.md). | yes, when applicable |
| `CI required` | The one ruleset check. It requires the listed jobs to succeed, allowing the documented light-route, non-PR title/perf, nested-call and inapplicable-rehearsal skips. Heavy PRs also compare the exact-attempt critical path with `quality.json`. | the check |

`wasm32` became required after a successful run on `main`. Each workflow job timeout is derived from twice the
slowest matching successful or failed duration, rounded up to minutes, with its established setup floor; the
workflow comment names the extremal run and sample count. Values stay marked `provisional` below ten matching
samples. For example, the current `asan` and `be32` bounds are 38 and 109 minutes, respectively, and remain
provisional; the complete per-job source cohort and formulas are in the [CI efficiency report](../.planning/milestones/v2.0-phases/07-faster-and-more-trustworthy-ci/07-CI-EFFICIENCY.md).
`hygiene.timeout_comments` checks the evidence comment, and `policy.action_pins` checks that every action uses a
full 40-hex commit with a `# v` comment.

**Pinned inputs.** `pins.txt` records pinned tool, build and test inputs beyond Wasmtime and RetroArch.
`scripts/fetch-pin.sh NAME DEST` verifies fetched entries before extraction or copy. See
[maintaining.md](maintaining.md#pinned-downloads) for consumers and update policy.

**A red retroarch job.** The job keeps screenshots, movies, cards, states, generated guests and raw logs in its
own build storage. It does not upload those transient bytes. It builds the required guests and owned disc locally,
then tests the packaged core and runner from the macOS arm64 product archives. The recurring checks compare the
captured frames in the job with runner output; a failed comparison is reported by the test command and disappears
with the hosted job's private storage.
The pinned frontend counts presented video callbacks for `--max-frames`. Its default threaded task queue can
finish replay startup after different numbers of frontend iterations, so the isolated test config disables
`threaded_data_runloop_enable`. The synchronous queue processes replay startup after exactly one pre-replay
content frame; then the replay task restores the checkpoint at core frame 1 and preloads input group 1. Thus
frontend limits 59 and 60 consume 58 and 59 replay groups and capture guest outputs 59 and 60, respectively.
At limit 60, the frame-count exit check runs before a later paused cached-frame refresh, so this is the output
with group 59's Cross press rather than a duplicate. Each runner reference uses `--exe pad_counter.exe`, the same digital
`--inputs` script with Cross pressed at guest frame 60, and `--frames 59` or `--frames 60`. The screenshot check
occurs after the callback at the requested frontend count. The task-queue order and frame check are visible in
the pinned frontend sources: [threading default](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/config.def.h#L449-L458),
[queue initialization](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/retroarch.c#L8144-L8150),
[normal loop ordering](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/retroarch.c#L6063-L6065),
[replay task startup](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/tasks/task_movie.c#L71-L113),
[task dequeue before the core call](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/runloop.c#L7213-L7215), and
[frame-limit exit check](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/runloop.c#L5921-L5954). Also see the pinned
[RetroArch runloop frame-limit check](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/runloop.c#L5697),
[screenshot/exit ordering](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/runloop.c#L5921-L5945)
and [video callback counter](https://github.com/libretro/RetroArch/blob/69a4f0ea1e8aaf442ae4858f2e7f2b31a1776576/gfx/video_driver.c#L4324-L4347).
The guest output is 256x240: frame 59 is blank, and the frame-60 Cross edge draws one red pixel at (0,100).
The two decoded RetroArch captures must differ and each must be pixel-exact to its corresponding runner image.
The runner uses `--exe` without `--bios`, so it exercises the same BIOS-free stub-kernel path. This is the recurring
real-host proof; the in-process input, card and rumble matrices remain independent.

**Reproducing a red job.** Run the job's preset locally (`cmake --workflow --preset <name>`) and the same JUnit
check. Lanes this host cannot run are listed above under "Lanes that need tools only CI has".
