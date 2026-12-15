# Phase 22: Movies record, replay and runner display - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-14
**Phase:** 22-movies-record-replay-and-runner-display
**Areas discussed:** Movie file format, CLI surface, display output, recording and replay semantics, verification approach

---

## Movie file format

| Option | Description | Selected |
|--------|-------------|----------|
| Existing `FRAME` grammar under a header block | Reuses the validated script grammar, which is already a delta because a missing frame holds the previous snapshot; diffable and hand-editable | ✓ |
| One full snapshot per frame | Trivially replayable with no parser change, but about 9.7 MB for an hour and every idle line identical | |
| Sparse delta with run-length or bitmask encoding | No size win over change records, and adds a second parser with its own overlap rules | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** Three advisors ran independently (format, CLI, display) and the set was reconciled against the code.
The format is a published contract, so it is one-way: `docs/runner.md` publishes it, Phase 23's importers emit
it, and saved movies outlive the build. The header carries the resolved profile, BIOS SHA-256, one disc identity
per playlist member, the behaviour revision and the state format; a `library` line is written but never compared.
Lag is carried as a total and as one marker per lagged frame, so a replay names the frame where lag diverged
instead of only the end. The reader is strict: unknown, missing or duplicate keys, unknown record keywords,
decreasing or out-of-range frames, conflicting records, non-ASCII bytes, CR without LF and trailing bytes are all
refused with a line number and expected against found. The key set is closed within a version, which is cheap to
choose only while version 1 is unpublished.

---

## CLI surface

| Option | Description | Selected |
|--------|-------------|----------|
| `--record-movie FILE` and `--replay-movie FILE` | Verb first, one value each, matching the existing option vocabulary and unmistakable against `--inputs` | ✓ |
| `--movie-record` / `--movie-replay` | Groups movie options alphabetically, but is the only noun-verb action pair | |
| `--movie FILE` with `--record` / `--replay` | Fewer names, but needs two-flag validation and makes the meaning depend on option order | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** Recording captures what the run actually saw, so `--inputs` is optional and an idle movie is valid.
Replay is the only input source, so `--inputs`, `--bench`, `--load-state` and `--cheat` are refused; `--frames`
is optional, with absent meaning the movie's own length and a larger value a usage error. Output and stop
options stay allowed. A replay applies the movie's profile and refuses a conflicting explicit `--machine` or
`--region`. A rejected file or an identity mismatch exits 9, named `movie`; status 6 is already `fixture`, and
status 5's documented meaning is state-specific. The file is written through the existing atomic temp, fsync,
rename helper and finalised on SIGINT or SIGTERM.

---

## Display output

| Option | Description | Selected |
|--------|-------------|----------|
| Always print the summary; per-frame display behind `--input-display` | Two lines for a long session by default, with the full display on request | ✓ |
| Everything behind one flag | Most conservative, but MOVIE-05 says the runner prints emulated time | |
| Per-frame lines always | Simple, but unbounded output and it breaks the rule that stdout holds results | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** The summary is `movie frames=<n> time=HH:MM:SS.mmm lag=<n>`. The display prints one
`input frame=<n> time=... p1=<glyphs> p2=<glyphs> lag=<n>` line only when the effective snapshot changes, plus a
baseline line for frame 1, reusing the input script's symbol vocabulary so a TAS author can copy it back.
Emulated time comes from the core's own frame-rate rational in 64-bit integer arithmetic, not a nominal 59.94 or
50; at 216,000 frames the nominal rate would be about 7.4 seconds out. Axes are reordered to the script's
left-X, left-Y, right-X, right-Y order because the struct stores right first.

---

## Recording and replay semantics

| Option | Description | Selected |
|--------|-------------|----------|
| Record what the run saw; replay validates identities before frame 1 | A replay either reproduces the run or refuses before it starts | ✓ |
| Require `--inputs` to record | Clearer intent, but rejects valid idle recordings and couples the recorder to the parser | |
| Allow recording from a save state | Useful, but needs a start-frame field and state identity, and PJM import refuses state-start movies | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** A recording samples the effective snapshot on change, the per-frame lag flag, the real frame count and
the stop reason. Replay parses and validates the whole file, compares identities, and only then runs.

---

## Verification approach

| Option | Description | Selected |
|--------|-------------|----------|
| Generate the movie inside each test | No committed fixture bytes, and no pin on the behaviour revision | ✓ |
| Commit a golden movie | Reproducible input, but goes stale on every intentional hash change and needs a manifest row | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** Six cases: replay hash equality, an input mutation that changes the frame hash (proving the oracle can
fail), four identity refusals, malformed files, every usage refusal, and the display format. The disc replay
checks frame and audio only, because the runner refuses `--hash-state` with `--disc`.

---

## Decided autonomously

[auto] [Movie format] — Q: "Does the movie get its own module or extend `inputs.c`?" → Selected: "New `runner/movie.c` and `runner/movie.h`, sharing the body-line parser" (reversible technical — decided autonomously: the file pair is cheap to move and the shared parser is what stops the two readers drifting)
[auto] [Movie format] — Q: "Is a per-frame hash chain worth its size?" → Selected: "No; final hashes only" (reversible technical — decided autonomously: replay recomputes the same hashes, so the chain adds megabytes and no check)
[auto] [CLI surface] — Q: "Are card digests recorded in version 1?" → Selected: "No; the hash trailer catches a card divergence" (reversible technical — decided autonomously: MOVIE-01 does not name cards and the trailer still fails the replay)
[auto] [CLI surface] — Q: "Is `--cheat` allowed with a movie?" → Selected: "Refused in Phase 22" (reversible technical — decided autonomously: a cheat changes the frame stream with no identity recorded for it)
[auto] [Verification] — Q: "Is a movie fixture committed?" → Selected: "No; each test generates its movie" (reversible technical — decided autonomously: a committed movie pins the behaviour revision and goes stale on every intentional hash change)
[auto] [Verification] — Q: "How is the time format pinned?" → Selected: "A test asserts frame 1 is 0 and the summary is the end of the last frame" (reversible technical — decided autonomously: cheap to change and it stops an off-by-one from spreading)

## Claude's Discretion

None.

## Deferred Ideas

- Starting a movie from a save state.
- Card digests in the header.
- A TASVideos-style 59.94 label alongside the console rate.
- A committed golden movie fixture.
