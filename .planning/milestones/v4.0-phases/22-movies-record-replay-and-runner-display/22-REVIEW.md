---
phase: 22-movies-record-replay-and-runner-display
reviewed: 2026-12-14T21:25:14Z
depth: standard
files_reviewed: 13
files_reviewed_list:
  - runner/movie.c
  - runner/movie.h
  - runner/main.c
  - runner/inputs.c
  - runner/inputs.h
  - runner/exit_status.h
  - runner/CMakeLists.txt
  - tests/runner/test_movie.c
  - tests/runner/tests.cmake
  - tests/runner/inventory.txt
  - docs/runner.md
  - docs/saves.md
  - docs/testing.md
findings:
  critical: 2
  warning: 6
  info: 7
  total: 15
  necessity: 1
status: issues_found
---

# Phase 22: Code Review Report

**Reviewed:** 2026-12-14T21:25:14Z
**Depth:** standard
**Files Reviewed:** 13
**Status:** issues_found

## Summary

The phase adds a versioned movie format (`--record-movie`/`--replay-movie`), a strict reader, exit status 9, emulated-time/input-display output, and nine runner tests. The writer/reader round trip, the shared body grammar, the identity check, and the atomic-write path are well structured and the tests exercise most of the contract. Two defects are memory-safety/termination bugs reachable from a malformed movie file: the lag-marker array overflows past its cap, and the reader accepts an unbounded `frames` value that makes a replay loop never terminate. Six warnings cover case-sensitivity of the trailer digests, output printed on failed runs, a verification gap when `--stop-on mailbox` shortens a replay, and negative controls that cannot fail for the reason they claim.

The necessity rubric (`~/.claude/gsd-core/references/necessity-review.md`) was read; one impossible-state guard is reported as `IN-07` (`necessity: 1`).

## Critical Issues

### CR-01: Heap buffer overflow in `push_lag` at the record cap

**File:** `runner/movie.c:532-553` (write at `:551`)
**Issue:** `push_lag` grows the lag array but has no early rejection when the count has already reached `MOVIE_RECORDS_MAX` (1,000,000). `push_event` has exactly that guard (`movie.c:505-508`); `push_lag` does not. When `lag_count == lag_capacity == 1,000,000`, the growth step computes `next = 2,000,000`, clamps it back to `MOVIE_RECORDS_MAX` (1,000,000), `realloc`s to the same size, and then executes `movie->lag_frames[movie->lag_count++] = frame;` at index 1,000,000 — one element past the allocation.
**Failure scenario:** A ~10 MiB movie file with a header of `frames 2000000 stop=frame` and 1,000,001 strictly increasing `lag <n>` lines (n = 1..1000001) loads through `body_lag` because each frame is in range and increasing; the 1,000,001st marker writes 4 bytes out of bounds, corrupting the heap. The 64 MiB file cap does not prevent this, and no test or fuzz target feeds the reader more than a handful of lag markers. The missing `frames` cap (CR-02) is what makes >1,000,000 markers possible; either fix closes the overflow, but the guard belongs in `push_lag` regardless.
**Fix:**
```c
if (movie->lag_count == MOVIE_RECORDS_MAX) {
    set_error(error, number, "movie body expected at most %u lag markers found more",
              MOVIE_RECORDS_MAX);
    return 0;
}
```
Also add a regression that loads 1,000,001 lag markers (expect exit 9) and, ideally, a fuzz target for the movie reader, which currently has none.

### CR-02: Reader accepts an unbounded `frames` value; a replay can loop forever

**File:** `runner/movie.c:344-367` (no upper bound on `frames_value`); consumed at `runner/main.c:2375`, `:2910`
**Issue:** `parse_decimal` accepts up to `UINT32_MAX` and the `frames` branch only rejects `0`. The recorded writer never emits more than 1,000,000, and the CLI caps `--frames` at 1,000,000, but the movie reader does not enforce the same cap. `run()` sets `run_frames = replay.frames` and the frame loop is `for (uint32_t n = start_frame; n <= run_frames && status == SCHWAY__EXIT_OK; n++)`. With `frames 4294967295`, `n++` wraps from `UINT32_MAX` to `0` and `0 <= UINT32_MAX` stays true, so the loop never terminates; only an external SIGINT/SIGTERM stops it. Any `frames` above 1,000,000 is at least an effectively unbounded run (a malformed-movie DoS), and it is also the enabler for CR-01 and for the `schway__movie_time` multiplication overflow at large `ran`.
**Failure scenario:** A hand-crafted movie with the current `behaviour`/`state-format` (both are printed by any recording), `frames 4294967295 stop=frame`, an empty body and a well-formed trailer loads cleanly; `schwaystation-run --replay-movie evil.movie` spins forever. `--frames 4294967294` runs ~4 billion frames before terminating.
**Fix:** Enforce the same bound the CLI uses in the `frames` branch:
```c
if (frames_value == 0u || frames_value > 1000000u) {
    set_error(error, number, "frames expected 1..1000000 found %lu", (unsigned long)frames_value);
    return 0;
}
```

## Warnings

### WR-01: Trailer digests are accepted in uppercase but compared case-sensitively

**File:** `runner/movie.c:599-607`, `:614-615`; compared at `runner/main.c:3210`, `:3214`, `:3222`
**Issue:** `parse_hex32` accepts `A-F` (via `hex_digit`), and `body_trailer` stores the raw trailer text with `strncpy` into `hash_frame`/`hash_audio`/`hash_state`. The replay compares those strings with `strcmp` against `schway__sha256_hex`, which always emits lowercase (`runner/sha256.c:126`). A structurally valid movie whose trailer uses uppercase hex is therefore accepted by the reader but fails replay with a bogus "expected ABC… found abc…" divergence. (BIOS/disc digests are stored as bytes and compared with `memcmp`, so they are unaffected.)
**Failure scenario:** A movie written by another tool (or hand-edited) with `hash frame=ABC…` loads fine, then `--replay-movie` exits 9 on the frame hash even though the digest is identical.
**Fix:** Normalize on parse — parse into bytes and re-format with `hex32`, or reject any non-lowercase hex in `parse_hex32` for the trailer — so the stored strings are canonical.

### WR-02: Movie summary is printed on runs that failed before or during execution

**File:** `runner/main.c:3247-3254`
**Issue:** The `movie frames=… time=… lag=…` summary is guarded only by `opt->record_movie != NULL || opt->replay_movie != NULL`, not by `status == SCHWAY__EXIT_OK`. A replay that fails its identity check (`status = SCHWAY__EXIT_MOVIE` at `:2713`) never enters the loop but still prints `movie frames=0 time=00:00:00.000 lag=0` to stdout, in addition to the error on stderr. A recording cut before the first frame (`ran == 0`) likewise prints a frames=0 summary while writing no file (`runner_record_movie` is only called for `ran != 0`, `:3255`).
**Failure scenario:** `schwaystation-run --exe game.exe --replay-movie wrong.movie` exits 9 but emits a misleading success-shaped summary line on stdout; scripts that parse stdout see a "movie frames=" line for a run that never ran.
**Fix:** Gate the summary on `status == SCHWAY__EXIT_OK` (and/or `ran != 0`), matching the `lag frames=` line at `:3241`.

### WR-03: Replay with `--stop-on mailbox` can exit 0 without ever comparing the trailer

**File:** `runner/main.c:3142-3150`, `:3188-3203`
**Issue:** `--stop-on mailbox` is not in the replay refusal set, so a full-length movie can be replayed with it. If the guest seals its mailbox before `replay.frames`, the run sets `ended`, exits the loop with `status == OK`, and `ran != replay.frames`, so the frame/audio/state comparison at `:3203` is skipped and the process exits 0. The movie's recorded digests are never checked. The lag checks at `:3192` also pass because the remaining markers are after `ran`.
**Failure scenario:** Record a 60-frame movie without `--stop-on`; replay it against content whose mailbox completes at frame 30 → exit 0 with no trailer verification, even if the run diverged from the recording.
**Fix:** Refuse `--stop-on mailbox` with `--replay-movie`, or treat an early mailbox/signal stop of a replay as a non-verified result (require `ran == replay.frames` before exiting 0, or report the skip).

### WR-04: Three replay-refusal negative controls pass for the wrong reason

**File:** `tests/runner/tests.cmake:2437-2449`
**Issue:** `refuse_replay` only asserts exit 2 and `usage`. `parse_options` rejects these command lines earlier than the replay-refusal block (`main.c:1218-1223`):
- `refuse_replay(patch --patch "${OUT}/missing.ppf")` hits `--patch needs --disc` (`main.c:1141`).
- `refuse_replay(boot --boot fast)` hits `--boot needs --bios and --disc` (`main.c:1135`).
- `refuse_replay(load-state --load-state … --save-dir …)` hits `--load-state needs an explicit --frames` (`main.c:1159`).

Each would still pass if the corresponding replay refusal were deleted. `refuse_replay(cheat …)` is also ambiguous: it passes whether the cheat text is rejected at parse time or the replay refusal fires.
**Failure scenario:** A future change that drops `patch`/`boot`/`load_state` from the replay refusal list leaves `runner.movie.replay` green, because the test never reaches that branch.
**Fix:** Supply valid companions so the replay refusal is the first failing check (e.g. `--bios B --disc D --patch P --patch-source-sha256 H` for patch; `--bios B --disc D --boot fast`; `--load-state S --save-dir D --frames 60`), and assert the specific `--replay-movie is unavailable with …` message.

### WR-05: Executable content is not part of movie identity

**File:** `runner/main.c:2663-2731`; `docs/runner.md:307`
**Issue:** The movie records BIOS and disc identities but nothing that identifies a standalone `--exe`. `schway__movie_check` therefore cannot reject a wrong executable, so the documented guarantee that "The content, BIOS or disc must match the recorded identity" and that a replay "refuses a movie it cannot reproduce before any frame executes" does not hold for `--exe` movies. The wrong executable runs the whole movie and is caught only by the final frame/audio/state comparison — and a prefix replay (`--frames` below the movie length) skips that comparison entirely and exits 0.
**Failure scenario:** Record with `game_v1.exe`, replay with `game_v2.exe --frames 10`: identity check passes, 10 frames run, no trailer comparison, exit 0.
**Fix:** Either record a digest of the loaded executable in the movie and compare it in `schway__movie_check`, or narrow the documentation so the exe-content claim is not made for the prefix path.

### WR-06: `--record-movie` refusal classes are implemented but untested

**File:** `runner/main.c:1212-1215`
**Issue:** The code refuses `--record-movie` with `--cheat`, `--load-state` and `--patch`, but no test exercises those three refusals (the `refuse_replay` cases cover replay only). As with WR-04, a naive `--record-movie --patch P` test would hit `--patch needs --disc` first and prove nothing, so the refusals are entirely unverified.
**Failure scenario:** Removing the record-movie refusal block leaves the suite green; a recording would then be produced from a cheated/state-loaded/patched run that the contract forbids.
**Fix:** Add a `refuse_record` helper with valid companions and assert the specific `--record-movie is unavailable with …` message for each of the three options.

## Info

### IN-01: Disc index error message underflows when `disc count=0`

**File:** `runner/movie.c:419-422`
**Issue:** For a movie with `disc count=0` followed by a `disc 0 sha256=…` member line, `index >= disc_count` is true and the message prints `movie->identity.disc_count - 1u`, which wraps to `4294967295`. The movie is correctly rejected; only the user-facing text is wrong.
**Fix:** Guard the message for `disc_count == 0` (or report "no disc members expected").

### IN-02: Glyph table duplicated between `inputs.c` and `movie.c`

**File:** `runner/inputs.c:521-531`, `runner/movie.c:1094-1102`
**Issue:** `INPUT_GLYPHS` and `MOVIE_GLYPHS` are byte-identical copies. The module header claims the shared grammar keeps the readers from drifting, but the `--input-display` glyph order has its own copy and can silently drift from the parser.
**Fix:** Expose one shared glyph table/accessor from `inputs.c` and use it in `movie.c`.

### IN-03: `format_port` lacks the capacity guards `movie_format_port` has

**File:** `runner/inputs.c:533-565`
**Issue:** The new `format_port` writes glyphs and axes with `out[used++]` and no `used + 1 >= capacity` checks, unlike the defensive `movie_format_port` (`movie.c:1104-1156`). It is safe today only because its sole caller passes the fixed `buffer[128]` and the maximum line is ~104 bytes; any future reuse with a smaller buffer would overflow.
**Fix:** Mirror the `used + 1 >= capacity` checks, or route both formatters through one bounded helper.

### IN-04: Malformed-but-present trailer `state=` is reported as "found none"

**File:** `runner/movie.c:609-612`
**Issue:** If a non-disc movie's trailer has `state=` with a wrong-length or non-hex value, `parse_hex32` fails and the error reads "hash state expected 64 hex digits found none", even though a `state=` token is present.
**Fix:** Distinguish the missing-token case from the malformed-token case in the message.

### IN-05: Lag-array OOM maps to exit 9 while event-array OOM maps to exit 1

**File:** `runner/movie.c:578-581`, `:840-845`
**Issue:** `push_event` failure is classified by string-matching the message for "out of memory" to return `SCHWAY__MOVIE_MEMORY`; `body_lag` always returns `SCHWAY__MOVIE_INVALID` on a `push_lag` allocation failure. The same resource failure therefore exits 1 or 9 depending on which array was growing, and the `strstr(error->message, …)` classification is brittle.
**Fix:** Have `push_event`/`push_lag` return a distinct status (or an out-param) instead of inferring it from the message text.

### IN-06: Runner synopsis advertises `--replay-movie` with `--bench`, which is refused

**File:** `runner/main.c:162`; `docs/runner.md:18`
**Issue:** The `--bench N` synopsis line in `main.c` lists `[--record-movie FILE] [--replay-movie FILE]`, but `--replay-movie` is refused with `--bench` (`main.c:1219`). `docs/runner.md`'s bench synopsis omits both movie options, so `--help` and the docs also disagree.
**Fix:** Drop `--replay-movie` from the bench synopsis and align the docs and the built-in usage text on whether `--record-movie` is allowed with `--bench`.

### IN-07: Impossible-state guard — unreachable `present == 0` branch in the body

**File:** `runner/movie.c:812-813`
**Category:** necessity
**Issue:** In the `BODY` state, lines whose first non-space byte is `\0` or `#` are routed to the blank/comment arm at `:781-783` before `schway__inputs_parse_line` is reached. `parse_line` returns `present == 0` only for an empty/comment line, which cannot reach the `else` arm, so `if (present == 0) { /* handled above, but stay defensive */ }` is dead. The guarded state is ruled out by the surrounding branch, not by a trust boundary.
**Fix:** Remove the branch (or turn it into an assertion) and rely on the earlier blank/comment arm.

---

## Re-review (fix round)

**Re-reviewed:** 2026-12-14 (confirm pass)
**Commits:** 04891596 (CR-01), 78249a69 (CR-02), 730fec1e (WR-01), 42670a64 (WR-02), 1fdf29e0 (WR-03), 25021e12 (WR-04), cf85dba1 (WR-05), 3eb5e7c7 (WR-06)
**Re-read:** `runner/movie.c`, `runner/movie.h`, `runner/main.c`, `tests/runner/test_movie.c`, `tests/runner/tests.cmake`, `docs/runner.md`

### Original findings

- **CR-01 — CLOSED.** `push_lag` rejects at `lag_count == MOVIE_RECORDS_MAX` before the growth step (`movie.c:561-565`), so the write index can never reach the allocation size: at `count == MAX-1` the write lands at `MAX-1` in a `MAX`-element array. The guard is now unreachable on any valid file because CR-02 caps `frames` at 1,000,000 and markers are strictly increasing and ≤ `frames`, so at most 1,000,000 can be pushed; the overflow is closed by the frames cap and the guard is defence in depth. Its regression test does not exercise the guard — see WR-07.
- **CR-02 — CLOSED.** `movie.c:361-365` rejects `frames` outside 1..1,000,000, so `run_frames` is ≤ 1,000,000 on every replay path and `n++` cannot wrap. `strict_refusals` covers 1,000,001 and 4,294,967,295, and both controls fail if the cap is reverted.
- **WR-01 — CLOSED.** `body_trailer` parses the digests to bytes and re-emits them with the lowercase `hex32` writer (`movie.c:631-650`), so the replay `strcmp` against `schway__sha256_hex` is canonical regardless of input case. `uppercase_trailer` (unit) and the uppercase-trailer replay (`tests.cmake:2439-2463`) both fail if raw-text storage is restored.
- **WR-02 — CLOSED.** The summary is gated on `status == SCHWAY__EXIT_OK && ran != 0u` (`main.c:3267`), and no successful run can have `ran == 0` (run length is ≥ 1 and frame 1 always completes). The identity-tamper no-summary check is a real control; two of the three added controls are vacuous — see IN-08.
- **WR-03 — CLOSED.** `--stop-on` is in the replay refusal set (`main.c:1219-1224`) and `refuse_replay(stop-on …)` asserts the message. It does not block recording and does not block a legitimate replay: the movie's own `frames` bounds the run and the mailbox check is read-only, so a `stop=mailbox` movie replays identically without `--stop-on`.
- **WR-04 — CLOSED.** Each `refuse_replay` case now supplies the companions that would otherwise fail first and asserts `replay-movie is unavailable`; deleting any single replay-refusal clause makes its case exit non-2 without the message, so each is a real control.
- **WR-05 — CLOSED.** `content sha256=` is a mandatory header key (SEEN_CONTENT is in SEEN_ALL), written on every recording path (`schway__movie_format`, `none` for BIOS/disc) and set for `--exe` recordings (`main.c:2821-2824`). `schway__movie_check` compares it (`movie.c:959-968`) inside the pre-frame identity block (`main.c:2699-2731`), before the frame loop, so a wrong executable is refused on a prefix replay too. No committed `.movie` fixtures exist and every test that builds movie text was updated, so nothing breaks. The key was added to `schway-movie 1` without a version bump — see IN-10.
- **WR-06 — CLOSED.** `refuse_record` covers `--cheat`, `--load-state` and `--patch` with valid companions and asserts `record-movie is unavailable`; each case fails if its clause is removed.

The Info findings IN-01 through IN-07 were not part of this fix round and remain as previously reported.

### New findings

#### WR-07: CR-01 regression control cannot fail for the reason it claims

**File:** `tests/runner/test_movie.c:683-713`
**Issue:** `lag_cap_refusal` builds `frames 1000000 stop=frame` and 1,000,001 `lag <n>` lines. The 1,000,001st marker has frame 1,000,001, which `body_lag` rejects with "lag frame expected 1..1000000 found 1000001" (`frame > movie->frames`, `movie.c:600-604`) before `push_lag` is reached. `push_lag` is therefore called exactly 1,000,000 times and its `lag_count == MOVIE_RECORDS_MAX` guard never fires, so the test passes unchanged if the CR-01 guard is reverted. The comment ("the extra marker is the first one that cannot be stored") is also wrong: it is out of the frame range, not over the record cap. Given CR-02's frames cap, the guard is unreachable on any structurally valid movie (strictly increasing markers in 1..1,000,000 number at most 1,000,000), so no end-to-end file can exercise it.
**Fix:** Either drive the cap through a unit-only seam (for example a compile-time `MOVIE_RECORDS_MAX` override for the test) and assert the "at most … lag markers" message, or delete the test and rely on the CR-02 frames-cap test as the control, relabelling the guard as defence in depth so the suite does not claim coverage it lacks.

#### IN-08: Two WR-02 no-summary controls are vacuous

**File:** `tests/runner/tests.cmake:2479-2481`, `:2753-2755`
**Issue:** Both assert a refused replay printed no `movie frames=` line, but both refusals return from `run()` before the summary: the `--frames 61` over-length case is a usage error returned at `main.c:2381-2384`, and the structure cases are `schway__movie_load` failures returned at `main.c:2362-2371`. Neither would print a summary even with the pre-WR-02 gating. Only the `expect_identity_fail` check (`tests.cmake:2525-2528`), whose exit 9 comes from `schway__movie_check` without an early return, is a real control for WR-02.
**Fix:** Keep the identity-tamper control; drop or relabel the two early-return checks so the suite does not imply coverage it lacks.

#### IN-09: The summary sentence now overstates when a summary prints

**File:** `docs/runner.md:290-293`
**Issue:** The page says "A recorded or replayed session prints one summary line after the run", but after the WR-02 gate a recording that faults, hangs or diverges prints no summary (status is not OK), even though the recording may still be written. The code matches WR-02; the sentence is now imprecise.
**Fix:** Qualify it: "A recorded or replayed session that completes with status 0 prints one summary line…".

#### IN-10: `content` was added to `schway-movie 1` without the documented version bump

**File:** `docs/runner.md:231-232`, `runner/movie.c:24-26`
**Issue:** The page states "a reader accepts only the keys below, and adding one needs a new `schway-movie <n>` version line", yet `content sha256=` was made mandatory under version 1. This is harmless while the format is unreleased (no committed or shipped version-1 movies exist), but it contradicts the stated evolution rule and means any movie written by an earlier build of this phase is now rejected with "no content key".
**Fix:** No code change is required before release; either state that the rule applies from the first release, or bump the version when the key set is next extended.
