---
phase: 22-movies-record-replay-and-runner-display
verified: 2026-12-14T22:40:00Z
status: passed
score: 10/10 must-haves verified
covered_files: [".planning/phases/22-movies-record-replay-and-runner-display/22-01-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-01-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-02-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-02-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-03-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-03-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-04-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-04-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-05-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-05-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-06-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-06-SUMMARY.md", "docs/runner.md", "docs/saves.md", "docs/testing.md", "runner/CMakeLists.txt", "runner/exit_status.h", "runner/inputs.c", "runner/inputs.h", "runner/main.c", "runner/movie.c", "runner/movie.h", "tests/runner/inventory.txt", "tests/runner/test_movie.c", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:1f3384ccf19687f8968315becaaff7d2468eccac046a0d6f96d5ad658a35309c"
behavior_unverified: 0
overrides_applied: 0
---

# Phase 22: Movies record, replay and runner display Verification Report

**Phase Goal:** A TAS author can record a frame-exact movie in an own text format, replay it to the same hashes, and see emulated time and input.
**Verified:** 2026-12-14T22:40:00Z
**Status:** passed
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `--record-movie FILE` writes one version-1 text movie carrying the input schedule, lag markers, BIOS identity, content/disc identity, resolved profile and behaviour revision (MOVIE-01; roadmap SC 1) | ✓ VERIFIED | `runner/movie.c:1053-1119` `schway__movie_format` emits `schway-movie 1`, `core behaviour=/state-format=`, `library`, `profile`, `frames … stop=`, `bios sha256=`, `content sha256=`, `disc count=` plus one `disc <i> sha256=`, `lag total=`, `multitap`, `---`, the consumed body via the shared formatter, one `lag <frame>` per marker, then the `hash frame= audio=` (`state=` when no disc) trailer. `runner/main.c:2786-2849` fills behaviour/state-format from `schway_get_versions`, profile after auto-region/fast boot, BIOS digest, exe content digest and per-member disc digests. Re-run: `ctest --test-dir build/ci -R '^runner\.movie\.'` → `runner.movie.record` Passed 1.87 s, 11/11 selected green |
| 2 | The strict reader enforces the whole mandatory key set including `content sha256=`, and refuses malformed headers, records, lag markers, non-ASCII, CR-without-LF and trailing bytes with line-numbered expected-against-found text (MOVIE-01) | ✓ VERIFIED | `runner/movie.c:25-26` `SEEN_ALL` includes `SEEN_CONTENT`; `:790-803` refuses a separator when any key is absent and names the missing one; `:351-366` caps and validates `frames`; `:561-565` refuses the lag cap; `body_trailer` `:617-650` parses digests to bytes and re-emits lowercase. `runner.movie.structure` Passed 0.59 s and `runner.movie.format` Passed 0.19 s cover the refusal matrix |
| 3 | The movie reader/writer use the one exported input grammar; `runner/movie.c` holds no core instance, disc header, float, wall clock or environment read | ✓ VERIFIED | `runner/movie.c:842,861,1096` call `schway__inputs_parse_line`, `schway__inputs_same`, `schway__inputs_format_line` (declared `runner/inputs.h:48-56`); no second `FRAME` parser. Includes are `stdarg.h/stdio.h/stdlib.h/string.h` only; `schway__movie_time` is integer (`movie.c:1123-1141`) |
| 4 | Exit status 9 named `movie` is in the enum, table, `--help` and docs, and the exit table matches in both directions | ✓ VERIFIED | `runner/exit_status.h:9,25`; `runner/main.c` help rows; `docs/runner.md:851` table row. `ctest -R '^(runner\.exit_table|runner\.exit_table\.self_test)$'` → both Passed |
| 5 | `--replay-movie` validates the whole file and refuses a mismatched BIOS, content, disc, behaviour revision or state format before any frame runs; other input sources and `--boot`/`--stop-on` are refused; `--frames` absence/smaller/larger follow the documented rule (MOVIE-02; roadmap SC 2) | ✓ VERIFIED | `runner/main.c:1219-1224` replay refusal set (incl. `--stop-on`), `:1225-1226` mutual exclusion; `:2356-2406` full load, length and profile checks before the instance; `:2673-2748` identity gate (versions, BIOS, exe content, per-member disc digests, `schway__movie_check`) before the frame loop; `runner/movie.c:930-995` compares behaviour, state format, bios, content and each disc digest. `runner.movie.replay` Passed 1.71 s, `runner.movie.identity` Passed 1.85 s |
| 6 | A full-length replay recomputes and compares frame, audio and state hashes and the lag stream, and a mismatch never masks a fault, hang or fixture status (MOVIE-02; roadmap SC 2) | ✓ VERIFIED | `runner/main.c:3020-3055` per-frame lag-marker comparison; `:3208-3222` marker-total and lag-total checks; `:3223-3248` frame/audio/state trailer comparison gated on `status == OK && ran == replay.frames`, so a fault/hang/fixture status set earlier is not overwritten. `runner.movie.replay` and `runner.movie.disc` Passed |
| 7 | A completed recorded or replayed session prints one `movie frames=<n> time=HH:MM:SS.mmm lag=<n>` summary; the time is 64-bit integer arithmetic from `schway_get_info`'s fps rational, and the replayed lag equals the recording's (MOVIE-05; roadmap SC 3) | ✓ VERIFIED | `runner/main.c:3020-3030` accumulates lag on both record and replay; `:3264-3275` gates the one summary on status 0 / `ran != 0` and formats `schway__movie_time(ran, fps_num, fps_den)`. `movie.c:1123-1141` computes `us = frame*fps_den*1000000/fps_num` with truncation. `runner.movie.display` Passed 1.44 s and asserts the replay summary's time and lag equal the recording's (`tests/runner/tests.cmake:2697-2702`, with a non-zero-lag guard at `:2678-2680`) |
| 8 | `--input-display` prints a frame-1 `00:00:00.000` baseline then only real changes, with glyph order, axes reordered to lx,ly,rx,ry, and `lid=`/`disc=` on their change frames (MOVIE-05) | ✓ VERIFIED | `runner/main.c:2967-2993,3057-3076` use `schway__inputs_same` as the change key, `n-1` for the frame start, and print lid/disc only on change. `runner/movie.c:1145-1234` pins glyph order and reorders struct axes `[2],[3],[0],[1]`. `test_movie.c:281-326,433-443` pin time boundaries and `p1=digital:Us:50,60,200,100`; `tests.cmake:2703-2713` require exactly two lines and the frame-1 `00:00:00.000` baseline |
| 9 | A SIGTERM-cut recording is complete and replays, and a disc movie carries one digest per playlist member, one lag marker per lagged frame, a two-field trailer, and replays a prefix without trailer comparison | ✓ VERIFIED | `runner/main.c:3140-3144` finalises on signal and `:3276-3284` writes after the loop; `:2825-2849` probes each member's own path. `runner.movie.signal` Passed 0.18 s, `runner.movie.disc` Passed 1.43 s, `runner.movie.disc_prefix` Passed 1.20 s |
| 10 | Phase gate: all movie cases, the exit table, docs budgets and the full CI workflow pass; docs publish the format; no movie fixture is committed; inventory is sorted (MOVIE-01/02/05) | ✓ VERIFIED | Full `cmake --workflow --preset ci` at HEAD: exit 0, `100% tests passed out of 789` and release `100% tests passed out of 8` (`/tmp/schway-phase22-ci.log:1599,1665`). `ctest -R '^runner\.movie\.'` 11/11; `ctest -R '^(runner\.exit_table|runner\.exit_table\.self_test|docs\.budgets)$'` 3/3; `sort -c tests/runner/inventory.txt` exit 0; `git ls-files '*.movie'` empty. `docs/runner.md:225-320` publishes the format, refusals, trailer and display |

**Score:** 10/10 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `runner/movie.h` / `runner/movie.c` | versioned format, strict reader, identity check, time/input helpers | ✓ VERIFIED | 1,235 lines; pure module; writer/reader/trailer/time/input-line all present |
| `runner/inputs.h` / `runner/inputs.c` | exported shared parse/same/format grammar | ✓ VERIFIED | declarations at `inputs.h:48-56`; used by `movie.c` |
| `runner/main.c` | record, replay, identity gate, summary, input display | ✓ VERIFIED | options `:423-425`, refusals `:1212-1227`, replay gate `:2673-2748`, loop `:2930-3145`, summary/displays `:3057-3075,3264-3275` |
| `runner/exit_status.h` | `SCHWAY__EXIT_MOVIE = 9` | ✓ VERIFIED | line 9 and table row 25 |
| `tests/runner/test_movie.c` | unit format/time/input-line cases | ✓ VERIFIED | `runner.movie.format` Passed |
| `tests/runner/tests.cmake` | nine integration cases + refusal controls | ✓ VERIFIED | record/replay/identity/structure/display/signal/disc/disc_prefix all Passed |
| `tests/runner/inventory.txt` | sorted movie rows | ✓ VERIFIED | `sort -c` exit 0 |
| `docs/runner.md` | movie format, options, summary, display, exit 9 | ✓ VERIFIED | lines 54-56, 225-320, 851 |
| `docs/saves.md` | movie starts at power-on, not a state | ✓ VERIFIED | line 49 |
| `docs/testing.md` | runner label names movies | ✓ VERIFIED | line 431 |
| `runner/CMakeLists.txt` | movie.c in runner sources | ✓ VERIFIED | compiled by both runner binaries; tests link it |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `runner/main.c` | `runner/movie.c` | recorder passes profile, identities, events, lag frames and digests to `schway__movie_format` | WIRED | `main.c:2069,3280-3283` |
| `runner/main.c` | `runner/movie.c` | `schway__movie_load`, `schway__movie_check`, trailer comparison | WIRED | `main.c:2359,2724,3208-3248` |
| `runner/movie.c` | `runner/inputs.c` | shared parse/same/format grammar | WIRED | `movie.c:842,861,1096` |
| `runner/main.c` | `host/cards.c` | `schway_host_file_save_atomic` writes the movie | WIRED | `main.c:2076` |
| `runner/main.c` | `include/schwaystation.h` | `schway_get_versions` / `schway_get_info` supply revisions and fps | WIRED | `main.c:2681,2767,2792` |
| `runner/exit_status.h` | `docs/runner.md` | exit table compares both directions | WIRED | `runner.exit_table` + self-test Passed |
| `tests/runner/tests.cmake` | `tests/runner/inventory.txt` | configure-time inventory equality | WIRED | full workflow green; inventory sorted |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| Recorded movie body | `movie_header.events` | consumed prefix of the loaded input script (`input_cursor`) | Yes — real applied events | ✓ FLOWING |
| Recorded trailer | frame/audio/state digests | `runner_frame_hash_hex`, `runner_audio_hash_hex`, `runner_state_hash_hex` of the real instance | Yes | ✓ FLOWING |
| Movie summary | `ran`, `lag_frames`, fps rational | real frame loop and `schway_get_info` | Yes | ✓ FLOWING |
| Input display | `input_snapshot`, lid/disc events | `schway__inputs_apply_frame` over the movie/script | Yes | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Movie unit + integration cases | `ctest --test-dir build/ci -R '^runner\.movie\.'` | 11/11 passed, exit 0 | ✓ PASS |
| Exit table and docs budget | `ctest --test-dir build/ci -R '^(runner\.exit_table|runner\.exit_table\.self_test|docs\.budgets)$'` | 3/3 passed, exit 0 | ✓ PASS |
| Full preset workflow | `cmake --workflow --preset ci` | exit 0; 789/789 and 8/8 passed | ✓ PASS |
| Inventory sorted | `sort -c tests/runner/inventory.txt` | exit 0 | ✓ PASS |

### Probe Execution

Not applicable: phase 22 declares no `scripts/*/tests/probe-*.sh`; its checks are ctest cases.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| MOVIE-01 | 22-01, 22-02, 22-05, 22-06 | Record a frame-exact versioned text movie with schedule, lag, BIOS, disc, profile, behaviour | ✓ SATISFIED | Writer/reader keys verified above; `runner.movie.record`, `.signal`, `.disc` Passed |
| MOVIE-02 | 22-01, 22-03, 22-05, 22-06 | Replay to the same frame/audio/state hashes; refuse mismatched BIOS/disc/behaviour with a reason | ✓ SATISFIED | Identity gate before frames; trailer comparison; `runner.movie.replay`, `.identity`, `.structure`, `.disc`, `.disc_prefix` Passed |
| MOVIE-05 | 22-04, 22-05 | Print emulated time and an input display for a recorded or replayed session, and report lag | ✓ SATISFIED | Integer time from fps rational; baseline/change lines; summary lag equals recording in `runner.movie.display` |

All three phase requirement IDs from the plan frontmatter are accounted for in `.planning/REQUIREMENTS.md` (lines 45-53) and mapped to Phase 22 in the traceability table (lines 99-103). No orphaned IDs: REQUIREMENTS.md maps no other requirement to Phase 22.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX` markers in phase-modified files | — | None |
| — | — | No committed `.movie` fixture (`git ls-files '*.movie'` empty) | — | None |
| `runner/main.c` | 162 | Bench synopsis lists `[--replay-movie FILE]`, which line 1221 refuses with `--bench` (review IN-06) | ℹ️ Info | `--help` text only; `docs/runner.md`'s bench synopsis omits both movie options and the option table states the refusal, so no user-facing doc overclaims |

### Review Closure

The two Critical findings are closed in code and re-review agrees:
- **CR-01** (lag-array overflow): `runner/movie.c:561-565` rejects at `MOVIE_RECORDS_MAX` before growth; the writer-side `runner_movie_add_lag` also clamps to `FRAMES_MAX` (`main.c:2028-2049`). The regression test was relabelled to what it actually proves (frames-range), matching the re-review's WR-07 note.
- **CR-02** (unbounded `frames`): `runner/movie.c:361-365` rejects outside 1..1,000,000 (`MOVIE_FRAMES_MAX`), closing the `n++` wrap and enabling neither overflow.
The WR series is closed: WR-01 lowercase re-emission, WR-02 status-gated summary, WR-03 `--stop-on` refusal, WR-04 refusal companions, WR-05 mandatory `content sha256=` recorded and checked pre-frame, WR-06 `refuse_record` controls. IN-09 and IN-10 are addressed in `docs/runner.md` (the summary sentence now says "completes"; version 1 is described as still being defined until first release). Remaining Info items (IN-01..IN-08) are non-blocking polish and do not affect the phase goal.

### Residual Notes

- `docs/runner.md:230-232` says a saved movie "outlives the build that wrote it". Behaviour and state-format are identity-checked, so a build with a changed behaviour revision refuses the movie with a named reason rather than replaying it. This is consistent with MOVIE-02; the sentence means the text file and format persist, not that every future build accepts it. Not a goal gap.
- The `--help` bench synopsis defect above (IN-06) is the only observed docs/help inconsistency; the source of truth for users, `docs/runner.md`, is correct.
- Roadmap and REQUIREMENTS checkboxes remain `[ ]` / `Pending`; that bookkeeping is a ship/complete-milestone step, not a code gap. Every ID is present and traceable.

### Human Verification Required

None. Every behaviour-dependent truth is exercised by a passing, named automated test, consistent with CLAUDE.md rule 6 (automation-first; the owner verifies nothing by default). No owner-only hardware run applies.

### Gaps Summary

No gaps. All three roadmap success criteria and all plan must-haves are observably true in the code, the requirement-linked tests pass at HEAD, and the full `ci` preset workflow is green (789/789 non-release, 8/8 release, exit 0). The phase goal — record a frame-exact text movie, replay it to the same hashes with identity refusals, and show emulated time and input with a lag count — is achieved.

---

_Verified: 2026-12-14T22:40:00Z_
_Verifier: Claude (gsd-verifier)_
