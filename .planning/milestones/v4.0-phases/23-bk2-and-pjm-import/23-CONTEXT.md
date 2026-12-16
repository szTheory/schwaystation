# Phase 23: BK2 and PJM import - Context

**Gathered:** 2026-12-16
**Status:** Ready for planning

<domain>
## Phase Boundary

A TAS author can take an existing BizHawk BK2 or PSXjin PJM movie, have the runner translate its input schedule onto our frame boundaries, and prove the translation by syncing a whole-game reference run to the same hashes as the native route.

This is runner-only. No core, state-format or API change: the behaviour revision and the state format stay where Phase 22 left them. The published output is the existing `schway-movie 1` text format, not a new one.

Out of scope: playing a movie back in another emulator, writing BK2 or PJM, importing savestate-start movies, and anything that needs a retail disc or BIOS.

</domain>

<decisions>
## Implementation Decisions

### Import is an input source, not a separate runner path
- **D-01:** `--import-bk2 FILE` and `--import-pjm FILE` behave like `--inputs FILE`: they supply the input schedule and the ordinary frame loop runs it. They are mutually exclusive with `--inputs` and `--replay-movie`, refused the same way those two already refuse each other. — **Reversibility:** costly — a separate import-then-execute path would duplicate the frame loop, its lag accounting and its hash plumbing; folding it back later means deleting a second executor.
- **D-02:** Persisting an imported schedule uses the existing `--record-movie`, so an import plus `--record-movie` writes a `schway-movie 1` file that `--replay-movie` then replays. No new output flag and no new format. This is what makes the sync check cheap: the imported run and the replayed run must reach the same frame, audio and state hashes.
- **D-03:** The importer is a pure translation step that runs before the core instance exists, exactly like the Phase 22 replay gate: the whole file is read, validated and converted first, and a malformed or unsupported movie refuses before frame one with exit status 9 (`movie`).

### Re-timing
- **D-04:** Records map **one to one by index**: input record *N* applies before frame *N* latches, matching how `--inputs` already applies a snapshot before each frame latch. Both source formats log one input record per vblank, so a 1:1 index map is the frame-boundary mapping; there is no timestamp arithmetic to do and none should be invented.
- **D-05:** BK2's lag log is **not** imported. Lag is a property of the emulator that recorded it, and our lag markers must describe our own run; importing another emulator's lag frames would assert a parity that does not exist. An imported run's lag markers come from our recorder, exactly as for a native run.

### Input mapping
- **D-06:** Map the documented BizHawk PSX mnemonic set onto our existing glyph set, which was chosen to coincide with it (`U D L R`, `S`/`s` for Start/Select, `T O X Q` for Triangle/Circle/Cross/Square). Any mnemonic, controller type or axis the importer does not recognise is **refused with the offending token named**, never silently dropped or approximated. The exact table and the analog range are research's to pin from the primary sources; this decision fixes only the policy.
- **D-07:** Analog axes are rescaled linearly from the source range onto our 0-255 range with a single documented rounding, clamped at both ends. One formula, stated in the docs, used by both importers.

### Refusals that name their reason
- **D-08:** A movie that starts from a savestate is refused with a named reason: PJM's header flag and BK2's `CoreState` entry are both detected, and both produce a message saying the movie starts from a savestate and cannot be imported. This is MOVIE-04's explicit requirement and it must not degrade into a generic parse error.
- **D-09:** An unsupported PJM controller type is refused naming its type code, for the same reason: a silently mapped controller would produce a run that looks fine and is wrong.

### Proving the sync
- **D-10:** The whole-game reference run uses the existing first-party `playable` fixture, not retail media. The test generates a BK2 and a PJM that encode a known schedule, imports each, and requires the same frame and audio hashes as the native `--inputs` run over the same fixture. Generated fixtures only; no retail bytes enter the repository.
- **D-11:** A retail TASVideos BK2 sync is **not** a gate. It would need the owner's matching disc and BIOS, and it is recorded as an optional owner-media one-off rather than a requirement.

### Claude's Discretion
The exact BK2 zip container handling (end-of-central-directory, central directory, local headers, stored and deflated entries) is an implementation choice: it reuses the already-vendored `host/miniz/miniz_tinfl.c` and adds no dependency. The plan chooses the shape; the decision is only that no new dependency enters the tree.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Format specifications
- `docs/runner.md` § Movies — the published `schway-movie 1` contract this phase must emit; the writer in `runner/movie.c` is the source of the exact header order.
- `docs/runner.md` § Input scripts — the glyph set, the axis order and the snapshot semantics the importers translate onto.

### Phase 22 decisions this phase builds on
- `.planning/phases/22-movies-record-replay-and-runner-display/22-CONTEXT.md` — the movie format, the strict reader, the identity gate and the display decisions.
- `.planning/phases/22-movies-record-replay-and-runner-display/22-VERIFICATION.md` — what was proven for record, replay, identity and prefix replay.

### Project rules
- `AGENTS.md` rules 4, 5 and 7 — integer-only core, every behaviour change lands with a test that `cmake --workflow --preset ci` runs, and review findings about tooling become seeds.
- `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md` — the reference index entry pattern for citing a format from a primary source; follow it for BK2 and PJM.

### External sources to pin during research
- BizHawk's BK2 documentation and its PSX core's input mnemonic table (primary source; record the revision and access date as the preparation docs do).
- PSXjin's PJM format: the 0x38-byte header, controller type codes and the 2- and 6-byte per-frame records.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `runner/movie.c` / `runner/movie.h` (1,248 / 104 lines) — the v1 writer, the strict reader, the identity check and `schway__movie_set_stop`. The importers produce the same struct the recorder fills.
- `runner/inputs.c` / `runner/inputs.h` — the shared record grammar, already exported as `schway__inputs_parse_line`, `schway__inputs_same` and `schway__inputs_format_line` for the movie module. Importers should emit through the same formatter so the two cannot drift.
- `host/miniz/miniz_tinfl.c` + `miniz_tinfl.h` (MIT, already vendored) — raw inflate, already wired through `cmake/Miniz.cmake` for PBP. A bounded zip reader over it adds no dependency.
- `tests/fixtures/playable.inputs` and `playable.xml` (302 / 670 bytes) — the first-party whole-game fixture the hosted RetroArch lane already uses; this is the sync oracle.

### Established Patterns
- A pure text module with no core instance, disc image, clock or environment read: `runner/movie.c` does this and the importers belong beside it.
- A pre-run gate: Phase 22's replay validates the whole file and every identity before the instance runs a frame. Import does the same.
- Assert on exit status and tolerant regexes in tests, never on a tool's exact output text.

### Integration Points
- `runner/main.c` — the option table, the mutual-exclusion refusals and the point before the frame loop where a loaded schedule is handed over.
- `runner/CMakeLists.txt` — the source list the new module joins.
- `tests/runner/tests.cmake` and `tests/runner/inventory.txt` — where the new cases register, inventory kept sorted.

</code_context>

<specifics>
## Specific Ideas

- The glyph set in `docs/runner.md` already reads like BizHawk's PSX mnemonics (`U D L R`, `S`/`s`, `T O X Q`). That coincidence is the design: the importer should be a thin, explicit table, not a clever heuristic.
- Exit status 9 `movie` already means "the movie was rejected", which is the right status for a refused import.

</specifics>

<deferred>
## Deferred Ideas

- **Writing** BK2 or PJM, or round-tripping one, is a different capability and would need its own phase.
- **Importing a movie that starts from a savestate** would need a state-format-compatible savestate, which another emulator does not produce. Refused, not deferred by choice.
- **Multi-track PBP support** (todo 059) is a disc-format feature, unrelated to movies.

### Reviewed Todos (not folded)
- Todo 055 (PAL BIOS display, startup flicker, intro audio) — P1 but explicitly outside milestone v4.0; no Phase 23 path touches video presentation.
- Todos 053, 056, 057 (CI critical-path variance, be32 rebalance, platform-warning preflight) — CI improvements, not movie features; they belong in their own ship after the milestone.

</deferred>

---

*Phase: 23-BK2 and PJM import*
*Context gathered: 2026-12-16*
