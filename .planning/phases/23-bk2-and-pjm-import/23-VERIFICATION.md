---
phase: 23-bk2-and-pjm-import
verified: 2026-12-16T00:00:00Z
status: passed
score: 16/16 must-haves verified
covered_files: [".planning/phases/23-bk2-and-pjm-import/23-01-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-01-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-02-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-02-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-03-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-03-SUMMARY.md", ".planning/phases/23-bk2-and-pjm-import/23-04-PLAN.md", ".planning/phases/23-bk2-and-pjm-import/23-04-SUMMARY.md", "README.md", "docs/importing-movies.md", "docs/runner.md", "quality.json", "runner/CMakeLists.txt", "runner/import.c", "runner/import.h", "runner/main.c", "tests/runner/inventory.txt", "tests/runner/test_import.c", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:141d2cea72e5535104c72d464199cfaac3a5439631d47f4ca5aea74baaef782d"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: passed
  previous_score: 16/16
  gaps_closed: []
  gaps_remaining: []
  regressions: []
gaps: []
human_verification: []
---

# Phase 23: BK2 and PJM import Verification Report

**Phase Goal:** A TAS author can import a BizHawk BK2 or PSXjin PJM movie, re-time its inputs against our frame boundaries, and sync a reference run.
**Verified:** 2026-12-16
**Status:** passed
**Re-verification:** Yes — regenerated after the report's covered input changed during ship (the report itself was not stale in verdict, only in fingerprint and line references).

## Goal Achievement

The tree was verified as it stands at HEAD (branch `chore/refresh-v4-verification`), not against the previous report's claims. The four ship-round changes are present and were checked directly:

- the GCC `-Wformat-truncation` fix in `runner/import.c`: the BK2 port buffer is now `char ports[2][128]` with an explicit comment at `runner/import.c:1109-1111`; `snprintf` results are bounds-checked at `:1127`.
- the import tests' cross-compiling emulator split in `tests/runner/tests.cmake`: the `REPLACE "|" ";" EMULATOR` block at `:6`, and each import case passes `${EMULATOR}` as one argument that the Python program splits on `;` (`:2315`, `:2519`, `:2900`, `:3103`).
- the wider import test timeouts: `runner.import.pjm` 300 s (`:4639`), `runner.import.bk2` 420 s (`:4653`), refusals 120 s, cli 60 s, unit 10 s.
- the `quality.json` `size.wasm` band update: the active band is floor 1055000 / ceiling 1077000 (`quality.json` `size.wasm`), moved by `cf696f1a` from the previous 1036000-1057000 band around the hosted measurement 1066074 on run 49705045874, whose reason line records that producer run.

### Observable Truths

| #   | Truth | Status | Evidence |
| --- | --- | --- | --- |
| 1 | MOVIE-04 (ROADMAP SC2): the runner imports a PJM movie, re-times its inputs to our frame boundaries, refuses a savestate-start movie and names the reason. | ✓ VERIFIED | `runner/import.c:223-371` reads `PJM `, version 2 at `:250-257`, flags 0x0002/0x0040 at `:258-261`, controller types 0x04/0x07/0x08 at `:270-281`, 0x02C controller offset at `:293-302`; `runner/main.c:2386-2409` loads before `schway_create` and maps INVALID to exit 9. `runner.import.pjm` and `runner.import.refusals` pass. |
| 2 | MOVIE-03 (ROADMAP SC1): the runner imports a BK2 movie, re-times its inputs to our frame boundaries, and syncs a whole-game reference run. | ✓ VERIFIED | `runner/import.c:374-1256` (zip EOCD/central/local headers, stored and DEFLATE via tinfl at `:882-901`, LogKey parser at `:472-620`); `runner/main.c:2972-2975` selects the imported schedule. `runner.import.bk2` passes (114.49 s at HEAD). |
| 3 | Retiming: source record i is applied before our frame i+1; records past `--frames` are validated but not applied. | ✓ VERIFIED | PJM builds `index + 1` into the canonical line and parse call (`import.c:339-350`); BK2 increments `record_number` per record and passes it directly (`import.c:1079-1152`); `runner/inputs.c:489` applies events with `frame <= n`. Unit cases assert frames 1 and 2; integration first-edge plus the shifted-record control prove +1, not 0 or +2. |
| 4 | D-10: `--import-pjm` over the first-party `playable.exe` fixture reaches the native frame, audio and state hashes for 1501 frames. | ✓ VERIFIED | `tests/runner/tests.cmake:2299-2502` compares all three digests native vs imported; test passed (82.43 s at HEAD). |
| 5 | D-02 / BK2 record+replay: an import plus `--record-movie` writes `schway-movie 1` and `--replay-movie` reaches the same three hashes. | ✓ VERIFIED | `tests/runner/tests.cmake:2413-2423` (PJM) and `:2652-2661` (BK2); both write and replay; tests passed. |
| 6 | D-03 / D-08: savestate-start movies are refused before frame one with exit 9 naming savestate, on all four routes (PJM flag, PJM offset, BK2 `StartsFromSavestate`, BK2 `Core*` entry). | ✓ VERIFIED | `import.c:252-257` (PJM flag/offset), `:818-823` (Core entries), `:1239-1243` (StartsFromSavestate); `runner.import.refusals:2941-2955` covers all four, asserts exit 9, `savestate` and no `frame ` line. |
| 7 | Analog order: PJM `lx,ly,rx,ry` lands in struct RX,RY,LX,LY, proven by state hashes. | ✓ VERIFIED | `import.c:123-140` reads source order; `runner/inputs.c:122-132` reorders to RX,RY,LX,LY. `tests/runner/test_import.c:456-459` asserts `axes[0..3] == 30,40,10,20` from source `10,20,30,40`; integration analog movie matches native state hash at frames 1, 2 and 3 (`tests.cmake:2441-2457`). |
| 8 | D-06: stored and DEFLATE entries, top-level and `BizState/` paths, and both BizHawk PSX control-name sets are accepted by name. | ✓ VERIFIED | `import.c:882-901` (methods 0/8), `:809-831` (basename after `/`), `:547-585` (both tables); tests cover stored/BizState (`test_import.c:561-591`), DEFLATE and the current `P1 ` names (`tests.cmake:2696-2755`). |
| 9 | Unknown control name, active console control, non-PSX platform, unsupported method, encryption and ZIP64 are each refused naming the token or feature. | ✓ VERIFIED | `import.c:587-593`, `:651-655`, `:680-685`, `:945-952`, `:1185-1195`, `:761-802`; `runner.import.refusals:2958-3080` asserts `Turbo`, `Reset`, `GB`, `method`, `encrypt`, `ZIP64`. |
| 10 | D-05: the BK2 lag log is not imported; lag markers come from the recorder. | ✓ VERIFIED | No lag entry parsing exists in `import.c`; the loop's lag accounting is the shared unchanged path, and `docs/importing-movies.md:7-9` states it. |
| 11 | D-07: one integer round-half-up axis formula, identity for 0..255 and the 16-bit scale for a detected wide column. | ✓ VERIFIED | `import.c:706-710` `(value*255 + maximum/2)/maximum`; `import.c:1069-1074` per-column width. `test_import.c:690-708` asserts 32768→128, 0→0, 65535→255 and 8-bit identity. |
| 12 | Empty, truncated, record-width-overrun and unreadable files refuse at exit 9 or 1 with no frame output; NULL path returns INVALID and allocates nothing. | ✓ VERIFIED | `import.c:226-228`, `:236-247`, `:304-312`; `runner.import.refusals:2970-2993`; `test_import.c:322-329` (NULL) and `:362-365` (width overrun names truncation, not `0x07`). |
| 13 | Every pair of `--inputs`, `--import-pjm`, `--import-bk2`, `--replay-movie` refuses at exit 2 before any load, while `--record-movie` remains allowed with an import. | ✓ VERIFIED | `main.c:1242-1250` single input-source count; `main.c:757-772` parse-once guards; `runner.import.cli:3139-3165` covers every pair present, duplicates, missing values, probe, missing frames, and the allowed `--record-movie` / above-length runs. |
| 14 | The import contract is published, and docs and `--help` agree. | ✓ VERIFIED | `docs/runner.md:324-335` section, option rows at `:54-55`, synopsis entries at `:17-25`, exit-status table at `:861-875` (status 9 "a movie file was rejected"). `docs/importing-movies.md` holds the container/LogKey tables, PJM header, formula, limits and refusals; `docs/importing-movies.md:111-115` records D-11. `docs.budgets` passes (61,107 < 61,440; new page 6,333). `--help` lists both options. |
| 15 | The phase keeps the runner-only boundary: no core, public header, libretro, exit-status or dependency change. | ✓ VERIFIED | `git diff --stat 85af295d 09918804 -- src include libretro runner/exit_status.h` printed nothing (exit 0); the phase diff contains no package manifest. |
| 16 | The full import suite plus the movie, input-script and exit-table regressions pass under the `ci` preset. | ✓ VERIFIED | At HEAD, `cmake --workflow --preset ci` exited 0: 794/794 and 8/8 passed, including `runner.import.pjm` (82.43 s), `runner.import.bk2` (114.49 s), `runner.import.refusals` (0.23 s), `runner.import.cli` (0.17 s) and `runner.import.unit` (0.01 s). Re-ran the three cheap cases locally: 3/3 passed. |

**Score:** 16/16 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
| -------- | -------- | ------ | ------- |
| `runner/import.h` | shared status/error types, `schway__import_pjm`, `schway__import_bk2` | ✓ VERIFIED | 45 lines; both declarations, status enum and caps at `:16-42`. |
| `runner/import.c` | bounded PJM reader, bounded BK2 zip/LogKey reader, named refusals | ✓ VERIFIED | 1,256 lines; wired and exercised by all five import tests. |
| `runner/main.c` | options, pairwise exclusivity, pre-instance load, input-source selection, recording borrow | ✓ VERIFIED | Option fields `:426-427`, parse `:757-772`, exclusivity `:1242-1250`, exit mapping `:2394-2409`, `input_source` `:2972-2975`. |
| `runner/CMakeLists.txt` | `import.c` in runner sources, miniz linked | ✓ VERIFIED | `import.c` in the source list at `:9`. |
| `tests/runner/test_import.c` | direct PJM and BK2 unit cases | ✓ VERIFIED | 924 lines; `runner.import.unit` passes. |
| `tests/runner/tests.cmake` | five import cases and the unit target | ✓ VERIFIED | `runner.import.{pjm,bk2,refusals,cli,unit}` registered at `:4639-4683`; ctest lists 5. |
| `tests/runner/inventory.txt` | five sorted rows | ✓ VERIFIED | `LC_ALL=C sort -c` passes; rows at `:48-52` match registration. |
| `docs/runner.md`, `docs/importing-movies.md` | published contract | ✓ VERIFIED | Section, option rows, tables, formula, limits and refusal list present; `docs.budgets` passes. |

### Key Link Verification

| From | To | Via | Status | Details |
| ---- | -- | --- | ------ | ------- |
| `runner/main.c` | `runner/import.c` | `schway__import_pjm`/`schway__import_bk2` called before `schway_create` | ✓ WIRED | `main.c:2386-2393`; INVALID→exit 9 at `:2395-2404`. |
| `runner/import.c` | `runner/inputs.c` | every emitted line parsed by `schway__inputs_parse_line` | ✓ WIRED | `import.c:344-350`, `:1136-1142`; never fills `schway_input` by hand. |
| `runner/main.c` | `runner/inputs.c` | `schway__inputs_apply_frame` over `input_source` | ✓ WIRED | `main.c:2972-2975`; shared cursor with `--inputs` (`inputs.c:489`). |
| `runner/main.c` | `runner/movie.c` | recording borrows consumed prefix | ✓ WIRED | `input_source->events` / `input_cursor` used by the recording block. |
| `runner/import.c` | `host/miniz/miniz_tinfl.c` | `tinfl_decompress_mem_to_mem` on DEFLATE entries | ✓ WIRED | `import.c:891-901`; DEFLATE integration case passes. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
| -------- | ------------- | ------ | ------------------ | ------ |
| imported schedule | `schway__input_movie imported` | real file bytes (PJM record area / BK2 Input Log) → canonical line → `schway__inputs_parse_line` | Yes | ✓ FLOWING |
| run input | `input_snapshot` | `schway__inputs_apply_frame` cursor over `imported.events` → `schway_set_input` | Yes | ✓ FLOWING |
| hashes | frame/audio/state digests | core execution under the imported schedule | Yes — equal to native `--inputs` | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
| -------- | ------- | ------ | ------ |
| Import suite at HEAD | `cmake --workflow --preset ci` | exit 0; 794/794 and 8/8 passed | ✓ PASS |
| PJM sync + retiming + analog | `runner.import.pjm` (in the ci run) | Passed (82.43 s) | ✓ PASS |
| BK2 stored/DEFLATE/two name sets/sync/refusals | `runner.import.bk2` (in the ci run) | Passed (114.49 s) | ✓ PASS |
| Savestate + named-refusal matrix | `ctest --test-dir build/ci -R '^runner\.import\.refusals$'` | 3/3 batch passed; refusals 0.23 s | ✓ PASS |
| Input-source exclusivity + allowed recording | `ctest --test-dir build/ci -R '^runner\.import\.cli$'` | 3/3 batch passed; cli 0.17 s | ✓ PASS |
| Direct readers | `ctest --test-dir build/ci -R '^runner\.import\.unit$'` | 3/3 batch passed; unit 0.01 s | ✓ PASS |
| Docs budget | `ctest --test-dir build/ci -R '^docs\.budgets$'` | 1/1 passed | ✓ PASS |
| Help lists both imports | `build/ci/schwaystation-run --help \| grep import-` | Both rows present | ✓ PASS |
| Inventory sorted | `LC_ALL=C sort -c tests/runner/inventory.txt` | exit 0 | ✓ PASS |

### Probe Execution

No probe script is declared by the phase plans or summaries, and the phase is not a migration/tooling phase. Step 7c: SKIPPED (no probes).

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
| ----------- | ---------- | ----------- | ------ | -------- |
| MOVIE-03 | 23-02, 23-03, 23-04 | Runner imports a BK2, re-times inputs to our frame boundaries and syncs a whole-game reference run. | ✓ SATISFIED | BK2 reader + `runner.import.bk2` native/import/replay hash equality (truths 2, 4, 8). |
| MOVIE-04 | 23-01, 23-03, 23-04 | Runner imports a PJM with the same re-timing, refuses a savestate-start movie and names the reason. | ✓ SATISFIED | PJM reader + `runner.import.pjm` + four-route savestate refusal (truths 1, 3, 5, 6). |

No orphaned requirement IDs: REQUIREMENTS.md maps only MOVIE-03 and MOVIE-04 to Phase 23, and both appear in plan frontmatter (23-01 MOVIE-04; 23-02 MOVIE-03; 23-03 and 23-04 both).

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
| ---- | ---- | ------- | -------- | ------ |
| — | — | None | — | No `TBD`/`FIXME`/`XXX`/placeholder/empty-implementation markers in the changed files. The two large stack buffers in `import.c` are explicitly bounds-checked, not stubs. |

### Human Verification Required

None. Rule 6 applies: every must-have is established by automated checks. The retail BK2 sync is explicitly not a gate (D-11) and is published as an optional owner-media one-off, so its absence is not a gap.

### Gaps Summary

No gaps. All ROADMAP success criteria and all plan must-haves are verified in the current tree and by passing automated tests at HEAD. The phase is runner-only; the core, public header, libretro core and exit-status table are unchanged.

Note (not a gap): plan 23-04's docs landed partly in `docs/importing-movies.md` rather than wholly in `docs/runner.md`, as recorded in the 23-04 summary's deviation. The section heading, option rows and synopsis also exist in `docs/runner.md:324-335`/`:54-55`/`:17-25`, the split page is linked from `docs/runner.md:333` and listed in `README.md:76`, and `docs.budgets` passes at 61,107 bytes against the 61,440 budget.

---

_Verified: 2026-12-16_
_Verifier: Claude (gsd-verifier)_
