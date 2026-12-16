---
phase: 23-bk2-and-pjm-import
verified: 2026-12-16T03:00:00Z
status: passed
score: 16/16 must-haves verified
covered_files: [".planning/phases/23-bk2-and-pjm-import/23-01-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-01-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-02-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-02-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-03-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-03-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-04-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-04-SUMMARY.md", "README.md", "docs/importing-movies.md", "docs/runner.md", "runner/CMakeLists.txt", "runner/import.c", "runner/import.h", "runner/main.c", "tests/runner/inventory.txt", "tests/runner/test_import.c", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:5502058d97d6791f854d5b6084068dbd736e24526f0d7ec93eb93a8eef6864cb"
behavior_unverified: 0
overrides_applied: 0
human_verification: []
gaps: []
---

# Phase 23: BK2 and PJM import Verification Report

**Phase Goal:** A TAS author can import a BizHawk BK2 or PSXjin PJM movie, re-time its inputs against our frame boundaries, and sync a reference run.
**Verified:** 2026-12-16T03:00:00Z
**Status:** passed
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| #   | Truth | Status | Evidence |
| --- | --- | --- | --- |
| 1 | MOVIE-04 (ROADMAP SC2): the runner imports a PJM movie, re-times its inputs to our frame boundaries, refuses a savestate-start movie and names the reason. | ✓ VERIFIED | `runner/import.c:223-372` reads `PJM `, version 2, flags 0x0002/0x0040, 0x02C controller offset, controller codes 0x04/0x07/0x08; `runner/main.c:2386-2411` loads before `schway_create` and maps INVALID to exit 9. `runner.import.pjm` and `runner.import.refusals` pass (ran 2026-12-16, 5/5). |
| 2 | MOVIE-03 (ROADMAP SC1): the runner imports a BK2 movie, re-times its inputs to our frame boundaries, and syncs a whole-game reference run. | ✓ VERIFIED | `runner/import.c:374-1249` (zip EOCD/central/local headers, stored + DEFLATE via tinfl, LogKey/`\|` parser); `runner/main.c:2972-2974` selects the imported schedule. `runner.import.bk2` passes (129.16 s). |
| 3 | Retiming: source record i is applied before our frame i+1; records past `--frames` are validated but not applied. | ✓ VERIFIED | Importers set `event.frame = index+1` (`import.c:339`, `import.c:1124-1125`); `runner/inputs.c:489` applies events with `frame <= n`. Unit cases assert events at frames 1 and 2; integration first-edge plus Cross-at-record-2 control prove +1, not 0 or +2. |
| 4 | D-10: `--import-pjm` over the first-party `playable.exe` fixture reaches the native frame, audio and state hashes for 1501 frames. | ✓ VERIFIED | `tests/runner/tests.cmake:2379-2389` compares all three digests native vs imported; test passed. Generated fixture + first-party playable fixture only. |
| 5 | D-02 / BK2 record+replay: an import plus `--record-movie` writes `schway-movie 1` and `--replay-movie` reaches the same three hashes. | ✓ VERIFIED | `tests/runner/tests.cmake:2391-2400` (PJM) and `:2664-2676` (BK2); both write and replay; tests passed. |
| 6 | D-03 / D-08: savestate-start movies are refused before frame one with exit 9 naming savestate, on all four routes (PJM flag, PJM offset, BK2 `StartsFromSavestate`, BK2 `Core*` entry). | ✓ VERIFIED | `import.c:253-257`, `import.c:818-823`, `import.c:1232-1237`; `runner.import.refusals` covers all four routes, asserts exit 9, `savestate` regex and no `frame ` line. |
| 7 | Analog order: PJM `lx,ly,rx,ry` lands in struct RX,RY,LX,LY, proven by state hashes. | ✓ VERIFIED | `import.c:124-140` reads source order; `runner/inputs.c:122-125` reorders to RX,RY,LX,LY. Unit asserts `axes[0..3] == 30,40,10,20` from source `10,20,30,40`; integration analog movie matches native state hash at frames 1, 2 and 3. |
| 8 | D-06: stored and DEFLATE entries, top-level and `BizState/` paths, and both BizHawk PSX control-name sets are accepted by name. | ✓ VERIFIED | `import.c:882-898` (methods 0/8), `import.c:809-817` (basename after `/`), `import.c:547-585` (both tables); tests cover stored/BizState, DEFLATE, current names and older names. |
| 9 | Unknown control name, active console control, non-PSX platform, unsupported method, encryption and ZIP64 are each refused naming the token or feature. | ✓ VERIFIED | `import.c:587-593`, `:651-655`, `:680-685`, `:945-952`, `:1185-1188`, `:1181-1184`, `:761-802`; unit and `runner.import.refusals` assert each fragment (`Turbo`, `Reset`, `GB`, `method`, `encrypt`, `ZIP64`). |
| 10 | D-05: the BK2 lag log is not imported; lag markers come from the recorder. | ✓ VERIFIED | No lag parsing exists in `import.c`; the loop's lag accounting is the unchanged shared path (`main.c:3095-3107`), and `docs/importing-movies.md:7-9` states it. |
| 11 | D-07: one integer round-half-up axis formula, identity for 0..255 and the 16-bit scale for a detected wide column. | ✓ VERIFIED | `import.c:706-710` `(value*255 + maximum/2)/maximum`; `import.c:1069-1074` per-column width. Unit asserts 32768→128, 0→0, 65535→255 and 8-bit identity. |
| 12 | Empty, truncated, record-width-overrun and unreadable files refuse at exit 9 or 1 with no frame output; NULL path returns INVALID and allocates nothing. | ✓ VERIFIED | `import.c:226-228`, `:1160-1162`, `:238-301`; `runner.import.refusals` and `runner.import.unit` edge cases; `test_import.c` asserts width-overrun names a truncation and not `0x07`. |
| 13 | Every pair of `--inputs`, `--import-pjm`, `--import-bk2`, `--replay-movie` refuses at exit 2 before any load, while `--record-movie` remains allowed with an import. | ✓ VERIFIED | `main.c:1242-1249` single count; `main.c:1125-1148`, `:1190-1232` probe/library guards; `runner.import.cli` covers every pair, duplicates, missing values, probe, missing frames, and the allowed `--record-movie` / above-length runs. |
| 14 | The import contract is published, and docs and `--help` agree. | ✓ VERIFIED | `docs/runner.md:54-58` option rows, `:324-335` section, synopsis entries; `docs/importing-movies.md` holds the container/LogKey tables, PJM header, formula, limits and refusals. `docs/importing-movies.md:111-115` records D-11. `docs.budgets` passes (61,107 < 61,440; new page 6,333). |
| 15 | The phase keeps the runner-only boundary: no core, public header, libretro, exit-status or dependency change. | ✓ VERIFIED | `git diff --quiet 85af295d...HEAD -- src include libretro runner/exit_status.h` exit 0; the phase diff contains no package manifest. |
| 16 | The full import suite plus the movie, input-script and exit-table regressions pass under the `ci` preset. | ✓ VERIFIED | Ran `ctest --test-dir build/ci -R '^runner\.import\.'` → 5/5 passed (206.85 s). Ran `runner.movie.format` and `runner.exit_table` → pass. Caller's full `cmake --workflow --preset ci` at HEAD: 794/794 and 8/8. |

**Score:** 16/16 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
| -------- | -------- | ------ | ------- |
| `runner/import.h` | shared status/error types, `schway__import_pjm`, `schway__import_bk2` | ✓ VERIFIED | 45 lines; both declarations and caps present. |
| `runner/import.c` | bounded PJM reader, bounded BK2 zip/LogKey reader, named refusals | ✓ VERIFIED | 1,249 lines; wired and exercised by all five import tests. |
| `runner/main.c` | options, pairwise exclusivity, pre-instance load, input-source selection, recording borrow | ✓ VERIFIED | Option fields, help/synopsis rows, exit-status mapping, `input_source` selection and `input_source->events` recording borrow all present. |
| `runner/CMakeLists.txt` | `import.c` in runner sources, miniz linked | ✓ VERIFIED | `import.c` in the source foreach; `schwaystation_pbp_miniz` linked. |
| `tests/runner/test_import.c` | direct PJM and BK2 unit cases | ✓ VERIFIED | 924 lines; `runner.import.unit` passes. |
| `tests/runner/tests.cmake` | five import cases and the unit target | ✓ VERIFIED | `runner.import.{pjm,bk2,refusals,cli,unit}` registered; ctest lists 5. |
| `tests/runner/inventory.txt` | five sorted rows | ✓ VERIFIED | `LC_ALL=C sort -c` passes; rows match registration. |
| `docs/runner.md`, `docs/importing-movies.md` | published contract | ✓ VERIFIED | Section, option rows, tables, formula, limits and refusal list present; `docs.budgets` passes. |

### Key Link Verification

| From | To | Via | Status | Details |
| ---- | -- | --- | ------ | ------- |
| `runner/main.c` | `runner/import.c` | `schway__import_pjm`/`schway__import_bk2` called before `schway_create` | ✓ WIRED | `main.c:2386-2393`; INVALID→exit 9 at `:2395-2404`. |
| `runner/import.c` | `runner/inputs.c` | every emitted line parsed by `schway__inputs_parse_line` | ✓ WIRED | `import.c:344-350`, `:1134-1139`; never fills `schway_input` by hand. |
| `runner/main.c` | `runner/inputs.c` | `schway__inputs_apply_frame` over `input_source` | ✓ WIRED | `main.c:2972-2974`, `:3006-3011`; shared cursor with `--inputs`. |
| `runner/main.c` | `runner/movie.c` | recording borrows consumed prefix | ✓ WIRED | `main.c:3357-3358` uses `input_source->events` / `input_cursor`. |
| `runner/import.c` | `host/miniz/miniz_tinfl.c` | `tinfl_decompress_mem_to_mem` on DEFLATE entries | ✓ WIRED | `import.c:891-893`; DEFLATE integration case passes. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
| -------- | ------------- | ------ | ------------------ | ------ |
| imported schedule | `schway__input_movie imported` | real file bytes (PJM record area / BK2 Input Log) → canonical line → `schway__inputs_parse_line` | Yes | ✓ FLOWING |
| run input | `input_snapshot` | `schway__inputs_apply_frame` cursor over `imported.events` → `schway_set_input` | Yes | ✓ FLOWING |
| hashes | frame/audio/state digests | core execution under the imported schedule | Yes — equal to native `--inputs` | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
| -------- | ------- | ------ | ------ |
| Import suite at HEAD | `ctest --test-dir build/ci -R '^runner\.import\.' --output-on-failure` | 5/5 passed in 206.85 s | ✓ PASS |
| PJM sync + retiming + analog | `runner.import.pjm` | Passed (77.19 s) | ✓ PASS |
| BK2 stored/DEFLATE/two name sets/sync/refusals | `runner.import.bk2` | Passed (129.16 s) | ✓ PASS |
| Savestate + named-refusal matrix | `runner.import.refusals` | Passed (0.28 s) | ✓ PASS |
| Input-source exclusivity + allowed recording | `runner.import.cli` | Passed (0.19 s) | ✓ PASS |
| Direct readers | `runner.import.unit` | Passed (0.01 s) | ✓ PASS |
| Docs budget | `ctest -R '^docs\.budgets$'` | Passed | ✓ PASS |
| Help lists both imports | `build/ci/schwaystation-run --help \| grep import-` | Both rows present | ✓ PASS |

### Probe Execution

No probe script is declared by the phase plans or summaries, and the phase is not a migration/tooling phase. Step 7c: SKIPPED (no probes).

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
| ----------- | ----------- | ----------- | ------ | -------- |
| MOVIE-03 | 23-02, 23-03, 23-04 | Runner imports a BK2, re-times inputs to our frame boundaries and syncs a whole-game reference run. | ✓ SATISFIED | BK2 reader + `runner.import.bk2` native/import/replay hash equality (truths 2, 4, 8). |
| MOVIE-04 | 23-01, 23-03, 23-04 | Runner imports a PJM with the same re-timing, refuses a savestate-start movie and names the reason. | ✓ SATISFIED | PJM reader + `runner.import.pjm` + four-route savestate refusal (truths 1, 3, 5, 6). |

No orphaned requirement IDs: REQUIREMENTS.md maps only MOVIE-03 and MOVIE-04 to Phase 23, and both appear in plan frontmatter.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
| ---- | ---- | ------- | -------- | ------ |
| — | — | None | — | No `TBD`/`FIXME`/`XXX`/placeholder/empty-implementation markers in changed files. |

### Human Verification Required

None. Rule 6 applies: every must-have is established by automated checks run above. The retail BK2 sync is explicitly not a gate (D-11) and is published as an optional owner-media one-off, so its absence is not a gap.

### Gaps Summary

No gaps. All ROADMAP success criteria and all plan must-haves are verified in code and by passing automated tests. The phase is runner-only; the core, public header, libretro core and exit-status table are unchanged.

Note (not a gap): plan 23-04's docs landed in `docs/importing-movies.md` rather than wholly in `docs/runner.md`, as recorded in the 23-04 summary's deviation. The docs page is linked from `docs/runner.md`, listed in `README.md`, and `docs.budgets` passes at 61,107 bytes against the 61,440 budget. The published contract, including the exact savestate refusal sentence, is present and reachable; the plan's literal `grep … docs/runner.md` check for that sentence no longer holds after the recorded budget-driven move, but the phase goal and rule 5 are satisfied.

---

_Verified: 2026-12-16T03:00:00Z_
_Verifier: Claude (gsd-verifier)_
