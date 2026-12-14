---
phase: 21-hosts-save-rewind-and-continue
verified: 2026-12-14T10:05:00Z
status: passed
score: 7/7 must-haves verified
covered_files: [".planning/phases/21-hosts-save-rewind-and-continue/21-01-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-01-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-07-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-07-SUMMARY.md", "docs/embedding.md", "docs/libretro.md", "docs/runner.md", "docs/saves.md", "docs/testing.md", "host/cards.c", "host/cards.h", "libretro/libretro.c", "libretro/schwaystation_libretro.info.in", "quality.json", "runner/exit_status.h", "runner/main.c", "tests/cmake/info_claims.cmake", "tests/cmake/info_claims_self_test.cmake", "tests/cmake/workflows.cmake", "tests/core/inventory.txt", "tests/core/test_state.c", "tests/core/tests.cmake", "tests/hygiene/tests.cmake", "tests/libretro/host.c", "tests/libretro/inventory.txt", "tests/libretro/tests.cmake", "tests/retroarch/action.yml", "tests/retroarch/run_retroarch.cmake", "tests/runner/inventory.txt", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:76e04e4c3aee5bf1a75e0d0ada9a35a63ec9d0c8ee5f43610358709b6b6d5aa1"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: gaps_found
  previous_score: 6/7
  gaps_closed:
    - "A player can use RetroArch's rewind with the core (roadmap Success Criterion 3, first clause; REWIND-01, first clause)"
  gaps_remaining: []
  regressions: []
---

# Phase 21: Hosts save, rewind and continue Verification Report

**Phase Goal:** RetroArch can serialize, rewind and run ahead with the core, and Playstead can continue a session from a saved state.
**Verified:** 2026-12-14T10:05:00Z
**Status:** passed
**Re-verification:** Yes — after gap closure (plan 21-07)

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `retro_serialize`/`retro_unserialize`/`retro_serialize_size` round-trip the state with a constant size, repeated saves are byte-identical, and a rejected state leaves the instance and its media unchanged (SERIAL-01) | ✓ VERIFIED | `tests/libretro/host.c` `test_state_deterministic` compares each frame's envelope core body with a reference `schway_save_state`, asserts constant `size`, memcmps the repeat save, and after a checksum-damaged `p_unserialize` memcmps both card bytes and 2 MiB system RAM against baseline. Re-run at HEAD: `ctest -R '^libretro\.state\.deterministic$'` → Passed 3.51 s |
| 2 | The `.info` `savestate = "true"` / `savestate_features = "deterministic"` claim is staged behind exact-value gates mapping to registered tests, cross-lane state hashes are byte-identical, and the load path validates without allocating (SERIAL-02) | ✓ VERIFIED | `libretro/schwaystation_libretro.info.in:18-19`; `tests/cmake/info_claims.cmake:102-103,128-129` requires both literals and maps `savestate` to `libretro.cheats.state`, `libretro.state.deterministic`, `libretro.state.no_alloc`; at HEAD `libretro.info.claims` and `.self_test` Passed; `core.state.load_no_alloc` Passed 0.04 s and `libretro.state.no_alloc` Passed 0.08 s. Cross-lane: `.github/workflows/ci.yml:823` runs `hashes.cmake MODE=compare COUNT=8` over the eight lanes' `state sha256` rows (`tests/cmake/hashes.cmake:59,63`) |
| 3 | The measured per-frame save/load cost and state size are recorded as the supported claim (REWIND-01 second clause) | ✓ VERIFIED | `libretro.state.cost` passes at HEAD (5.34 s) and asserts the exact envelope 3,774,446 and prints p50 over 100 frames via the real `retro_serialize`/`retro_unserialize` path; `docs/libretro.md:111-121` records the composition, host, date, command, exit status and that both p50 values exceed the 16.6 ms NTSC budget |
| 4 | A player can use RetroArch's rewind with the core (REWIND-01 first clause; roadmap SC 3 first clause) | ✓ VERIFIED | `build/frames/rewind-proof.txt` (read directly) records `command=python3 -I build/ra-rewind/rewind-probe.py`, `host=macOS-26.6.2-arm64-arm-64bit-Mach-O`, `date=2026-12-14T09:50:59Z`, `counter_a=57`, `counter_b=56`, `sequence=7,21,57,60,60,59,57,56`, `pid=16929`, `exit=0`; `build/frames/rewind-gap.txt` is absent. The probe source (`build/ra-rewind/rewind-probe.py`) sends only `VERSION`, `PAUSE_TOGGLE`, `REWIND` and `READ_CORE_MEMORY` (no status query), pauses the frontend, sends `REWIND`, and reads the guest frame counter at `0x80011004`; a counter decrease below the paused value is only possible if the core state (guest RAM) was rolled back, so it demonstrates the rewind path. Recorded pid 16929 is gone (`kill -0` exit 1) and no RetroArch process remains (`pgrep -fl RetroArch` exit 1). `docs/libretro.md:104-109` cites the measured A→B, command, host, date and exit 0 and scopes the claim to a paused local probe with no hosted gate |
| 5 | A player can use RetroArch's run-ahead with the core, non-vacuously, with the real-host check kept under `tests/retroarch/` (REWIND-02) | ✓ VERIFIED | `tests/retroarch/run_retroarch.cmake:117-226` `MODE=run-ahead` enables `run_ahead_frames = "1"`, fails on any `[Run-Ahead]` log line, and requires enabled capture == runner frame 60, disabled capture == runner frame 59 and != frame 60; `tests/retroarch/action.yml:224` adds `-DMODE=run-ahead`; `tests/cmake/workflows.cmake:81` asserts the step. Hosted run 49240420552 was green on the last code head; the intervening commits are docs/planning only |
| 6 | A host can qualify a session, run the initial segment and continue from a saved state through the runner, with the visible frame hash as oracle and the save directory holding the two 131,072-byte card files (CONTINUE-01) | ✓ VERIFIED | `runner/main.c:200-201,885-898,1121-1133` adds `--state-at-frame N:FILE` / `--load-state FILE`, requires `--save-dir`, mutual exclusion and `--load-state` requiring explicit `--frames`; `runner/exit_status.h:8` `SCHWAY__EXIT_STATE = 5`. Re-run at HEAD: `ctest -R '^runner\.continue$'` → Passed 5.68 s (card + disc continuation, both 131,072-byte cards, byte-identical states, negative controls); `runner.exit_table` and `.self_test` Passed |
| 7 | The full `cmake --workflow --preset ci` is green and every phase requirement's test is green (plan 21-06 truth 5) | ✓ VERIFIED | Every requirement-linked test passes at HEAD (11/11 targeted ctest run below); `docs.budgets` and `docs.api_names` Passed; `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` exit 0; the full workflow was green on the last code head (46ce1c2c) and the commits since (f9466ab2, 4e6a5a67, 1861485a, e5d3ed97) are docs/planning only, so a broad rerun is not warranted (CLAUDE.md CI-efficiency rule). Residual: no hosted run exists on the docs-only tail (noted, not a code gap) |

**Score:** 7/7 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `libretro/schwaystation_libretro.info.in` | exact `savestate`/`savestate_features` literals | ✓ VERIFIED | lines 18-19 |
| `tests/cmake/info_claims.cmake` | boolean + exact-value + test mapping | ✓ VERIFIED | lines 102-103, 128-129; passes |
| `tests/cmake/info_claims_self_test.cmake` | negative controls | ✓ VERIFIED | self-test passes |
| `tests/libretro/host.c` | deterministic, no-alloc, cost modes | ✓ VERIFIED | all three pass |
| `tests/core/test_state.c` | `state.load_no_alloc` | ✓ VERIFIED | passes |
| `libretro/libretro.c` | test-only counters under guard | ✓ VERIFIED | absent from production dylib (prior evidence; unchanged) |
| `runner/main.c` | two options, visitor frame read, atomic write, exit 5 | ✓ VERIFIED | lines 200-201, 885-898, 1121-1133 |
| `runner/exit_status.h` | `SCHWAY__EXIT_STATE = 5` | ✓ VERIFIED | line 8 |
| `host/cards.c` / `.h` | `schway_host_file_save_atomic` | ✓ VERIFIED | unchanged, wired by `runner.continue` |
| `tests/runner/tests.cmake` | `continue` card+disc+negatives | ✓ VERIFIED | passes |
| `tests/retroarch/run_retroarch.cmake` | `MODE=run-ahead` | ✓ VERIFIED | lines 117-226 |
| `tests/retroarch/action.yml` | hosted run-ahead step | ✓ VERIFIED | line 224 |
| `tests/cmake/workflows.cmake` | step assertion | ✓ VERIFIED | line 81 |
| `docs/libretro.md` | claim, cost, rewind buffer, throughput, measured proof | ✓ VERIFIED | lines 90-109, 111-121; 9,038 of 61,440 bytes |
| `docs/runner.md`, `docs/saves.md` | options, continuation, exit 5 | ✓ VERIFIED | exit-table passes |
| `docs/embedding.md` | no-alloc contract | ✓ VERIFIED | unchanged |
| `quality.json` | refreshed `workload_sha256` + dated reason | ✓ VERIFIED | `quality.cmake` exit 0 |
| `build/frames/rewind-proof.txt` | rewind proof (only outcome file) | ✓ VERIFIED | read directly; all required lines present; `rewind-gap.txt` absent |
| `build/ra-rewind/rewind-probe.py` | bounded NCI probe, no status query | ✓ VERIFIED | read directly; no status-query literal; child terminated |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `tests/libretro/host.c` | `tests/libretro/tests.cmake` | `libretro.state.deterministic` registered | WIRED | test passes |
| `tests/libretro/host.c` | `src/state.c` | envelope core payload vs `schway_save_state` body | WIRED | memcmp in `test_state_deterministic` |
| `libretro/libretro.c` | `tests/libretro/host.c` | test counters resolved through module sym | WIRED | `libretro.state.no_alloc` passes |
| `.info` | `tests/libretro/inventory.txt` | claim maps to three registered state tests | WIRED | `info_claims` passes |
| `runner/main.c` | `host/cards.c` | atomic state writer | WIRED | `runner.continue` passes |
| `runner/main.c` | `include/schwaystation.h` | `schway_state_visit` `instance.frame` | WIRED | visitor field |
| `runner/exit_status.h` | `docs/runner.md` | exit table both directions | WIRED | `runner.exit_table` + self-test pass |
| `tests/retroarch/action.yml` | `run_retroarch.cmake` | run-ahead step passes MODE | WIRED | workflows assertion line 81 |
| `docs/libretro.md` | `build/frames/rewind-proof.txt` | rewind paragraph cites measured counters and command | WIRED | lines 104-109 match the proof file |
| `docs/libretro.md` | `src/state.c` | buffer sentence uses the 3,774,446-byte envelope | WIRED | lines 99-102 |
| `quality.json` | `tests/retroarch/action.yml` | workload fingerprint covers step sequence | WIRED | `quality.cmake` exit 0 |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `libretro.state.deterministic` | envelope core body | live module instance vs reference | Yes | ✓ FLOWING |
| `libretro.state.cost` | p50 timings | real `retro_serialize`/`retro_unserialize` over 100 frames | Yes | ✓ FLOWING |
| `runner.continue` | frame/state hashes, card files | continuation vs baseline; on-disk cards | Yes | ✓ FLOWING |
| rewind proof | guest frame counter at `0x80011004` | `READ_CORE_MEMORY` against the live core after `REWIND` | Yes | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Requirement-linked tests at HEAD | `ctest --test-dir build/ci -R '^(libretro\.state\.deterministic\|libretro\.state\.no_alloc\|core\.state\.load_no_alloc\|libretro\.info\.claims(\.self_test)?\|runner\.continue\|libretro\.state\.cost\|runner\.exit_table(\.self_test)?\|docs\.(budgets\|api_names))$'` | 11/11 Passed, 15.01 s | ✓ PASS |
| Deterministic envelope round-trip | `ctest -R '^libretro\.state\.deterministic$'` | Passed 3.51 s | ✓ PASS |
| Module + core no-allocation load | `ctest -R '^(libretro\.state\.no_alloc|core\.state\.load_no_alloc)$'` | Passed 0.08 s / 0.04 s | ✓ PASS |
| `.info` claim and negative controls | `ctest -R '^libretro\.info\.claims(\.self_test)?$'` | 2/2 Passed | ✓ PASS |
| Runner card+disc continuation | `ctest -R '^runner\.continue$'` | Passed 5.68 s | ✓ PASS |
| Cost producer exact size | `ctest -R '^libretro\.state\.cost$'` | Passed 5.34 s (asserts 3,774,446) | ✓ PASS |
| Exit table both directions | `ctest -R '^runner\.exit_table(\.self_test)?$'` | 2/2 Passed | ✓ PASS |
| Docs gates | `ctest -R '^docs\.(budgets\|api_names)$'` | 2/2 Passed | ✓ PASS |
| Quality registry | `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | exit 0 | ✓ PASS |
| Rewind proof file integrity | `cat build/frames/rewind-proof.txt`; `test ! -f build/frames/rewind-gap.txt`; `grep GET_STATUS build/ra-rewind/rewind-probe.py` | proof present/complete; gap absent; grep exit 1 (no status query) | ✓ PASS |
| Rewind child process cleanup | `kill -0 16929`; `pgrep -fl RetroArch` | kill -0 exit 1 (gone); pgrep exit 1 (none) | ✓ PASS |
| Run-ahead real-host | recorded hosted `MODE=run-ahead` run 49240420552 on last code head | conclusion=success (not re-run: needs the display; wiring unchanged) | ✓ PASS |

### Probe Execution

Not applicable — the phase declares no `scripts/*/tests/probe-*.sh`. Its rewind "probe" is the task-owned `build/ra-rewind/rewind-probe.py`, whose outcome was read directly above.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| SERIAL-01 | 21-01 | Constant-size round-trip; rejected state leaves instance and media unchanged | ✓ SATISFIED | `libretro.state.deterministic` Passed at HEAD |
| SERIAL-02 | 21-01, 21-02, 21-03 | `.info` deterministic claim behind cross-lane and no-alloc tests | ✓ SATISFIED | literals, gates, 8-lane hash compare, both no-alloc tests Passed at HEAD |
| REWIND-01 | 21-05, 21-06, 21-07 | Player can use RetroArch rewind; measured cost/size recorded | ✓ SATISFIED | Measured paused-rewind counter decrease in `build/frames/rewind-proof.txt` (exit 0, 57→56); cost/size enforced by `libretro.state.cost` |
| REWIND-02 | 21-05 | Player can use RetroArch run-ahead; real-host check under `tests/retroarch/` | ✓ SATISFIED | non-vacuous gating run-ahead check wired; hosted run green |
| CONTINUE-01 | 21-04 | Runner qualification/continuation with visible hash oracle and two card files | ✓ SATISFIED | `runner.continue` Passed at HEAD (card + disc) |

All five requirement IDs from the plan frontmatter are accounted for. `.planning/REQUIREMENTS.md:38` checks REWIND-01 `[x]` and the traceability row (line 97) says Complete, matching the proof. No orphaned requirement IDs.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX`/`PLACEHOLDER`/stub markers in the phase-modified tracked files (`grep` exit 1) | — | None |
| — | — | No hardcoded-empty or disabled test in a requirement-linked test file | — | None |

### Human Verification Required

None. The rewind path is proven by a recorded, reproducible command observing a real runtime state transition, and no requirement needs an owner-only hardware run beyond what the automation already covers (CLAUDE.md rule 6).

### Gaps Summary

No gaps remain. The prior verification's sole blocker — REWIND-01's rewind clause unproven — is closed by plan 21-07. The bounded local NCI probe (`build/ra-rewind/rewind-probe.py`) paused the pinned RetroArch, sent `REWIND`, and observed the guest frame counter at `0x80011004` fall from counter A `57` to counter B `56`. Because `READ_CORE_MEMORY` reads the live core and that counter is advanced once per VBlank, a decrease after `REWIND` is only possible if the core state (guest RAM) was rolled back; it therefore demonstrates the rewind path rather than merely exercising a command. The proof file carries the command, host, UTC date, counters, sequence, child pid and `exit=0`; the gap file is absent; the probe contains no status-query literal; the recorded pid is gone and no RetroArch process remains. REQUIREMENTS.md, the traceability row and the appended 21-06 gap-closure note all agree with the evidence, scoped honestly to a paused local probe with no hosted gate and no netplay session. `docs/libretro.md` now states the eight-state (~40 MiB) `rewind_buffer_size` requirement, the 20 MiB default shortfall, and the ~52 ms low-frame-rate run-ahead throughput limit. The other four requirement areas still pass at HEAD (11/11 targeted tests) and the quality registry exits 0. The only residual is that the full hosted CI was not re-run on the docs-only tail commits (f9466ab2, 4e6a5a67, 1861485a), which touch no code; every affected gate passes locally at HEAD.

---

_Verified: 2026-12-14T10:05:00Z_
_Verifier: Claude (gsd-verifier)_
