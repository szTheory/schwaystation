---
phase: 22-movies-record-replay-and-runner-display
verified: 2026-12-17T00:00:00Z
status: passed
score: 10/10 must-haves verified
covered_files: [".planning/phases/22-movies-record-replay-and-runner-display/22-01-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-01-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-02-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-02-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-03-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-03-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-04-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-04-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-05-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-05-SUMMARY.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-06-PLAN.md", ".planning/phases/22-movies-record-replay-and-runner-display/22-06-SUMMARY.md", "docs/runner.md", "docs/saves.md", "docs/testing.md", "runner/CMakeLists.txt", "runner/exit_status.h", "runner/inputs.c", "runner/inputs.h", "runner/main.c", "runner/movie.c", "runner/movie.h", "tests/runner/inventory.txt", "tests/runner/test_movie.c", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:34ffb85e3251c214d7cd16d404ad40eab173d6cffd3a6414b16d93d627272080"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: passed
  previous_score: 10/10
  gaps_closed: []
  gaps_remaining: []
  regressions: []
---

# Phase 22: Movies record, replay and runner display Verification Report

**Phase Goal:** A TAS author can record a frame-exact movie in an own text format, replay it to the same hashes, and see emulated time and input.
**Verified:** 2026-12-17T00:00:00Z
**Status:** passed
**Re-verification:** Yes — regenerated after covered source advanced (phase 23 landed BK2/PJM import in `runner/main.c`); fresh fingerprint computed, all truths re-checked against current HEAD.

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `--record-movie FILE` writes one version-1 text movie carrying the input schedule, lag markers, BIOS identity, content/disc identity, resolved profile and behaviour revision (MOVIE-01; roadmap SC 1) | ✓ VERIFIED | `runner/movie.c:1067-1133` `schway__movie_format` emits `schway-movie 1`, `core behaviour=/state-format=`, `library`, `profile board=…region=…flags=…disc-flags=…`, `frames … stop=`, `bios sha256=`, `content sha256=`, `disc count=` plus one `disc <i> sha256=`, `lag total=`, `multitap port1= port2=`, `---`, the consumed body via the shared formatter, one `lag <frame>` per marker, then the `hash frame= audio=` (`state=` when no disc) trailer. `runner/main.c:2858-2921` fills behaviour/state-format/library from `schway_get_versions`, resolved profile after auto-region/fast boot, BIOS digest, exe content digest and per-member disc digests. `ctest -R '^runner\.movie\.'` → record Passed 2.44 s, 11/11 selected green |
| 2 | The strict reader enforces the whole mandatory key set including `content sha256=`, and refuses malformed headers, records, lag markers, non-ASCII, CR-without-LF and trailing bytes with line-numbered expected-against-found text (MOVIE-01) | ✓ VERIFIED | `runner/movie.c:25-26` `SEEN_ALL` includes `SEEN_CONTENT`; `:790-803` refuses a separator while any key is absent and names the missing key; `:357-368` caps `frames` at 1..1,000,000; `:658-660` refuses a lag-total mismatch; `:625-628` parses the trailer to bytes. Refusals carry line numbers and expected-against-found phrasing throughout (`:361-362`, `:375`, `:397`, `:487`). `runner.movie.structure` Passed 0.54 s and `runner.movie.format` Passed 0.08 s |
| 3 | The movie reader/writer use the one exported input grammar; `runner/movie.c` holds no core instance, disc header, float, wall clock or environment read | ✓ VERIFIED | `runner/movie.c:841,861,1110` call `schway__inputs_parse_line`, `schway__inputs_same`, `schway__inputs_format_line` (declared `runner/inputs.h:47-56`); no second `FRAME` parser. Includes are `stdarg.h/stdio.h/stdlib.h/string.h` only; `schway__movie_time` is integer (`movie.c:1137-1155`) |
| 4 | Exit status 9 named `movie` is in the enum, table, `--help` and docs, and the exit table matches in both directions | ✓ VERIFIED | `runner/exit_status.h:9` `SCHWAY__EXIT_MOVIE = 9`, `:25` table row `{9, "movie", …}`; `runner/main.c` help rows; `docs/runner.md:290` documents exit 9. `ctest -R '^(runner\.exit_table|runner\.exit_table\.self_test)$'` → 3/3 selected passed (exit 0) |
| 5 | `--replay-movie` validates the whole file and refuses a mismatched BIOS, content, disc, behaviour revision or state format before any frame runs; other input sources and `--bench`/`--boot`/`--stop-on` are refused; `--frames` absence/smaller/larger follow the documented rule (MOVIE-02; roadmap SC 2) | ✓ VERIFIED | `runner/main.c:1240-1259` refusal set (incl. `--stop-on`, mutual exclusion with record); `:2415-2470` full `schway__movie_load`, length and explicit-profile checks before the instance; `:2745-2820` identity gate (`schway_get_versions`, BIOS, exe content, per-member disc digests, `schway__movie_check`) before the frame loop. Larger `--frames` is a usage error, absent takes movie length, smaller is a prefix (`:2442-2448`). `runner.movie.replay` Passed 1.51 s, `runner.movie.identity` Passed 1.74 s |
| 6 | A full-length replay recomputes and compares frame, audio and state hashes and the lag stream, and a mismatch never masks a fault, hang or fixture status (MOVIE-02; roadmap SC 2) | ✓ VERIFIED | `runner/main.c:3108-3132` per-frame lag-marker comparison; `:3284-3298` marker-total and lag-total checks; `:3299-3324` frame/audio/state trailer comparison gated on `status == OK && ran == replay.frames`, so a fault/hang/fixture status set earlier is not overwritten. `runner.movie.replay` and `runner.movie.disc` Passed |
| 7 | A completed recorded or replayed session prints one `movie frames=<n> time=HH:MM:SS.mmm lag=<n>` summary; the time is 64-bit integer arithmetic from `schway_get_info`'s fps rational, and the replayed lag equals the recording's (MOVIE-05; roadmap SC 3) | ✓ VERIFIED | `runner/main.c:3095-3107` accumulates lag on both record and replay; `:3341-3352` gates the one summary on status 0 / `ran != 0` and formats `schway__movie_time(ran, fps_num, fps_den)`. `movie.c:1137-1155` computes `us = frame*fps_den*1000000/fps_num` with truncation. FPS rational read once after the resolved profile (`main.c:2830-2847`). `runner.movie.display` Passed 1.33 s proves the replay summary's time and lag |
| 8 | `--input-display` prints a frame-1 `00:00:00.000` baseline then only real changes, with glyph order, axes reordered to lx,ly,rx,ry, and `lid=`/`disc=` on their change frames (MOVIE-05) | ✓ VERIFIED | `runner/main.c:3046-3068,3133-3151` use `schway__inputs_same` as the change key, `n-1` for the frame start, and print lid/disc only on change. `runner/movie.c:1159-1221` pins glyph order `UDLRSsTOXQ1234<>M` and reorders struct axes `[2],[3],[0],[1]` to `lx,ly,rx,ry`; `:1223-1248` formats `p1= p2=`. `runner.movie.display` and `runner.movie.format` Passed |
| 9 | A SIGTERM-cut recording is complete and replays, and a disc movie carries one digest per playlist member, one lag marker per lagged frame, a two-field trailer, and replays a prefix without trailer comparison | ✓ VERIFIED | `runner/main.c:3214-3220` sets `stop_reason = "signal"` between whole frames; `:3353-3361` records after the loop; `runner_record_movie` (`:2086-2120`) sets `has_state_hash = disc_count == 0` so a disc movie writes the two-field `hash frame= audio=` trailer, and returns status 1 only when the run status was still 0. `:2775-2791,2897-2921` probe each member's own path. `runner.movie.signal` Passed 0.17 s, `runner.movie.disc` Passed 1.38 s, `runner.movie.disc_prefix` Passed 1.18 s |
| 10 | Phase gate: all movie cases, the exit table, docs budgets and the full CI workflow pass; docs publish the format; no movie fixture is committed; inventory is sorted (MOVIE-01/02/05) | ✓ VERIFIED | Full `cmake --workflow --preset ci` at HEAD on this branch: exit 0, 794/794 non-release and 8/8 release tests passed (`/tmp/regression-ci.log`). Targeted re-runs: `ctest -R '^runner\.movie\.'` 11/11 (exit 0), `ctest -R '^(runner\.exit_table|runner\.exit_table\.self_test|docs\.budgets)$'` 3/3 (exit 0). `sort -c tests/runner/inventory.txt` exit 0; `git ls-files '*.movie'` empty. `docs/runner.md:234-331` publishes the format, refusals, trailer, summary and display |

**Score:** 10/10 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `runner/movie.h` / `runner/movie.c` | versioned format, strict reader, identity check, time/input helpers | ✓ VERIFIED | 1,248 lines; pure module; writer/reader/trailer/time/input-line all present |
| `runner/inputs.h` / `runner/inputs.c` | exported shared parse/same/format grammar | ✓ VERIFIED | declarations at `inputs.h:47-56`; used by `movie.c` |
| `runner/main.c` | record, replay, identity gate, summary, input display | ✓ VERIFIED | options `:428-430,775-790,1041`; refusals `:1240-1259`; replay gate `:2745-2820`; loop `:3004-3221`; summary/displays `:3133-3151,3341-3352` |
| `runner/exit_status.h` | `SCHWAY__EXIT_MOVIE = 9` | ✓ VERIFIED | line 9 and table row 25 |
| `tests/runner/test_movie.c` | unit format/time/input-line cases | ✓ VERIFIED | `runner.movie.format` Passed |
| `tests/runner/tests.cmake` | integration cases + refusal controls | ✓ VERIFIED | record/replay/identity/structure/display/signal/disc/disc_prefix all Passed |
| `tests/runner/inventory.txt` | sorted movie rows | ✓ VERIFIED | nine movie rows (lines 57-65); `sort -c` exit 0 |
| `docs/runner.md` | movie format, options, summary, display, exit 9 | ✓ VERIFIED | option table 54-58, `## Movies` 234-331, exit 9 |
| `docs/saves.md` | movie starts at power-on, not a state | ✓ VERIFIED | line 49 |
| `docs/testing.md` | runner label names movies | ✓ VERIFIED | line 431 |
| `runner/CMakeLists.txt` | movie.c in runner sources | ✓ VERIFIED | compiled by both runner binaries; tests link it |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `runner/main.c` | `runner/movie.c` | recorder passes profile, identities, events, lag frames and digests to `schway__movie_format` | WIRED | `main.c:2102,3353-3361` |
| `runner/main.c` | `runner/movie.c` | `schway__movie_load`, `schway__movie_check`, trailer comparison | WIRED | `main.c:2422,2796,3284-3324` |
| `runner/movie.c` | `runner/inputs.c` | shared parse/same/format grammar | WIRED | `movie.c:841,861,1110` |
| `runner/main.c` | `host/cards.c` | `schway_host_file_save_atomic` writes the movie | WIRED | `main.c:2108` |
| `runner/main.c` | `include/schwaystation.h` | `schway_get_versions` / `schway_get_info` supply revisions and fps | WIRED | `main.c:2753,2839,2864` |
| `runner/exit_status.h` | `docs/runner.md` | exit table compares both directions | WIRED | `runner.exit_table` + self-test Passed |
| `tests/runner/tests.cmake` | `tests/runner/inventory.txt` | configure-time inventory equality | WIRED | full workflow green; inventory sorted |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| Recorded movie body | `movie_header.events` | consumed prefix of the loaded input script (`input_cursor`, `main.c:3357-3358`) | Yes — real applied events | ✓ FLOWING |
| Recorded trailer | frame/audio/state digests | `runner_frame_hash_hex`, `runner_audio_hash_hex`, `runner_state_hash_hex` of the real instance (`main.c:2095-2099`) | Yes | ✓ FLOWING |
| Movie summary | `ran`, `lag_frames`, fps rational | real frame loop and `schway_get_info` (`main.c:2839,3344-3351`) | Yes | ✓ FLOWING |
| Input display | `input_snapshot`, lid/disc events | `schway__inputs_apply_frame` over the movie/script (`main.c:3010,3046-3068`) | Yes | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Movie unit + integration cases | `ctest --test-dir build/ci -R '^runner\.movie\.'` | 11/11 passed, exit 0 | ✓ PASS |
| Exit table and docs budget | `ctest --test-dir build/ci -R '^(runner\.exit_table|runner\.exit_table\.self_test|docs\.budgets)$'` | 3/3 passed, exit 0 | ✓ PASS |
| Full preset workflow | `cmake --workflow --preset ci` | exit 0; 794/794 and 8/8 passed | ✓ PASS |
| Inventory sorted | `sort -c tests/runner/inventory.txt` | exit 0 | ✓ PASS |

### Probe Execution

Not applicable: phase 22 declares no `scripts/*/tests/probe-*.sh`; its checks are ctest cases.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| MOVIE-01 | 22-01, 22-02, 22-05, 22-06 | Record a frame-exact versioned text movie with schedule, lag, BIOS, disc, profile, behaviour | ✓ SATISFIED | Writer/reader keys verified above; `runner.movie.record`, `.signal`, `.disc` Passed |
| MOVIE-02 | 22-01, 22-03, 22-05, 22-06 | Replay to the same frame/audio/state hashes; refuse mismatched BIOS/disc/behaviour with a reason | ✓ SATISFIED | Identity gate before frames; trailer comparison; `runner.movie.replay`, `.identity`, `.structure`, `.disc`, `.disc_prefix` Passed |
| MOVIE-05 | 22-04, 22-05 | Print emulated time and an input display for a recorded or replayed session, and report lag | ✓ SATISFIED | Integer time from fps rational; baseline/change lines; summary lag equals recording in `runner.movie.display` |

All three phase requirement IDs from the plan frontmatter are accounted for in `.planning/REQUIREMENTS.md` (Movies section) and mapped to Phase 22 in the traceability table. No orphaned IDs: REQUIREMENTS.md maps no other requirement to Phase 22 (MOVIE-03/04 map to Phase 23, now also Complete).

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX` markers in phase-modified files | — | None |
| — | — | No committed `.movie` fixture (`git ls-files '*.movie'` empty) | — | None |
| — | — | No planning IDs or other emulators' identifiers in movie source/tests/docs | — | None |

### Human Verification Required

None. Every behaviour-dependent truth (signal finalisation, replay-mismatch status precedence) is exercised by a passing, named automated test, consistent with CLAUDE.md rule 6 (automation-first; the owner verifies nothing by default). No owner-only hardware run applies.

### Gaps Summary

No gaps. All three roadmap success criteria and all plan must-haves are observably true in the current code, the requirement-linked tests pass at HEAD, and the full `ci` preset workflow is green (794/794 non-release, 8/8 release, exit 0). The phase goal — record a frame-exact text movie, replay it to the same hashes with identity refusals, and show emulated time and input with a lag count — is achieved. This report was regenerated because covered source advanced after the prior report; no regression was found.

---

_Verified: 2026-12-17T00:00:00Z_
_Verifier: Claude (gsd-verifier)_
