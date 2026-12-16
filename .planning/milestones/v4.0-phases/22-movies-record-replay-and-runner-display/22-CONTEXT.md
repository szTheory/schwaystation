# Phase 22: Movies record, replay and runner display - Context

**Gathered:** 2026-12-14
**Status:** Ready for planning

<domain>
## Phase Boundary

The runner gains a recorded movie: an own versioned text file that carries the input schedule, lag frames, BIOS
identity, disc identity, profile and behaviour revision; replay of that file reaches the same frame, audio and
state hashes as the original run and refuses a mismatch with a specific reason; and a recorded or replayed
session prints emulated time, an input display and the lag-frame count. BK2 and PJM import are Phase 23 and out
of scope here, but the format is their canonical target, so it is designed as a published contract now.

</domain>

<decisions>
## Implementation Decisions

### Movie file format
- The movie reuses the existing `--inputs` record grammar (`FRAME p1=DEVICE:BUTTONS:LX,LY,RX,RY p2=...`, plus
  `lid=` and `disc=` records) under a mandatory header block, a `---` separator and a hash trailer. A missing
  frame holds the previous snapshot, so the grammar is already a delta and a 60-minute movie with a few thousand
  changes stays in the hundreds of kilobytes. — **Reversibility:** one-way — `docs/runner.md` publishes it, the
  Phase 23 BK2/PJM importers emit it, and a saved movie outlives the build that wrote it.
- Mandatory header keys, one per line: `schway-movie 1`; `core behaviour=<n> state-format=<n>`; `profile
  board=<name> region=<name> flags=<hex> disc-flags=<hex>` (the resolved profile after auto-region, not the CLI
  defaults); `frames <n> stop=<reason>`; `bios sha256=<hex>|none`; `disc count=<n>` with one `disc <index>
  sha256=<hex>` line per playlist member; `lag total=<n>`; `multitap port1=<0|1> port2=<0|1>`. A
  `library <major>.<minor>.<patch>` line is written but informational and never compared, and `stop=` is
  informational too. The multitap key is mandatory because the option is applied to the effective snapshot every
  frame and `pad.multitap` is a serialized state field, so a replay without it would silently take a different
  state path. — **Reversibility:** one-way — the same published contract.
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

### CLI surface
- The options are `--record-movie FILE` and `--replay-movie FILE`: verb first, one value each, like every other
  runner option. A bare `--movie FILE` plus a mode flag was rejected because it needs two-flag validation and
  makes the meaning depend on option order. — **Reversibility:** costly — the CLI, `--help`, `docs/runner.md` and
  the tests all publish it.
- Recording captures what the run actually saw, so `--inputs` is optional and an idle movie is valid. Replay is
  the only input source: `--inputs` is refused, and so are `--bench`, `--load-state`, `--patch` and `--cheat`.
  `--frames` is optional on replay (absent means the movie's own length, a smaller value replays a prefix, a
  larger value is a usage error). A prefix replay compares the identities and the lag markers up to its last
  frame but skips the trailer comparison, because the trailer describes the whole recorded run. `--hash*`, `--png`, `--state-at-frame`, `--save-dir`, `--tty`, `--trace` and `--stop-on` are
  allowed because they change output or stop policy, never input. — **Reversibility:** costly — same public
  surface, and the refusal set is what keeps a replay deterministic.
- A replay applies the movie's recorded profile. An explicit `--machine` or `--region` that disagrees with it is
  a usage error, not a silent override.
- Exit status 9, named `movie`, is added for a rejected movie file or an identity mismatch; status 6 is already
  `fixture`. The enum in `runner/exit_status.h`, `--help` and `docs/runner.md` change together, because
  `runner.exit_table` compares the last two line for line.
- The movie file is written atomically through the existing `schway_host_file_save_atomic` (temp, fsync, rename)
  and finalised on SIGINT or SIGTERM; a write failure is status 1.

### Display output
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

### Recording and replay semantics
- A recording samples the effective controller and disc-control snapshot on change, the per-frame lag flag, the
  real frame count and the stop reason. It records only the events the run actually consumed: an idle run is an
  empty body, not a synthesised `.` snapshot, because the runner's initial snapshot has zeroed axes while the
  script grammar's `.` means centre 128, and substituting one for the other would change `pad.axes` and the
  state hash. It records the resolved profile and the identities of everything that
  can change the frame stream, so a replay either reproduces the run or refuses before it starts.
- Replay order is: parse and validate the whole file, compare identities, then run. A refusal therefore never
  runs a frame.

### Decided autonomously
- [Movie format] Q: "Does the movie get its own module or extend `inputs.c`?" → Selected: "New `runner/movie.c`
  and `runner/movie.h`, sharing the body-line parser" — a new file pair is cheap to move and keeps the frozen
  published contract out of the live script loader.
- [Movie format] Q: "Is a per-frame hash chain worth its size?" → Selected: "No; final hashes only" — the replay
  recomputes the same hashes, so a chain adds megabytes and no check.
- [CLI surface] Q: "Are card digests recorded in version 1?" → Selected: "No; the hash trailer catches a card
  divergence" — reversible, and MOVIE-01 does not name cards.
- [CLI surface] Q: "Is `--cheat` allowed with a movie?" → Selected: "Refused in Phase 22" — reversible, and a
  cheat changes the frame stream with no identity recorded for it.
- [Verification] Q: "Is a movie fixture committed?" → Selected: "No; each test generates its movie" — a committed
  movie would pin the behaviour revision and go stale on every intentional hash change.
- [Verification] Q: "How is the time format pinned?" → Selected: "A test asserts frame 1 is 0 and the summary is
  the end of the last frame" — cheap to change and it stops an off-by-one from spreading.

### Claude's Discretion
None — every question was decided or delegated by the standing autonomous guidance.

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets
- `runner/inputs.c` / `runner/inputs.h` — the bounded, fully validated controller-script loader: `FRAME`, `lid=`
  and `disc=` records, 64 MiB and 1,000,000-record caps, line-numbered errors, and `same_input` as the change key.
- `runner/main.c` — `runner_disc_identity` (SHA-256 over 16 user-data sectors plus the ISO9660 boot name), the
  BIOS identity line, `--hash`, `--hash-audio`, `--hash-state`, `--png`, `--state-at-frame`, `--load-state`.
- `host/cards.c` `schway_host_file_save_atomic` — the temp, fsync, rename writer added in Phase 21.
- `schway_get_info` and `schway_get_versions` — `fps_num`/`fps_den`, `behaviour_revision` (21), `state_format`
  (22), library version and API version, so the header needs no hardcoded constants.
- `schway_run_result.lag` — the per-frame lag flag that already drives `lag frames=N`.

### Established Patterns
- The runner validates every input before it creates the core instance or runs a frame; a malformed file is a
  bounded, line-numbered refusal.
- Hashes are SHA-256 lowercase hex; identities are printed as `key=value` lines.
- New output lines carry a distinct prefix (`frame`, `tty`, `bios`, `lag`, and now `movie`, `input`) and existing
  assertions are substring based.

### Integration Points
- `runner/main.c` option parsing, validation and the frame loop.
- `tests/runner/tests.cmake` — the CLI case pattern, `refuse()`/`expect_exit`, and the `runner.continue`
  negative controls.
- `docs/runner.md` — synopsis, option table, exit-status table and the input-script section.
- `runner/exit_status.h` — the single exit-status table that `--help` and the docs mirror.

</code_context>

<specifics>
## Specific Ideas

- The format is the canonical target of Phase 23's BK2 and PJM importers, so it must be writable by a tool that
  emits changes rather than frames, and it must carry the lag markers those importers produce.
- The published contract should read like the existing input script, so a TAS author can hand-edit a movie.

</specifics>

<deferred>
## Deferred Ideas

- Starting a movie from a save state (a start frame plus state identity) — Phase 23's PJM import refuses
  state-start movies, so the field would have no consumer yet.
- Card digests in the header — the hash trailer already catches a card divergence.
- A TASVideos-style 59.94 label alongside the console rate — a separate optional label, not emulated time.
- A committed golden movie fixture — generated per test instead, to avoid pinning the behaviour revision.

</deferred>
