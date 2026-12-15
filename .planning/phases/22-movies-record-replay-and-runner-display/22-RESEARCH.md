---
phase: 22
phase_name: Movies record, replay and runner display
researched: 2026-12-14
confidence: HIGH
sources:
  - runner/main.c
  - runner/inputs.c
  - runner/inputs.h
  - runner/exit_status.h
  - runner/stop.c
  - runner/stop.h
  - runner/CMakeLists.txt
  - host/cards.c
  - host/cards.h
  - host/disc_image.h
  - include/schwaystation.h
  - src/instance.c
  - src/internal.h
  - src/frame.c
  - src/pad.c
  - tests/runner/tests.cmake
  - tests/runner/inventory.txt
  - tests/cmake/exit_table.cmake
  - tests/cmake/line_budget.cmake
  - tests/hygiene/tests.cmake
  - cmake/SchwaystationTests.cmake
  - docs/runner.md
  - docs/testing.md
  - docs/embedding.md
  - docs/saves.md
  - .planning/REQUIREMENTS.md
  - .planning/preparation/HOSTS-AND-INTEGRATION.md
---

# Phase 22: Movies record, replay and runner display - Research

## User Constraints (from CONTEXT.md)

### Locked Decisions

#### Movie file format
- The movie reuses the existing `--inputs` record grammar (`FRAME p1=DEVICE:BUTTONS:LX,LY,RX,RY p2=...`, plus
  `lid=` and `disc=` records) under a mandatory header block, a `---` separator and a hash trailer. A missing
  frame holds the previous snapshot, so the grammar is already a delta and a 60-minute movie with a few thousand
  changes stays in the hundreds of kilobytes. — **Reversibility:** one-way — `docs/runner.md` publishes it, the
  Phase 23 BK2/PJM importers emit it, and a saved movie outlives the build that wrote it.
- Mandatory header keys, one per line: `schway-movie 1`; `core behaviour=<n> state-format=<n>`; `profile
  board=<name> region=<name> flags=<hex> disc-flags=<hex>` (the resolved profile after auto-region, not the CLI
  defaults); `frames <n> stop=<reason>`; `bios sha256=<hex>|none`; `disc count=<n>` with one `disc <index>
  sha256=<hex>` line per playlist member; `lag total=<n>`. A `library <major>.<minor>.<patch>` line is written
  but informational and never compared. — **Reversibility:** one-way — the same published contract.
- The key set is closed within a version: an unknown, missing or duplicated key is refused, and any addition
  needs a new `schway-movie <n>` version line. — **Reversibility:** one-way — the rule decides whether old
  readers keep working, and it is only cheap to choose while version 1 is unpublished, which is now.
- No per-frame hash chain. Replay recomputes the final frame, audio and state hashes and compares them with the
  `hash frame=<hex> audio=<hex> state=<hex>` trailer; a chain would add about 14 MB to a long movie and would
  check nothing the final hashes do not. `state=` is omitted for disc movies, where the runner already refuses
  `--hash-state`.
- Lag is carried twice: `lag total=<n>` in the header and one `lag <frame>` marker per lagged frame. Replay
  recomputes lag and refuses when a marker or the total disagrees, so a desync is named at its frame instead of
  only at the end.
- Strict reader: refuse a bad or unknown version, a missing, unknown or duplicate key, an unknown record keyword,
  a frame that decreases or exceeds `frames`, two conflicting input records for one frame, a duplicate or
  out-of-range `lag` marker, any non-ASCII byte, a CR without LF, and any byte after the trailer. Only blank
  lines and `#` comments are ignored. Every refusal is line-numbered and names expected against found, mirroring
  the existing `ERR_STATE_DISC` style.
- The implementation is a new `runner/movie.c` and `runner/movie.h`, with the body-line parser exported from
  `runner/inputs.c` so both readers accept the same records and cannot drift. C code is outside the counted
  repository-check budget.

#### CLI surface
- The options are `--record-movie FILE` and `--replay-movie FILE`: verb first, one value each, like every other
  runner option. A bare `--movie FILE` plus a mode flag was rejected because it needs two-flag validation and
  makes the meaning depend on option order. — **Reversibility:** costly — the CLI, `--help`, `docs/runner.md` and
  the tests all publish it.
- Recording captures what the run actually saw, so `--inputs` is optional and an idle movie is valid. Replay is
  the only input source: `--inputs` is refused, and so are `--bench`, `--load-state` and `--cheat`. `--frames`
  is optional on replay (absent means the movie's own length, a smaller value replays a prefix, a larger value is
  a usage error). `--hash*`, `--png`, `--state-at-frame`, `--save-dir`, `--tty`, `--trace` and `--stop-on` are
  allowed because they change output or stop policy, never input. — **Reversibility:** costly — same public
  surface, and the refusal set is what keeps a replay deterministic.
- A replay applies the movie's recorded profile. An explicit `--machine` or `--region` that disagrees with it is
  a usage error, not a silent override.
- Exit status 9, named `movie`, is added for a rejected movie file or an identity mismatch; status 6 is already
  `fixture`. The enum in `runner/exit_status.h`, `--help` and `docs/runner.md` change together, because
  `runner.exit_table` compares the last two line for line.
- The movie file is written atomically through the existing `schway_host_file_save_atomic` (temp, fsync, rename)
  and finalised on SIGINT or SIGTERM; a write failure is status 1.

#### Display output
- A recorded or replayed session always prints one summary line, `movie frames=<n> time=HH:MM:SS.mmm lag=<n>`,
  which satisfies MOVIE-05's emulated-time and lag reporting without flooding a log. The per-frame input display
  is behind `--input-display`, which prints one line only when the effective snapshot changes, plus a baseline
  line for the first frame: `input frame=<n> time=HH:MM:SS.mmm p1=<glyphs> p2=<glyphs> lag=<n>`, with `lid=` and
  `disc=` records shown when they change. The glyphs reuse the input-script vocabulary in its documented order
  `UDLRSsTOXQ1234<>M`, `.` for released, and `:lx,ly,rx,ry` for a DualShock. Without the flag a 1,000,000-frame
  movie prints two lines, not a million.
- Emulated time is computed in 64-bit integers from the core's own frame-rate rational returned by
  `schway_get_info`, never from a nominal 59.94 or 50: `us = frame_index * fps_den * 1000000 / fps_num`, truncated,
  then split with integer division. NTSC is `53693175/897619` and PAL `53203425/1069484`, which are the console's
  line-derived rates rather than the broadcast ones; at 216,000 frames the difference is about 7.4 seconds.
- The display prints axes in the input script's order (left X, left Y, right X, right Y) by reordering from
  `schway_input.axes`, which stores right X, right Y, left X, left Y. Printing the struct order would mislabel
  every stick.
- The existing `lag frames=N` line stays byte-identical, and every new line is gated behind a movie option so no
  current stdout assertion changes.

#### Recording and replay semantics
- A recording samples the effective controller and disc-control snapshot on change, the per-frame lag flag, the
  real frame count and the stop reason. It records the resolved profile and the identities of everything that
  can change the frame stream, so a replay either reproduces the run or refuses before it starts.
- Replay order is: parse and validate the whole file, compare identities, then run. A refusal therefore never
  runs a frame.

#### Decided autonomously
- New `runner/movie.c` and `runner/movie.h`, sharing the body-line parser.
- No per-frame hash chain; final hashes only.
- No card digests in version 1; the hash trailer catches a card divergence.
- `--cheat` is refused in Phase 22.
- No committed movie fixture; each test generates its movie.
- The time format is pinned by a test that asserts frame 1 is 0 and the summary is the end of the last frame.

### Claude's Discretion

None — every question was decided or delegated by the standing autonomous guidance.

### Deferred Ideas (OUT OF SCOPE)

- Starting a movie from a save state (a start frame plus state identity) — Phase 23's PJM import refuses
  state-start movies, so the field would have no consumer yet.
- Card digests in the header — the hash trailer already catches a card divergence.
- A TASVideos-style 59.94 label alongside the console rate — a separate optional label, not emulated time.
- A committed golden movie fixture — generated per test instead, to avoid pinning the behaviour revision.

## Summary

Phase 22 is a runner-only delta. The core, the public header and the state format do not change; no new
dependency, fixture or public API is needed. Everything the phase needs already exists in the runner: a bounded,
line-numbered text parser (`runner/inputs.c`), a per-frame input applier with a cursor and snapshot
(`schway__inputs_apply_frame`), the per-frame lag flag (`schway_run_result.lag`), all three hash oracles
(`print_hash`, `print_audio_hash`, `print_state_hash`), a bounded disc identity (`runner_disc_identity`), the BIOS
digest (`schway_get_bios_info`), the behaviour revision and state format (`schway_get_versions`), the console
frame-rate rational (`schway_get_info`), and an atomic temp-fsync-rename writer
(`schway_host_file_save_atomic`). The work is to add `runner/movie.c`/`runner/movie.h`, wire two options and one
display flag into `runner/main.c`, and publish the format and exit status 9 in `docs/runner.md`.

Four facts shape the plan more than anything else:

1. The runner's initial input snapshot is a zeroed `schway_input` (all devices `NONE`, all axes `0`), while the
   script parser's `.` encoding yields axes `128`. Recording must therefore record only the events the run
   actually applied, never a synthesised `.` record; an idle movie is then an empty body and replays exactly
   (`runner.inputs.script` already proves an empty script equals no input).
2. `--frames` is resolved in `parse_options`, before any file is read, and the frame loop reads `opt->frames`.
   Replay's "absent `--frames` means the movie's length" needs a local frame count in `run()` plus deferred
   `--png`/`--state-at-frame` bounds.
3. Audio is drained only when `--hash-audio` is given. A recording and a replay both need the audio digest for
   the trailer, so the drain must also happen for a movie even when the flag is absent. Draining the
   host-delivery ring does not change the frame or state hash.
4. `--multitap-port1`/`--multitap-port2` are applied to the effective snapshot every frame and are a serialized
   state field (`pad.multitap`). The plan records them as the mandatory header key
   `multitap port1=<0|1> port2=<0|1>` in version 1, applies them on replay, and refuses an explicit disagreement.

**Primary recommendation:** Build `runner/movie.c` as a pure text module with no core access, feed it from the
existing frame loop (applied-event range plus the per-frame lag flag), and let `main.c` own every identity and
hash. Add a `movie` unit target beside `schwaystation-test-trace-format` so the formatter, glyph order, axis order
and time arithmetic are tested without an instance.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Movie text format (parse, validate, format) | Runner (`runner/movie.c`) | — | The format is a host contract; the core never reads a file or a clock |
| Movie identity (BIOS, disc, behaviour, profile) | Runner (`runner/main.c`) | Host provider (`host/disc_probe.c`, `host/disc_image.c`) | The runner already owns `runner_disc_identity`, the BIOS digest and the resolved profile |
| Input application | Runner (`runner/inputs.c`) | Core (`schway_set_input`, `schway_set_lid`, `schway_swap_disc`) | One applier for both readers; the core owns the latch |
| Hash oracles | Runner (`runner/main.c`, `runner/frame_hash.c`) | Core (`schway_get_video`, `schway_get_audio`, `schway_save_state`) | The hashes are runner-side definitions, not core state |
| Emulated time | Runner | Core (`schway_get_info` rational) | Integer arithmetic over the core's own rational; no wall clock |
| Atomic file write | Host (`host/cards.c`) | Runner | Reuse the shipped temp-fsync-rename writer; the core never opens files |
| Signal finalisation | Runner (`runner/stop.c`) | — | The loop already stops between frames; the write happens after it |

## Project Constraints (from CLAUDE.md / AGENTS.md)

These carry the same authority as the locked decisions:

- **Integer-only.** No floating point anywhere in the deliverables, including the movie's time formatting. No
  `double`, no `%f`, no `snprintf` with a float.
- **Deterministic, bounded.** The same inputs give the same frame, audio and state hashes on every platform. The
  core never reads a wall clock, a file or the environment; the runner supplies disc sectors and the BIOS.
- **No new dependency.** "Another copy and paste beats another dependency." The movie format uses the existing
  SHA-256, the existing atomic writer and the existing parser.
- **Tested and documented together.** Every behaviour change lands with a test that `cmake --workflow --preset ci`
  runs. The README stays user-facing and short; testing, CI and maintainer docs live in `docs/`.
- **Proportional gates.** Repository-check code is CMake `-P` or POSIX sh, with an absolute line count per phase
  declared in `REQUIREMENTS.md` before Plan 1. Every gate names the fault it prevents.
- **Evidence is a command, an exit status and a run URL**, never a committed log. Run from the repository root.
- **Plan shape.** Plan 1 lands the CMake skeleton and the per-directory test inventories; later plans run in
  parallel waves where they share no inventory or header. A plan past 30 minutes is split. No test is "non-gating".
- **Branch, then pull request.** Never commit on `main` once a remote exists.
- **Clean tree.** No BIOS, disc, executable, memory-card or state bytes except fixtures in
  `tests/fixtures/manifest.txt`. A movie file is generated per test, never committed (also a locked decision).
- **Style.** Small modules, one per chip, plain control flow, fixed-width integer types. Public names start with
  `schway_`; internal cross-file names start with `schway__<module>_`. A hardware comment says what the hardware
  does and cites its source. No planning IDs in code, test names or user docs.

## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| MOVIE-01 | The runner records a frame-exact movie in an own text format that carries the input schedule, lag frames, BIOS identity, disc identity, profile and behaviour revision. | Findings 1, 2, 3, 5, 6; Implementation approach (writer data flow) |
| MOVIE-02 | The runner replays a movie and reaches the same frame, audio and state hashes as the original run; a mismatched BIOS, disc or behaviour revision is refused with a specific reason. | Findings 3, 4, 8; Implementation approach (reader data flow); Risks |
| MOVIE-05 | The runner prints emulated time and an input display for a recorded or replayed session, and reports the lag-frame count. | Findings 3, 4, 10; Display design in Implementation approach |

## Findings

### 1. Existing runner structure (`runner/main.c`, 2,777 lines)

**Options struct** — `typedef struct options` at `runner/main.c:403-464`. Every option has one field; flags are
`int`, values are `const char *`, frame counts are `uint32_t`. A new option adds one field here and one `else if`
branch in `parse_options`. The relevant existing fields: `frames` (404), `frames_set` (417), `bench` (405),
`hash`/`hash_audio`/`hash_vram`/`hash_state` (406-409), `inputs` (418), `save_dir` (419), `multitap[2]` /
`multitap_set[2]` (420-421), `region_set` (425), `machine_set` (432), `board` (433), `bios` (441), `disc` (442),
`patch` (443), `exe` (446), `boot_set`/`boot_fast` (447-448), `tty` (449), `stop_mailbox` (450), `trace` (451),
`keep_going` (454), `region` (455), `printed` (456).

**Parse function** — `parse_options` at `runner/main.c:683-1240`. Ordering facts a movie option must respect:

- `--frames`/`--bench` at 699-708 reject a second occurrence and require `1..FRAMES_MAX` (`FRAMES_MAX` is
  `1000000u` at 140). `frames_set` is set at 707.
- `--inputs` at 736-744: one value, no leading `-`.
- `--machine` at 902-917 maps nine tokens inline; `--region` at 918-934 maps `auto` to `0u`.
- `--boot` at 978-990, `--tty` at 991-992, `--stop-on` at 993-1001, `--trace` at 1002-1014.
- `--probe` at 1038-1043; the probe exclusivity list is at 1162-1177 (non-test build) and 1136-1154 (test
  build). **Every new option field must be added to both exclusivity lists** or `--record-movie --probe` would be
  silently accepted.
- The `--library-inventory` exclusivity list is at 1075-1095, with the same requirement.
- The state options are at 1120-1134; `--hash-state` with `--disc` is refused at 1108-1110.
- The frame default is at 1227-1232: `if (o->frames == 0u && (o->exe != NULL || o->bios != NULL)) o->frames =
  EXE_FRAMES_DEFAULT;` (`EXE_FRAMES_DEFAULT` is `600u` at 141) and then `if (o->frames == 0u) return
  usage("--frames N or --bench N is required");`. **Replay must skip both.**
- The `--png` and `--state-at-frame` bounds are at 1233-1238, checked against `o->frames`. **Replay with no
  explicit `--frames` must defer these to `run()`.**

**Validation / refusal order** — the same function, in order: library-inventory exclusivity (1075), bios+exe
(1096), disc needs bios (1099), disc+exe (1102), boot (1105), hash-state+disc (1108), patch (1111-1119), state
options (1120-1134), probe exclusivity (1136/1162), tty (1178), stop-on (1181), trace (1184-1196),
no-stop-on-fault (1197), serial naming (1200-1208), test hooks (1209-1226), frame default (1227), png/state
bounds (1233-1238). A movie refusal set should be inserted as one contiguous block; the natural place for the
"replay refuses X" checks is immediately after the probe/library-inventory blocks and before the frame default,
because the frame default depends on whether a replay is in progress.

**Frame loop** — `for (uint32_t n = start_frame; n <= opt->frames && status == SCHWAY__EXIT_OK; n++)` at
`runner/main.c:2523-2637`. Sequence inside one iteration:

| Step | Lines | Detail |
|------|-------|--------|
| Apply input events | 2524-2533 | `schway__inputs_apply_frame(inst, &movie, &input_cursor, &input_snapshot, n, disc_image)` — only when `opt->inputs != NULL`. **This is where the applied-event range `[old_cursor, new_cursor)` is observable.** |
| Multitap overlay | 2534-2544 | `input_snapshot.multitap[port] = opt->multitap[port]`, then `controllers[port][0]` is filled from the flat fields when the tap is on |
| Apply snapshot | 2545-2551 | `schway_set_input(inst, &input_snapshot)` |
| Cheats | 2552-2556 | `schway__host_cheats_apply` |
| Run the frame | 2557-2562 | `schway_run(inst, &budget, &res)` when `opt->exe != NULL \|\| bios_disc_trace`, else `schway_run_frame(inst, &res)` |
| Lag count | 2571-2573 | `if (st == OK && opt->inputs != NULL && res.lag != 0u) lag_frames++;` — **gated on `--inputs`; a movie must count lag too** |
| Record last frame | 2579 | `ran = n;` |
| Audio drain | 2580-2587 | only when `opt->hash_audio` — **a movie needs the digest too** |
| TTY | 2588-2590 | `tty_drain` |
| Fault | 2597-2601 | `res.stop == SCHWAY_STOP_FAULT` → `faulted = 1`, status 7, break |
| PNG | 2602-2604 | `n == opt->png_frame` |
| State | 2605-2607 | `n == opt->state_frame` |
| Hook | 2610-2613 | `res.stop == SCHWAY_STOP_HOOK` → `exit_code` |
| Mailbox | 2616-2626 | `ended = 1` on done, status 6 on fault/CRC |
| Signal | 2631-2636 | `if (schway__stop_requested()) { ended = 1; break; }` |

**Where `--hash*` values are computed and printed** — after the loop, in this fixed order:

- `print_hash` at 1645-1663, prints `frame %lu sha256 %s` (1661) for frame `ran`.
- `print_audio_hash` at 1715-1723, prints `audio sha256 %s` (1721).
- `print_state_hash` at 1732-1772, prints `state sha256 %s` (1769).
- `print_vram_hash` at 1940+, prints the `vram` line.
- The existing `lag frames=N` line at 2705-2707, gated on `opt->inputs != NULL`.
- The bench report at 2708-2713.

The post-loop order is: hang (2647), tty (2656), fault (2659), trace (2665-2685), exit code (2686), unbuilt
(2690), hash (2693), audio (2696), state (2699), vram (2702), lag (2705), bench (2708), cards flush (2714). New
movie lines should go after `lag frames=` and before the bench report so a script sees hashes, then the movie
summary, then the timing report.

**Where disc and BIOS identity come from** — `runner_print_bios_info` at 320-335 calls
`schway_get_bios_info` and prints `bios flags=%s status=%s region=%s sha256=%s` (331-333) from
`info.sha256[32]` (`include/schwaystation.h:275-281`). `runner_disc_identity` at 1876-1936 hashes 16 user-data
sectors of the first data track plus the ISO9660 boot name (`RUNNER_DISC_IDENTITY_SECTORS = 16u`,
`RUNNER_DISC_USER_DATA_BYTES = 2048u` at 1874). It is **called only at 2429-2433**, and only when the provider has
no identity and a state option is present:

```c
if (source->identity_size == 0u &&
    (opt->state_frame != 0u || opt->load_state != NULL) &&
    runner_disc_identity(source, opt->disc, descriptor.identity_sha256)) {
    descriptor.identity_size = (uint32_t)sizeof descriptor.identity_sha256;
}
```

It is `static`, so a movie module cannot call it. For per-playlist-member identities, `host/disc_image.h` offers
`schway_disc_image_count` (282), `schway_disc_image_select` (283-285) and `schway_disc_image_path` (286), and the
playlist limit is `SCHWAY_DISC_IMAGE_PLAYLIST_LIMIT 32u` (34). **Recommendation:** keep the function in `main.c`
and have `main.c` compute all member digests into a fixed `uint8_t[32][32]` array, passing it to the movie module.
That avoids exporting a static that depends on `host/disc_probe.c`.

**Profile resolution** — `run()` computes the profile at `runner/main.c:2391-2407`:

```c
profile.region = selected_region;
profile.flags = opt->tty ? SCHWAY_PROFILE_DEBUG_PORT : 0u;
if (opt->board == SCHWAY_BOARD_PU7 || opt->board == SCHWAY_BOARD_PU8_EARLY) profile.flags |= SCHWAY_PROFILE_GPU_V0;
profile.disc_flags = opt->disc != NULL ? SCHWAY_PROFILE_CD_LICENSED : 0u;
profile.board = opt->board;
```

`selected_region` comes from `schway__region_resolve` at 2353-2356; its default is `SCHWAY_REGION_NTSC_U`
(`runner/region.c:92`), matching the core's create default (`src/instance.c:420`). `--boot fast` appends
`SCHWAY_PROFILE_FAST_BOOT` and re-applies the profile at 2442-2450, so **the recorder must read the flags after
that point**. `profile.board == 0` means "inherit"; the create default is PU18 (`src/instance.c:421`), so the
header's `board=` token must map `0` to `pu18`. There is **no `schway_get_profile`** (grep finds none in
`include/` or `src/`), so the resolved profile must be carried from these locals.

Board tokens and values: `pu7`=1, `pu8-early`=2, `pu8-late`=3, `pu18`=4, `pu20`=5, `pu22`=6, `pu23`=7, `pm41`=8,
`pm41-2`=9 (`include/schwaystation.h:38-46`). Flags: `DEBUG_PORT`=1, `CD_LICENSED`=2, `GPU_V0`=4, `CD_UNLOCK`=8,
`FAST_BOOT`=16 (`127-131`). Regions: `NTSC_J`=1, `NTSC_U`=2, `PAL`=3 (`34-36`). Region names already exist in
`runner_region_name` at `runner/main.c:294-302`.

### 2. The input script loader (`runner/inputs.c`, 519 lines; `runner/inputs.h`, 54 lines)

**Public surface** (`runner/inputs.h:44-52`):

```c
schway__inputs_status schway__inputs_load(const char *path, schway__input_movie *movie, schway__inputs_error *error);
schway__inputs_status schway__inputs_validate_disc_controls(const schway__input_movie *movie, uint32_t disc_count, schway__inputs_error *error);
schway_status schway__inputs_apply_frame(schway *inst, const schway__input_movie *movie, size_t *cursor, schway_input *snapshot, uint32_t frame, const schway_disc_image *disc_image);
void schway__inputs_release(schway__input_movie *movie);
```

`schway__input_movie` is `{ schway__input_event *events; size_t count; }` (27-30). `schway__input_event` is
`{ uint32_t frame; uint32_t line; uint32_t kind; uint32_t value; schway_input input; }` (19-25), and `kind` is
one of `INPUT`, `LID`, `DISC` (13-17). `schway__inputs_error` is `{ uint32_t line; const char *reason; }` (39-42)
— note `reason` is a `const char *` to a static string, so it **cannot carry formatted expected/found values**.

**The record parser** — the static `line()` at `runner/inputs.c:172-251` is the whole body-line parser. It strips
a `#` comment (175-178), tokenises on spaces/tabs into at most 4 fields (179-200), treats zero fields as "not
present" (201-204), requires 2 or 3 fields (205-208), parses the frame with `decimal(..., SCHWAY__INPUTS_MAX_FRAME,
...)` and rejects `0` (209-213), handles `lid=open` / `lid=closed` / `disc=N` for the 2-field form (217-233), and
handles `p1=`/`p2=` for the 3-field form (234-250). It zeroes the event and sets `event->input.size` (214, 239).
Helpers it uses: `decimal` (20-38), `split` (40-54), `buttons` (56-106), `axes` (108-127), `port` (129-170).

**`axes` reorders** the script's `lx,ly,rx,ry` into the struct's `rx,ry,lx,ly` (`runner/inputs.c:122-125`); the
struct order is documented at `include/schwaystation.h:237` (`/* right X, right Y, left X, left Y; centre is 128 */`).
The inverse reorder is what the input display needs.

**Button bits** (`runner/inputs.c:66-100`, verbatim): `s`=1<<0, `<`=1<<1, `>`=1<<2, `S`=1<<3, `U`=1<<4, `R`=1<<5,
`D`=1<<6, `L`=1<<7, `3`=1<<8, `4`=1<<9, `1`=1<<10, `2`=1<<11, `T`=1<<12, `O`=1<<13, `X`=1<<14, `Q`=1<<15, and
`M` sets `analog` (84-90). The **documented glyph order** `UDLRSsTOXQ1234<>M` (CONTEXT) is not the bit order, so
the display formatter needs an explicit ordered table.

**`same_input`** at 253-266 compares `size`, `reserved0`, and for both ports `device`, `buttons`, `analog_button`
and the four axes. It deliberately ignores `multitap`, `controllers` and `guns`.

**`schway__inputs_apply_frame`** at 485-510: while the next event's frame is `<= frame`, advance the cursor and
apply it — `INPUT` copies the event's `input` into `*snapshot` and calls `schway_set_input` (492-495), `LID` calls
`schway_set_lid` (496-498), `DISC` resolves through `schway_disc_image_select` and calls `schway_swap_disc`
(499-507). The cursor is a plain `size_t` and the snapshot is caller-owned. **The cursor/snapshot semantics are
exactly what a recorder needs:** capture the cursor before and after the call and copy the consumed range.

**Validation bounds** (`runner/inputs.c`): file size `INPUTS_FILE_MAX_BYTES = 64u * 1024u * 1024u` (9, checked at
319-322), record cap `INPUTS_RECORDS_MAX = 1000000u` (10, checked at 388-393), growth capped at the record limit
(394-404), sort by `(frame, line)` at 425-427, and the conflicting-input check at 428-443. The ASCII scan `ascii`
at 276-295 rejects `byte > 0x7Eu`, control bytes other than tab, and a CR not followed by LF.

**What must be exported for `runner/movie.c`:**

- Rename `line` → `schway__inputs_parse_line(char *text, uint32_t number, schway__input_event *event, int *present, const char **reason)`
  and declare it in `inputs.h`. This is the body-line parser the CONTEXT requires both readers to share. It
  mutates `text`, so the movie reader must own a writable line buffer.
- Rename `same_input` → `schway__inputs_same` and declare it, for the movie reader's conflicting-record check.
- Optionally export `ascii` as a line-numbered scan. Its reason strings say "input must contain printable ASCII",
  so the movie reader should either pass its own message or keep a local copy; the byte rules themselves are
  identical.
- `decimal` and `split` can stay static if the movie header parser has its own numeric/hex helpers; the header
  grammar (`key=value`) differs from the body grammar.

`runner/inputs.c` includes `"disc_image.h"` (line 7), which resolves through the `schwaystation-host` target
(`runner/CMakeLists.txt:38`). `runner/movie.c` should not need `disc_image.h` if `main.c` owns disc access.

### 3. Identity sources

**BIOS** — `schway_get_bios_info` fills `schway_bios_info { size; flags; uint8_t sha256[32]; status; region; }`
(`include/schwaystation.h:275-281`). The runner prints it as `bios flags=... status=... region=... sha256=...`
(`runner/main.c:331-333`) using `schway__sha256_hex` (`runner/sha256.h`). For a run with no `--bios`, the movie
header must write `bios sha256=none`; the reader compares `none` against "no BIOS loaded".

**Disc** — one digest per playlist member. Member 0 is `schway_disc_image_disc(disc_image)` (`host/disc_image.h:281`);
members 1..n-1 come from `schway_disc_image_select(image, index, &disc)` plus
`schway_disc_image_path(image, index)`. `runner_disc_identity` needs both the `schway_disc *` and the path (it
calls `schway__disc_probe_region(path, &probe)` at `runner/main.c:1894`). Identity covers only the first 16
user-data sectors plus the boot name, so **a patch that changes later sectors is not covered by the disc digest**
(see Risks).

**Versions** — `schway_get_versions` (`src/instance.c:373-394`) fills
`schway_versions { size; library_major, library_minor, library_patch; api; abi; behaviour_revision; state_format; }`
(`include/schwaystation.h:170-177`). The values come from `src/internal.h:23-25`:

```c
#define SCHWAY__ABI_VERSION 1u
#define SCHWAY__BEHAVIOUR_REVISION 21u
#define SCHWAY__STATE_FORMAT 22u
```

So the header's `core behaviour=<n> state-format=<n>` is `21` and `22` today, and the `library` line is
`v.library_major.minor.patch` (`runner/main.c:349-358` shows the format). `api` is 12
(`docs/embedding.md:766`).

**Frame rate** — `schway_get_info` (`src/instance.c:496-524`) fills
`schway_info { size; width, height; fps_num, fps_den; sample_rate_num, sample_rate_den; max_audio_frames; region; }`
(`include/schwaystation.h:195-202`). The rates are set from `inst->region` at `src/instance.c:512-520`: PAL
`53203425/1069484`, else `53693175/897619`. **`schway_get_info` must be called after `schway_set_profile`** so the
region is the resolved one; the region cannot change after the first frame because the profile locks
(`src/instance.c:468-470`). NTSC `53693175/897619` is ≈59.8172 fps; at 216,000 frames the elapsed time differs
from 59.94006 fps by ≈7.39 s, consistent with the CONTEXT's "about 7.4 seconds".

### 4. Hash oracles

| Flag | Covers | Legal when | Output line | Code |
|------|--------|-----------|-------------|------|
| `--hash` | SHA-256 over the video metadata as 13 little-endian u32 words, then the display rows top to bottom (RGB555 little-endian u16, or packed RGB24) | always | `frame <N> sha256 <64 hex>` where `N` is the last frame that ran | `runner/main.c:1645-1663`; algorithm in `runner/frame_hash.h` and the file header comment at 16-25 |
| `--hash-audio` | SHA-256 over every drained left/right sample through the last frame, as signed 16-bit little-endian, no padding | always; drains at most 887 pairs per frame | `audio sha256 <64 hex>` | `runner/main.c:1667-1723`; the 887 cap and drop check at 1673-1695 |
| `--hash-state` | SHA-256 of the saved state **after** its 24-byte header; with `--cheat`, also a domain string, a version byte and the encoded cheat state | **refused with `--disc`** (`runner/main.c:1108-1110`) | `state sha256 <64 hex>` | `runner/main.c:1728-1772` |
| `--hash-vram` | SHA-256 of all 1024×512 VRAM words with bit 15 cleared, row-major, low byte first | always | `vram sha256 <64 hex>` | `runner/main.c:1940+` |

`STATE_HEADER_SIZE` is `24u` (`runner/main.c:1728`); the header layout is documented at
`docs/embedding.md:693-751` (magic 0-7, format 8-11, behaviour 12-15, total 16-19, body CRC-32 20-23).

**For a movie, all three digests must be computed even when the user did not pass the flag**, because the trailer
is the replay oracle. The frame and state digests are computed once after the loop; the audio digest requires the
per-frame drain at 2580-2587, so that condition must include "recording or replaying". Draining the host-delivery
ring does not change the frame or state hash: "That output ring is not part of a save state" (`docs/embedding.md:734-736`).

### 5. Atomic file writing

`schway_host_file_save_atomic` is declared at `host/cards.h:61-64`:

```c
/* Writes any bytes through the card temp-to-fsync-to-rename pattern, with no
   card-size or format check, so a non-card file is never left partial. */
schway_host_card_status schway_host_file_save_atomic(const char *path, const void *bytes,
                                                      size_t size);
```

Defined at `host/cards.c:797-802`, forwarding to `schway__host_cards_publish_atomic` (644-727). Semantics read
from that function: NULL/empty path or NULL bytes → `ERR_ARGUMENT` (647-649); a temp sibling named
`<path>.schwaystation.tmp.<0..63>` is opened with `O_CREAT|O_EXCL` (42-54, 669-684); the bytes are written,
`fflush`ed and `fsync`ed (`_commit` on Windows) (698-709, 83-90); the file is closed; the temp is renamed over the
destination (`MoveFileExA` with `MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH` on Windows) (714-721, 92-102);
on any failure the temp is unlinked and `ERR_IO` is returned (722-726). It does **not** fsync the directory.

It is reachable from `runner/main.c` today: `runner_write_state` calls it at 1860, and `main.c` already includes
`"cards.h"` (106) and links `schwaystation-host` (`runner/CMakeLists.txt:38`).

**Status-combining precedent:** `runner_cards_flush` (1430-1483) sets `SCHWAY__EXIT_FAILURE` only `if (status ==
SCHWAY__EXIT_OK)`, so a card write failure never masks a fault or a hang. The movie write should follow the same
rule; CONTEXT's "a write failure is status 1" is satisfied whenever the run itself succeeded.

### 6. Signal handling

`runner/stop.c` (33 lines): a single `static volatile sig_atomic_t stop_flag` (7), a handler that only stores to
it (9-13), `schway__stop_install` which catches `SIGINT` and `SIGTERM` and preserves an inherited `SIG_IGN`
(17-28), and `schway__stop_requested` (30-33). It is installed once in `main` before `run()` (`runner/main.c:2769`).

The loop checks `schway__stop_requested()` only at the **end** of an iteration (`runner/main.c:2631-2636`), so a
signal always lands between whole frames: `ran` is the last completed frame, the frame's PNG and state are already
written, and the status stays 0. **A recording finalises naturally** if it is written after the loop, because the
write is reached on every exit path from the loop (cap, signal, mailbox, hook, fault, hang). No signal handler
touching the movie buffer is needed or allowed.

The test hook `SCHWAY_RUN_RAISE_AT=N` raises `SIGTERM` from inside frame N (`runner/main.c:133-138, 2574-2578`),
and the installed runner has no such hook. The `runner.stop` test uses a second binary built with that define.

### 7. Test harness facts (`tests/runner/tests.cmake`, 3,085 lines)

**Registration** — `schway_add_test` is defined at `cmake/SchwaystationTests.cmake:17-36`:

```cmake
schway_add_test(NAME n COMMAND cmd... LABELS l... TIMEOUT seconds [COST c] [PASS_REGEX re])
```

`NAME`, `COMMAND`, `LABELS` and `TIMEOUT` are required; `TIMEOUT` is multiplied by
`SCHWAYSTATION_TIMEOUT_SCALE` (25); `COST` defaults to 1 (22-24); `PASS_REGEX` routes the command through
`tests/cmake/expect_fail.cmake` with `CODE 0` (26-31), because CTest's pass-regex would override a non-zero exit.
The exact inventory check is `schway__tests_check_inventory` at 42-85: the registered `(name, labels)` set must
equal the union of the `tests/<dir>/inventory.txt` files the preset selects, and configure fails naming the
difference. **Every new test needs a sorted line in `tests/runner/inventory.txt`** in the form
`name<TAB>labels` with labels sorted and comma-separated (format comment at `cmake/SchwaystationTests.cmake:9-10`;
`tests/runner/inventory.txt` is 72 lines). No `tests/inventory/<preset>.txt` change is needed because `runner` is
already selected by every lane that runs it.

**Script-mode helpers** (inside `if(CMAKE_SCRIPT_MODE_FILE)`, `tests/runner/tests.cmake:5-28`):

- `expect_exit(code regex)` (9-17) runs the runner with `RUN` and `ARGN`, merges stdout and stderr into one
  variable, and fails unless the exit is exactly `code` and the merged output matches `regex`.
- `refuse()` (20-25) passes only for exit 2 with `usage`.
- `unit(case)` (28-34) runs `schwaystation-test-runner` (or another unit binary via `UNIT`) and requires exit 0.

**Case dispatch** — the file is one `-DCASE=<name>` script; the `runner_check` variable is
`${CMAKE_COMMAND} -DRUN=$<TARGET_FILE:schwaystation-run> "-DEMULATOR=${runner_emulator_bars}"` (2665-2666), and a
case is invoked as `${runner_check} -DCASE=<name> [-D...] -P ${CMAKE_CURRENT_LIST_FILE}`.

**`runner.continue`** (2053-2246) is the model for a multi-step movie test: `run_ok(label ...)` (2064-2071)
requires exit 0 and captures the merged output; `run_fails(label expected regex ...)` (2072-2078) requires an exact
exit and a matching message; negative controls are generated with `file(READ)`/Python (e.g. a truncated state at
2172-2178) and each isolates one rule ("truncated state" 5, "missing state" 1, "saved frame equal to the cap" 2,
"both state options" 2, "load without save directory" 2, "oversize state" 5, "unwritable state" 1, 2179-2207).

**Input-script model** — `inputs_script` (2247-2299) is the closest existing test: it writes scripts with
`file(WRITE)`, runs with `--hash --hash-state`, extracts the digests with `string(REGEX MATCH ...)`, and asserts
that an **empty script produces exactly the no-input hashes** (2284-2286) and that a button record changes the
state hash (2291-2293). That is the direct evidence that an idle movie must record nothing and that the runner's
zeroed initial snapshot is the right baseline.

**Disc-control model** — `inputs_disc_controls` (1433-1464) runs a 360-frame BIOS-disc playlist movie with
`--inputs` and asserts `lag frames=360`, then asserts two malformed disc-control scripts are refused with exit 2,
empty stdout, and the specific messages `disc swap requires lid=open` / `outside the installed playlist`
(1450-1464). A disc movie test should follow this shape.

**Output-anchoring risk** — several tests match the whole output: `runner.stop` uses
`expect_exit(0 "^frame 5 sha256 ${EXPECTED}\n$" --frames 60 --hash)` (1500) and
`expect_exit(0 "^frames 5\n.*max_rss_kib [0-9]+\n$" --bench 60)` (1501); `runner.bench.format` builds an anchored
report regex (1471-1474). **Any ungated new line breaks these.** Gating every new line behind a movie option is
not optional.

**`--help` assertions** — `runner.cards.multitap` (1504-1510) reads `--help` and requires it to mention both
multitap options. A movie test should assert `--help` names `--record-movie`, `--replay-movie` and
`--input-display`.

### 8. Exit-status plumbing

`runner/exit_status.h` (28 lines) is the single table:

```c
enum { SCHWAY__EXIT_OK = 0, SCHWAY__EXIT_FAILURE = 1, SCHWAY__EXIT_USAGE = 2,
       SCHWAY__EXIT_STATE = 5, SCHWAY__EXIT_FIXTURE = 6, SCHWAY__EXIT_FAULT = 7,
       SCHWAY__EXIT_HANG = 8, SCHWAY__EXIT_UNSUPPORTED = 77 };
```

(lines 7-9) and `schway__exit_statuses[]` at 17-26, one `{code, name, meaning}` row per status. `help()` at
`runner/main.c:337-345` prints `"  %d  %-7s  %s\n"` (342) for every row. `--help` is the only producer.

`runner.exit_table` (`tests/runner/tests.cmake:3047-3050`) runs `tests/cmake/exit_table.cmake` (1-29) against
`docs/runner.md`. It requires **every** `--help` table line to appear as a whole line in the doc (16-21) and the
doc to contain no other line matching `\n  [0-9]+  [a-z]+ [^\n]*` (24-28). `runner.exit_table.self_test` strips
the `8  hang` row from a copy of the doc and requires the checker to fail naming it (3045-3062).

**Exactly what changes for status 9:**

1. `runner/exit_status.h`: add `SCHWAY__EXIT_MOVIE = 9` to the enum (before `UNSUPPORTED`) and one row
   `{SCHWAY__EXIT_MOVIE, "movie", "..."}` between the `hang` and `unsupported` rows.
2. `docs/runner.md:742-755`: add one line after `  8  hang ...` in the same column layout. The name must be
   lowercase letters only (the doc regex `[a-z]+`), and `%-7s` pads `movie` to `movie  `, then two spaces before
   the meaning — i.e. the line reads `  9  movie    <meaning>` (four spaces between `movie` and the meaning).
3. No change to `tests/cmake/exit_table.cmake`, the self test, or the inventory.

A malformed movie file is status 9 (a "rejected movie file"), not 2; an unreadable movie file should follow the
`--inputs` precedent and be status 1 (`runner/main.c:2195-2198`).

### 9. Docs surfaces and the repository-check budget

**`docs/runner.md`** (757 lines) needs:

- **Synopsis** (14-29): add `--record-movie FILE`, `--replay-movie FILE` and `--input-display` to the relevant
  lines, or add one new synopsis line for movie runs. The synopsis is not compared line for line with `--help`
  (only the exit table is), but `--help`'s `synopsis`/`synopsis_rest`/`synopsis_options` constants
  (`runner/main.c:159-219`) must be updated too; note their comment about the smallest ISO C99 translation limit
  (181-182), so keep each literal well under 4,095 bytes.
- **Options table** (31-66): three rows, one each for `--record-movie`, `--replay-movie`, `--input-display`.
- **Usage-error paragraph** (68-77): add the movie refusals (both movie options together, either twice, replay
  with `--inputs`/`--bench`/`--load-state`/`--cheat`, a `--frames` above the movie, a `--machine`/`--region`
  disagreement).
- **A new `## Movies` section** after `## Input scripts` (168-217) and before `## Runner memory cards` (219):
  the versioned format, the header keys, the `---` separator, the body grammar reference, the trailer, the strict
  reader rules, the exit-9 refusals, the atomic write and signal finalisation, and the summary/display lines.
- **`## Stopping`** (714-718): one sentence that a recording is finalised on the same signal.
- **`## Exit status`** (742-755): the status 9 row.

**`docs/testing.md`**: no structural change is required. The label table row `runner` (431) may mention movies;
the "Adding a test" steps (514-529) already describe registration plus the inventory line.

**`docs/embedding.md`**: no change. There is no public API change; `behaviour_revision` stays 21 and
`state_format` stays 22 (`src/internal.h:23-25`, `docs/embedding.md:710-711`). The movie records those values but
does not define them.

**`docs/saves.md`**: no change required. Optionally one sentence that a movie records a run from power-on, not a
state start (the deferred idea).

**Repository-check line budget** — `.planning/REQUIREMENTS.md:61-64` states the inventory is 5,460 lines at
Phase 21 planning start, Phase 21's ceiling is 5,500, and "Any later phase that needs a repository-check change
declares its absolute per-phase ceiling here before Plan 1." The enforced gate is
`tests/hygiene/tests.cmake:6-10`, which runs `line_budget.cmake` over
`scripts/*.sh`, `tests/cmake/*.cmake` and `.githooks/*` with `-DLIMIT=5500`. **Measured at HEAD this session:
5,469 counted lines, 31 lines of headroom.** `tests/runner/tests.cmake` and `tests/runner/inventory.txt` are
**outside** the counted globs, so the movie tests cost zero counted lines. Phase 22 needs a counted change only if
it edits a file under `tests/cmake/`; as scoped it needs none, so no new ceiling is required (and the 5,469
measurement is the number to ratchet to if the limit is touched at ship).

### 10. Existing patterns worth reusing

- **Validate everything before creating the instance.** `run()` loads `--inputs` at 2176-2200 and returns usage
  (2) for a malformed script, printing `schwaystation-run: invalid input movie at line N: reason` plus the
  synopsis (2182-2193). The movie reader should follow this shape but return 9 and omit the synopsis.
- **Disc controls are validated separately, after the disc opens** (`runner/main.c:2296-2313`, calling
  `schway__inputs_validate_disc_controls`), because `disc_count` is only known then. A movie with disc controls
  needs the same two-phase treatment.
- **Error style.** The existing state-disc refusal is a terse status string, `text_state_disc[] = "state disc
  identity mismatch"` (`src/instance.c:665`), printed by the runner as `rejected state <path>: <string>`
  (`runner/main.c:1825-1826`). CONTEXT asks for more: line-numbered and naming expected against found. That
  requires a movie error struct with a `char message[...]` buffer, not the `const char *` used by
  `schway__inputs_error`.
- **`printf` discipline.** 32-bit values print as `(unsigned long)`; 64-bit values must print as
  `(unsigned long long)` with `%llu`, because `unsigned long` is 32-bit on Windows/LLP64.

## Implementation approach

### Recommended module layout

```
runner/
├── movie.h        # format constants, header/identity structs, reader/writer API
├── movie.c        # pure text: header parse/format, body reuse, trailer, strict reader, writer buffer
├── inputs.h       # + schway__inputs_parse_line, schway__inputs_same
├── inputs.c       # rename the two statics and declare them
├── main.c         # options, validation, loop hooks, identities, hashes, display, atomic write
└── CMakeLists.txt # add movie.c to the source foreach at line 9
```

`movie.c` takes **no core instance and no `disc_image`**. `main.c` owns every value that comes from the core or a
host provider and passes plain data in. That keeps the published format independent of the emulator and makes the
formatter unit-testable without an instance.

### `runner/movie.h` — suggested API (names are proposals)

```c
#define SCHWAY__MOVIE_MAX_BYTES (64u * 1024u * 1024u) /* the reader's cap, matching --inputs */
#define SCHWAY__MOVIE_MAX_DISCS 32u                   /* SCHWAY_DISC_IMAGE_PLAYLIST_LIMIT */

typedef struct schway__movie_identity {
    int bios_present;
    uint8_t bios[32];
    uint32_t disc_count;
    uint8_t disc[32][32];
} schway__movie_identity;

typedef struct schway__movie_profile {
    uint32_t board;      /* resolved; 0 means the PU18 default */
    uint32_t region;     /* resolved after auto-region */
    uint32_t flags;
    uint32_t disc_flags;
} schway__movie_profile;

typedef struct schway__movie_error {
    uint32_t line;
    char message[192];   /* "bios sha256 expected <hex> found <hex>" etc. */
} schway__movie_error;

typedef struct schway__movie {
    uint32_t behaviour_revision, state_format;
    uint32_t library_major, library_minor, library_patch;
    schway__movie_profile profile;
    uint32_t frames;
    char stop[16];                       /* closed vocabulary, validated on read */
    schway__movie_identity identity;
    uint32_t lag_total;
    uint32_t *lag_frames;                /* strictly increasing, 1..frames */
    size_t lag_count;
    schway__input_movie events;          /* reused by schway__inputs_apply_frame */
    char hash_frame[65], hash_audio[65], hash_state[65];
    int has_state_hash;                  /* 0 for a disc movie */
} schway__movie;

schway__movie_status schway__movie_load(const char *path, schway__movie *out, schway__movie_error *err);
schway__movie_status schway__movie_check(const schway__movie *movie,
                                         const schway__movie_identity *actual,
                                         const schway__movie_profile *actual_profile,
                                         uint32_t behaviour_revision, uint32_t state_format,
                                         schway__movie_error *err);
void schway__movie_release(schway__movie *movie);

/* Writer: accumulate, then format once, then hand the bytes to the atomic writer. */
typedef struct schway__movie_writer schway__movie_writer;
schway__movie_writer *schway__movie_writer_create(void);
int schway__movie_writer_event(schway__movie_writer *, const schway__input_event *);
int schway__movie_writer_lag(schway__movie_writer *, uint32_t frame);
int schway__movie_writer_finish(schway__movie_writer *, const schway__movie *header_and_hashes,
                                char **bytes, size_t *size); /* caller frees; NULL on overflow */
void schway__movie_writer_destroy(schway__movie_writer *);
```

`schway__movie_status` should mirror `schway__inputs_status`: `OK`, `IO`, `INVALID`, `MEMORY`, so `main.c` maps
`INVALID` → 9, `IO`/`MEMORY` → 1.

**Why a `uint32_t *lag_frames` and not an event array:** a 1,000,000-frame movie with a lag marker every frame
costs 4 MB as `uint32_t`s. As `schway__input_event` records it would cost roughly 276 MB (the struct embeds a full
`schway_input`, which is about 260 bytes). A growable `uint32_t` array is bounded and simple.

**Why a text buffer for the writer:** the writer must produce a file the reader accepts, so the output must be
≤ 64 MiB. Accumulate formatted body lines in a growable buffer capped at `SCHWAY__MOVIE_MAX_BYTES`; a movie that
would exceed the cap is refused (status 1) rather than written unreadable. A 60-minute movie with a few thousand
changes is a few hundred kilobytes.

### Recording data flow

1. `run()` parses the options; `--record-movie` and `--replay-movie` are mutually exclusive and each may appear
   once.
2. After the profile is finalised (after the fast-boot re-set at `runner/main.c:2442-2450`) and after the BIOS is
   loaded (2408) and the disc opened (2434), `main.c` builds `schway__movie_profile` and
   `schway__movie_identity`:
   - `board = profile.board != 0 ? profile.board : SCHWAY_BOARD_PU18`
   - `region = selected_region`
   - `flags` / `disc_flags` = the applied profile values
   - `bios` = `schway_get_bios_info().sha256` when a BIOS is loaded, else `bios_present = 0`
   - `disc_count` / `disc[i]` = `schway_disc_image_count` and one `runner_disc_identity` per member
3. In the loop, before `schway__inputs_apply_frame`, save `size_t before = input_cursor`. After the call, for
   every event in `movie.events[before..input_cursor)`, call `schway__movie_writer_event`. **This records exactly
   what was applied, in order, and nothing else** — no synthesised `.` record, no event beyond `ran`.
4. After the frame runs, `if (res.lag != 0u) schway__movie_writer_lag(writer, n)` and
   `lag_frames++` (the count must no longer be gated on `opt->inputs`).
5. After the loop, compute the frame digest (reuse `schway_get_video` + `schway__runner_frame_hash`), the audio
   digest (already accumulated if the drain condition includes recording), and the state digest (unless a disc is
   attached), and fill `movie.frames = ran`, the stop-reason name, and `lag_total`.
6. Format the whole file, then `schway_host_file_save_atomic(opt->record_movie, bytes, size)`. On failure print
   `schwaystation-run: cannot write movie <path>` and set status 1 only if status is still 0.

The frame loop needs one change to the drain condition:

```c
if (st == SCHWAY_STATUS_OK && (opt->hash_audio || opt->record_movie != NULL || opt->replay_movie != NULL))
```

and one to the lag count:

```c
if (st == SCHWAY_STATUS_OK && res.lag != 0u &&
    (opt->inputs != NULL || opt->record_movie != NULL || opt->replay_movie != NULL))
```

### Replay data flow

1. At the top of `run()`, alongside `--inputs` (2176-2200): `schway__movie_load(opt->replay_movie, &movie_file,
   &err)`. `INVALID` → print `schwaystation-run: invalid movie <path> at line N: <message>` and return 9;
   `IO`/`MEMORY` → return 1.
2. Resolve the frame count: `uint32_t frames = opt->frames != 0u ? opt->frames : movie_file.frames;` and refuse
   `opt->frames > movie_file.frames` with a usage error. Re-check `png_frame <= frames` and
   `state_frame <= frames` here (they were skipped in `parse_options` when `--frames` was absent).
3. Apply the movie's profile instead of the CLI's at the 2391-2407 block. `--tty` then only enables the tty drain;
   it must not add `DEBUG_PORT` to the profile. `--boot` should be refused on replay (its effect is already in the
   recorded `flags`).
4. After the BIOS loads (2408-2416), after the disc opens (2417-2441), and before the loop (2523), call
   `schway__movie_check` with the actual identity and the actual behaviour revision and state format. A mismatch
   returns 9 with a message naming expected against found. An explicit `--machine`/`--region` that disagrees with
   the movie's profile is a usage error (2), checked before this call.
5. The loop applies `movie_file.events` with `schway__inputs_apply_frame`; the condition becomes
   `if (opt->inputs != NULL || opt->replay_movie != NULL)`.
6. After the loop, recompute the three digests and compare them with the trailer. Compare **only when the full
   movie length ran** (`ran == movie_file.frames`); a prefix replay has no trailer to match. Compare lag markers
   and `lag total` per frame as the loop runs (or once at the end from the recorded `lag_frames` list); a
   disagreement names the frame.
7. On a hash or lag mismatch print a specific reason and return 9, but only if status is still 0 (do not mask a
   fault or hang).

`parse_options` must, when `opt->replay_movie != NULL`: skip the `EXE_FRAMES_DEFAULT` assignment and the
"frames required" error (1227-1232), and skip the `--png`/`--state-at-frame` upper-bound checks (1233-1238).
Everything else (the disc-control validation after the disc opens, the `--save-dir` card load, the tty drain)
already works unchanged.

### Display design

- **Time.** One helper, integer only:
  `uint64_t us = (uint64_t)frame_index * (uint64_t)fps_den * UINT64_C(1000000) / (uint64_t)fps_num;`
  The first multiplication must be 64-bit: 1,000,000 × 1,069,484 × 1,000,000 = 1.07×10^18, which fits in
  `uint64_t` (max 1.8×10^19) but overflows `uint32_t`. Split with `h = us / 3600000000`,
  `m = (us / 60000000) % 60`, `s = (us / 1000000) % 60`, `ms = (us / 1000) % 1000`, printed
  `"%02llu:%02llu:%02llu.%03llu"`.
- **Which frame index.** The input display uses `frame_index = frame - 1`, so frame 1 is `00:00:00.000` (the
  CONTEXT's pinned test). The summary uses `frame_index = frames` (the end of the last frame).
- **Glyphs.** A static table in the documented order `U D L R S s T O X Q 1 2 3 4 < > M`, each entry the bit
  from `runner/inputs.c:66-100` (`M` maps to `analog_button`). A released port prints `.`; a connected port prints
  `device:` then the glyphs in table order, then `:lx,ly,rx,ry` taken as `axes[2],axes[3],axes[0],axes[1]`.
- **Change detection.** `schway__inputs_same` on the effective snapshot (after the multitap overlay at
  2534-2544), plus separate lid and disc-index state. The baseline line at the first frame always prints.
- **Gating.** Every new line prints only when `--record-movie`, `--replay-movie` or `--input-display` is present.

## Risks and pitfalls

1. **Idle-movie divergence (highest risk).** The runner's initial `input_snapshot` is zeroed (`runner/main.c:2506-2508`),
   so device `NONE` and axes `0`. The script parser's `.` yields axes `128` (`runner/inputs.c:138-145`). If the
   recorder synthesises a `.` record for the idle state, a replay latches axes `128`, changing `pad.axes`
   (`src/pad.c:347`, copied at 263-264) and therefore `--hash-state`. **Mitigation:** record only the events
   `schway__inputs_apply_frame` actually consumed; an idle movie has an empty body, and
   `runner.inputs.script:2284-2286` already proves an empty script equals no input.
2. **Sparse-movie truncation.** If a recording is cut short, `frames` must be `ran`, the trailer must be the
   hashes at `ran`, and no event beyond `ran` may be written. Because the loop only breaks between whole frames
   and `apply_frame` only applies `frame <= n`, copying the consumed event range is automatically correct — but
   only if the writer is finalised from the same `ran` the trailer hashes.
3. **Silent `--frames` truncation on replay.** A prefix replay cannot match the trailer. Either compare only when
   `ran == movie.frames`, or refuse `--hash*` on a prefix. The planner must pin one. The same applies to
   `--stop-on mailbox`, which can end a replay early.
4. **Axis-order mistake.** `schway_input.axes` and `schway_controller_input.axes` are right X, right Y, left X,
   left Y (`include/schwaystation.h:218,237`). Printing them in struct order mislabels every stick; the input
   display and any writer-side glyph dump must reorder to `lx,ly,rx,ry`.
5. **Locale and float drift.** Never format time with `%f`, `double` or `snprintf` with a float; the core is
   integer-only and the tests compare exact strings. Also print 64-bit values as `unsigned long long` with `%llu`
   — `unsigned long` is 32-bit on Windows, which would truncate a multi-hour `us` value.
6. **Ungated output breaks anchored tests.** `runner.stop:1500-1501` and `runner.bench.format:1471-1474` match the
   whole output. Any new line printed without a movie option fails them.
7. **`--multitap-portN` is not representable (format gap).** Multitap is applied every frame (`runner/main.c:2534-2544`)
   and is a serialized state field (`src/pad.c:24,374`), but the movie grammar and the CONTEXT key list carry no
   multitap. A movie recorded with a tap replays with it off and diverges. **Recommendation:** add one mandatory
   header key `multitap port1=<0|1> port2=<0|1>` while version 1 is unpublished, and apply it on replay
   (refusing an explicit disagreement). The alternative is to refuse `--multitap-*` on both record and replay.
8. **`--cheat` and `--load-state` on record.** Replay refuses both, so recording with either produces a movie that
   cannot be reproduced. Refuse them on record too. `--load-state` also breaks the frame numbering (events before
   the start frame are applied in the first iteration) and matches the deferred "start from a state" idea.
9. **`--patch` and the disc digest.** `runner_disc_identity` hashes only the first 16 user-data sectors plus the
   boot name (`runner/main.c:1874-1936`), so a patch that changes later sectors is invisible to the disc digest.
   Either refuse `--patch` on record and replay in Phase 22 or accept that the trailer catches it. Refusing is the
   cheaper, reversible choice.
10. **Card loading interaction.** `--save-dir` is allowed on replay, but the card *naming* options
    (`--memcard-names`, `--serial`) are not recorded, so a replay can load different card files. The divergence
    surfaces as a final-hash mismatch, not a named refusal. Document it in the movie section; do not try to record
    card digests (deferred).
11. **State hash on a disc movie.** `--hash-state` is refused with `--disc` (`runner/main.c:1108-1110`), so the
    trailer omits `state=` for disc movies. The strict reader must accept both trailer forms, and the writer must
    never emit `state=` for a disc movie.
12. **Header key order and `---`.** CONTEXT fixes the key set but not whether the order is enforced. Accept any
    order with a seen-key bitmask (unknown, missing and duplicate all refused) and require `schway-movie 1` first.
    Treat `---` as its own mandatory line, and refuse any byte after the trailer line. These are cheap to make
    strict now and expensive to loosen later.
13. **Stop-reason vocabulary.** The header's `stop=<reason>` is not defined by CONTEXT. The runner has
    `SCHWAY_STOP_FRAME`=1, `BUDGET`=2, `HOOK`=4, `FAULT`=5 (`include/schwaystation.h:48-51`) plus the runner-level
    endings (cap, signal, mailbox, hang). Recommend a closed lowercase set (`frame`, `signal`, `mailbox`, `hook`,
    `fault`, `hang`, `budget`) assigned at each break, validated on read, and never compared on replay (it is
    informational, like `library`).
14. **Memory and file-size bounds.** A lag marker per frame is 1,000,000 markers; store them as `uint32_t`, not
    `schway__input_event`. Cap the written file at 64 MiB so the reader can always read what the writer wrote.
15. **Exit-status precedence.** A movie write failure or a replay hash mismatch should not mask a fault (7), hang
    (8) or fixture failure (6). Follow `runner_cards_flush` (`runner/main.c:1442-1444, 1473-1475`): set the new
    status only when the current status is 0.
16. **Two exclusivity lists.** `--probe` (1162-1177 and 1136-1154 in the test build) and `--library-inventory`
    (1075-1095) enumerate every option field. A new movie field omitted from either list is silently accepted with
    `--probe`/`--library-inventory`.
17. **`--help` literal length.** `synopsis`, `synopsis_rest` and `synopsis_options` are split to stay under the
    smallest ISO C99 translation limit (`runner/main.c:181-182`). Adding three options to the longest constant is
    fine today, but keep the split.
18. **Movie status vs usage status.** A malformed movie is 9, a malformed `--inputs` script is 2. Do not reuse the
    `--inputs` error printer unchanged: it appends the synopsis and returns 2 (`runner/main.c:2182-2193`).

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Body-line parsing | A second `FRAME p1=... p2=...` parser in `movie.c` | Export `schway__inputs_parse_line` from `runner/inputs.c:172-251` | Two parsers drift; CONTEXT requires one |
| Change detection | A new snapshot comparator | Export `schway__inputs_same` from `runner/inputs.c:253-266` | It is the established change key, already used for conflicting-record detection |
| Per-frame input application | A movie-specific applier | `schway__inputs_apply_frame` (`runner/inputs.c:485-510`) | Handles input, lid and disc swap, with the cursor and snapshot semantics the recorder needs |
| Atomic write | `fopen`/`fwrite`/`rename` | `schway_host_file_save_atomic` (`host/cards.c:797-802`) | Temp + fsync + rename, temp cleanup on failure, already used for states |
| Frame hash | A new hash | `schway__runner_frame_hash` (`runner/frame_hash.h`) and `print_hash` | The published definition includes metadata and row packing |
| Audio hash | A new accumulator | `hash_audio_frame` / `print_audio_hash` (`runner/main.c:1667-1723`) | Handles the 887-pair bound and the drop check |
| State hash | A new walk | `print_state_hash` (`runner/main.c:1732-1772`) | Body-only, 24-byte header rule |
| Disc identity | A new digest | `runner_disc_identity` (`runner/main.c:1876-1936`) | 16 sectors + boot name, already the state-disc rule |
| BIOS digest | A new hash | `schway_get_bios_info` (`include/schwaystation.h:275-281`) | The core already reports it |
| Behaviour/format values | Literal 21 and 22 in the writer | `schway_get_versions` (`src/instance.c:373-394`) | A hardcoded constant goes stale on the next revision bump |
| Frame rate | `59.94` or `50` | `schway_get_info` (`src/instance.c:496-524`) | The console's line-derived rational is the product's timing |
| Board token mapping | A second token table | One table in `movie.c` reused by `parse_options` (or vice versa) | The CLI parse at `runner/main.c:902-917` is the only existing inverse |
| Time formatting | `strftime`/`localtime` | Integer division on `us` | Locale-dependent and wall-clock-based |

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | An unreadable movie file should return status 1, not 9, by analogy with `--inputs` (`runner/main.c:2195-2198`). CONTEXT says 9 for "a rejected movie file"; "rejected" is read as structurally invalid, not unreadable. | Findings 8 | A test would expect the wrong exit code |
| A2 | Recording should refuse `--cheat`, `--load-state`, `--patch` and `--bench`. CONTEXT only names replay's refusals. | Risks 8, 9 | A movie that cannot be replayed is published |
| A3 | The movie's `stop=<reason>` vocabulary is informational and never compared on replay. CONTEXT lists `stop` as a header key but only names BIOS, disc and behaviour as refusals. | Findings 1, Risks 13 | A strict reader could refuse a valid movie or a test could over-assert |
| A4 | The header key order is not enforced; only presence, uniqueness and the first `schway-movie` line are. | Risks 12 | Hand-edited movies are harder to write, or the reader is too loose |
| A5 | A prefix replay (smaller `--frames`) skips the trailer comparison. | Risks 3 | A prefix replay could be reported as a mismatch |
| A6 | The input display's `lag=<n>` is the per-frame flag (0/1); the total lives in the summary. | Display design | A test could expect a cumulative count on each line |
| A7 | The summary's `frames` is the frames actually run; `time` is the end of the last frame (`frame_index = frames`). | Display design | An off-by-one in the pinned time test |
| A8 | Multitap must be recorded (header key) or refused. It is not in the CONTEXT key list. | Risks 7 | Silent divergence for every multitap TAS |
| A9 | `--boot` should be refused on replay because its effect is already in the recorded `flags`. | Replay data flow | A redundant flag becomes a usage error surprise |
| A10 | The writer caps its output at 64 MiB so the reader always accepts it. | Implementation approach | A very long dense movie is refused rather than written unreadable |
| A11 | The Phase 22 repository-check change is zero counted lines, so no new ceiling is declared. Measured 5,469 against the enforced 5,500. | Findings 9 | A counted edit would need a REQUIREMENTS declaration before Plan 1 |

## Open Questions (RESOLVED)

1. **Multitap in the movie format.** RESOLVED: add the mandatory header key
   `multitap port1=<0|1> port2=<0|1>` while version 1 is unpublished, carry it in
   `schway__movie_profile.multitap[2]`, apply the recorded values on replay, and treat an explicit
   `--multitap-portN` disagreement as a usage error. The writer emits it and the strict reader requires it.
2. **Prefix-replay pass criterion.** RESOLVED: compare the trailer only when the full movie length ran; a prefix
   replay prints its own hashes and the summary and exits 0 unless the run itself failed. A separate
   `runner.movie.disc_prefix` case keeps the disc prefix replay inside its own timeout.
3. **`stop` vocabulary.** RESOLVED: the closed set is `frame`, `signal`, `mailbox`, `hook`, `fault`, `hang`,
   `budget`; it is validated on read and never compared on replay.
4. **Malformed vs unreadable movie status.** RESOLVED: exit 9 for a structurally invalid movie, exit 1 for I/O
   or memory failure.
5. **`--state-at-frame` on a prefix replay.** RESOLVED: the bound is checked against the resolved frame count in
   `run()` after the movie loads; the state is still written at the requested frame.
6. **Movie status on a run that already failed.** RESOLVED: keep the fault (7), hang (8) or fixture (6) status and
   report the mismatch on standard error; a movie status is set only while the run status is still 0.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| CMake + CTest | Build and tests | ✓ | the pinned CI preset | — |
| C17 compiler | Runner | ✓ | the pinned toolchain | — |
| Python 3 | Existing test case generation (`runner.continue`, `cheats_cli`) | ✓ | `Python3_EXECUTABLE` is passed to `runner.continue` (2998-3005) | A CMake-only tamper (read/replace/write) for movie negative controls |
| OpenBIOS fixture | Disc movie tests | ✓ | `build/<preset>/openbios/openbios-fast.bin` (2999-3005) | Skip disc movie tests if the fixture is absent, as the existing disc cases do |
| `gpu_motion.exe`, `pad_counter.exe`, `disc_boot.cue` | Movie fixtures | ✓ | built from `tests/fixtures/src/*.asm` | Use the test card for the no-content movie test |

No new external dependency is introduced. No package legitimacy audit is required because the phase installs no
package.

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | CTest through `cmake --workflow --preset ci` (`cmake/SchwaystationTests.cmake`) |
| Config file | `tests/tests.cmake` includes `tests/runner/tests.cmake`; presets under `CMakePresets.json` |
| Quick run command | `ctest --preset ci -R '^runner[.]movie' --output-on-failure` |
| Full suite command | `cmake --workflow --preset ci` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|--------------|
| MOVIE-01 | Record a frame-exact movie; the file carries schedule, lag, BIOS, disc, profile and behaviour | integration | `runner.movie.record` case | ❌ Wave 0 |
| MOVIE-01 | The formatter's glyph order, axis order and time arithmetic | unit | `runner.movie.format` on a new unit binary | ❌ Wave 0 |
| MOVIE-02 | Replay reaches the same frame/audio/state hashes | integration | `runner.movie.replay` case | ❌ Wave 0 |
| MOVIE-02 | BIOS, disc, behaviour, profile and trailer mismatches are refused with a named reason | integration | `runner.movie.identity` case | ❌ Wave 0 |
| MOVIE-02 | Malformed movie structure (version, keys, records, lag, bytes) is refused line-numbered | integration | `runner.movie.structure` case | ❌ Wave 0 |
| MOVIE-05 | Emulated time, input display and lag count | integration | `runner.movie.display` case | ❌ Wave 0 |
| MOVIE-01/02 | A recording finalised on SIGTERM replays to the same hashes | integration | `runner.movie.signal` using `schwaystation-test-run-stop` | ❌ Wave 0 |
| MOVIE-02 | A disc movie with disc controls replays; the trailer omits `state=` | integration | `runner.movie.disc` case | ❌ Wave 0 |

### Sampling Rate

- **Per task commit:** the focused `runner.movie.*` selection plus `runner.exit_table`.
- **Per wave merge:** `cmake --workflow --preset ci`.
- **Phase gate:** full suite green before `/gsd-verify-work`.

### Wave 0 Gaps

- [ ] `tests/runner/tests.cmake` — the `movie_*` cases (record/replay, identity, structure, display, signal, disc).
- [ ] `tests/runner/inventory.txt` — one sorted `name<TAB>portable,runner` line per new test.
- [ ] `runner/CMakeLists.txt:9` — add `movie.c` to the source `foreach`.
- [ ] A unit target beside `schwaystation-test-trace-format` (`tests/runner/tests.cmake:3024-3031`) that links
      `movie.c` and `inputs.c` for the pure-format test.
- [ ] No new fixture file: every movie is generated by its test (locked decision).

## Security Domain

`security_enforcement` is not set to `false` in `.planning/config.json` (absent = enabled).

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | The runner has no users or sessions |
| V3 Session Management | no | — |
| V4 Access Control | no | — |
| V5 Input Validation | yes | Bounded parser: 64 MiB file cap, 1,000,000 record cap, fixed-size fields, line-numbered refusals, ASCII-only, no dynamic format strings, no unbounded `%s` |
| V6 Cryptography | yes | Reuse the existing FIPS 180-4 SHA-256 (`runner/sha256.c`); never hand-roll a digest |

### Known Threat Patterns for this stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Oversized or unterminated movie file | Denial of service | Size cap before allocation (as `runner/inputs.c:319-322`); NUL-terminate the buffer (355) |
| Integer overflow in a frame or lag count | Tampering | `decimal()`'s `value > (maximum - digit) / 10u` guard (31); explicit bounds on every field |
| Buffer overflow from a long line or value | Tampering | Fixed field counts (`split` returns `maximum + 1`), fixed 65-byte hex buffers, `snprintf` with a size |
| Format-string injection | Tampering | Pass parsed text as `%s` data only, never as a format |
| Path handling | Tampering | The path is a host-supplied CLI argument; the runner never derives a movie path from file content |
| Hash mismatch mistaken for a crash | Repudiation | Exit 9 with a named reason; no partial run before an identity refusal |

No secret, credential or personal datum is read or written by this phase.

## Sources

### Primary (HIGH confidence)

- `runner/main.c` — options, validation order, frame loop, hashes, identities, atomic state write, exit table print.
- `runner/inputs.c`, `runner/inputs.h` — body parser, cursor/snapshot semantics, bounds.
- `runner/exit_status.h` — the single status table.
- `runner/stop.c`, `runner/stop.h` — signal handling.
- `host/cards.c`, `host/cards.h` — atomic writer.
- `host/disc_image.h` — per-member accessors.
- `include/schwaystation.h`, `src/instance.c`, `src/internal.h`, `src/frame.c`, `src/pad.c` — versions, info,
  profile, lag, multitap state.
- `tests/runner/tests.cmake`, `tests/runner/inventory.txt`, `cmake/SchwaystationTests.cmake`,
  `tests/cmake/exit_table.cmake`, `tests/cmake/line_budget.cmake`, `tests/hygiene/tests.cmake` — harness facts.
- `docs/runner.md`, `docs/testing.md`, `docs/embedding.md`, `docs/saves.md` — the documented surfaces.
- `.planning/REQUIREMENTS.md`, `.planning/preparation/HOSTS-AND-INTEGRATION.md` (section 4, HI.19-HI.21) — the
  requirement and the researched movie-format precedent.

### Secondary (MEDIUM confidence)

- None needed. No external package, library or web source was consulted; every claim is read from this repository
  this session.

### Tertiary (LOW confidence)

- None.

## Metadata

**Confidence breakdown:**

- Standard stack: HIGH — no new dependency; every reuse target was read this session.
- Architecture: HIGH — the module boundary follows the shipped `inputs.c` / `trace.c` pattern and the CONTEXT's
  locked `runner/movie.c` decision.
- Pitfalls: HIGH for the code-level facts (initial snapshot, axis order, multitap state, anchored tests); MEDIUM
  for the open decisions in the Assumptions Log, which need a plan-level ruling rather than more research.

**Research date:** 2026-12-14
**Valid until:** the next change to `runner/main.c`, `runner/inputs.c`, `runner/exit_status.h`, `host/cards.c` or
the test harness; the findings are pinned to HEAD `a0fadbea`.
