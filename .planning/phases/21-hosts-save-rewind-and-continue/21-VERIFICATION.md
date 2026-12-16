---
phase: 21-hosts-save-rewind-and-continue
verified: 2026-12-16T22:36:15Z
status: passed
score: 7/7 must-haves verified
covered_files: [".planning/phases/21-hosts-save-rewind-and-continue/21-01-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-01-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-07-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-07-SUMMARY.md", "docs/embedding.md", "docs/libretro.md", "docs/runner.md", "docs/saves.md", "docs/testing.md", "host/cards.c", "host/cards.h", "libretro/libretro.c", "libretro/schwaystation_libretro.info.in", "quality.json", "runner/exit_status.h", "runner/main.c", "tests/cmake/info_claims.cmake", "tests/cmake/info_claims_self_test.cmake", "tests/cmake/workflows.cmake", "tests/core/inventory.txt", "tests/core/test_state.c", "tests/core/tests.cmake", "tests/hygiene/tests.cmake", "tests/libretro/host.c", "tests/libretro/inventory.txt", "tests/libretro/tests.cmake", "tests/retroarch/action.yml", "tests/retroarch/run_retroarch.cmake", "tests/runner/inventory.txt", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:c3168888bf8c50ef761692f9ab7bbf4bd8d682cd9f4d36833a6e3c1f75615c02"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: passed
  previous_score: 7/7
  gaps_closed: []
  gaps_remaining: []
  regressions: []
---

# Phase 21: Hosts save, rewind and continue Verification Report

**Phase Goal:** RetroArch can serialize, rewind and run ahead with the core, and Playstead can continue a session from a saved state.
**Verified:** 2026-12-16T22:36:15Z
**Status:** passed
**Re-verification:** Yes — stale-fingerprint refresh after later phases changed covered source (the previous report's `covered_digest` no longer matched HEAD). No prior gaps existed; this pass re-verified the must-haves at HEAD and regenerated the fingerprint.

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `retro_serialize`/`retro_unserialize`/`retro_serialize_size` round-trip the state with a constant size, repeated saves are byte-identical, and a rejected state leaves the instance and its media unchanged (SERIAL-01) | ✓ VERIFIED | `libretro/libretro.c:2450-2522` still routes save/load through `schway_save_state`/`schway__state_load_diagnostic` and validates the envelope before applying; `tests/libretro/host.c:8103-8250` loops 30 frames asserting every-frame envelope/core-body equality against a reference instance, constant `p_serialize_size()`, byte-identical repeat saves, and after a checksum-damaged `p_unserialize` (returns false) memcmps both 131,072-byte card bytes and 2 MiB system RAM against baseline. Both files are unchanged since the ship merge. In the full HEAD workflow, `libretro.state.deterministic` Passed (13.35 s). |
| 2 | The `.info` `savestate = "true"` / `savestate_features = "deterministic"` claim is staged behind exact-value gates mapping to registered tests, cross-lane state hashes are byte-identical, and the load path validates without allocating (SERIAL-02) | ✓ VERIFIED | `libretro/schwaystation_libretro.info.in:18-19` holds both exact literals; `tests/cmake/info_claims.cmake:102-103` requires `true`/`deterministic` and `:128-129` maps `savestate` to `libretro.cheats.state`, `libretro.state.deterministic`, `libretro.state.no_alloc`. At HEAD `libretro.info.claims` Passed (0.02 s) and `.self_test` Passed (0.67 s); `core.state.load_no_alloc` Passed (0.07 s) and `libretro.state.no_alloc` Passed (0.17 s). Cross-lane: `.github/workflows/ci.yml:833-835` runs `hashes.cmake MODE=compare COUNT=8`; hosted run 49749958344 (head 6f8d62eb) `hash-equality` job concluded success. |
| 3 | The measured per-frame save/load cost and state size are recorded as the supported claim (REWIND-01 second clause) | ✓ VERIFIED | `tests/libretro/host.c:8304-8362` `test_state_cost` asserts the exact 3,774,446-byte envelope and prints p50 `serialize_us`/`unserialize_us` over 100 frames through the real `retro_serialize`/`retro_unserialize` path. At HEAD `libretro.state.cost` Passed (16.84 s). `docs/libretro.md:111-121` records the composition (32 + 16,656 + 3,757,758), host, date, exact command, exit 0, and that both p50 values exceed the 16.6 ms NTSC budget. |
| 4 | A player can use RetroArch's rewind with the core (REWIND-01 first clause; roadmap SC 3 first clause) | ✓ VERIFIED | Recorded one-shot probe `python3 -I build/ra-rewind/rewind-probe.py` exited 0 on `macOS-26.6.2-arm64-arm-64bit-Mach-O` at `2026-12-14T09:50:59Z`; `build/frames/rewind-proof.txt` records `counter_a=57`, `counter_b=56`, `sequence=7,21,57,60,60,59,57,56`, `pid=16929`, `exit=0`; `build/frames/rewind-gap.txt` is absent. The probe writes the proof only when the guest counter at `0x80011004` decreases after a paused `REWIND` (probe only calls `write_proof` when `counter_b < counter_a`), so a decrease proves the core state was rolled back. Recorded pid 16929 is gone (`kill -0` exit 1) and `pgrep -fl RetroArch` exit 1. The measured path (`libretro/libretro.c`, `tests/libretro/host.c`) is unchanged since the measurement; only later-phase runner/docs/tests files changed. `docs/libretro.md:98-109` cites the counters, command, host, date and scopes the claim to a paused local probe with no hosted gate. |
| 5 | A player can use RetroArch's run-ahead with the core, non-vacuously, with the real-host check kept under `tests/retroarch/` (REWIND-02) | ✓ VERIFIED | `tests/retroarch/run_retroarch.cmake:117-226` `MODE=run-ahead` enables `run_ahead_frames = "1"`, fails on any `[Run-Ahead]` log line, and requires enabled capture == runner frame 60 while disabled capture == frame 59 and != frame 60; `tests/retroarch/action.yml:224` adds `-DMODE=run-ahead`; `tests/cmake/workflows.cmake:81` asserts the step name and mode. Hosted run 49749958344 (code head 6f8d62eb) had the `build (macos-arm64)` `RetroArch host integration` step conclude success. |
| 6 | A host can qualify a session, run the initial segment and continue from a saved state through the runner, with the visible frame hash as oracle and the save directory holding the two 131,072-byte card files (CONTINUE-01) | ✓ VERIFIED | `runner/main.c` retains `--state-at-frame N:FILE` / `--load-state FILE` parsing and exclusions (lines 933-946, 1175-1187), `state_frame_field` reading `instance.frame` (count 1, width 8) at 1897-1904, `runner_load_state` requiring saved frame < `--frames` and starting at saved+1 (1959-1963), and `runner_write_state` through `schway_host_file_save_atomic` (1983). `runner/exit_status.h:8` `SCHWAY__EXIT_STATE = 5`. At HEAD `runner.continue` Passed (25.33 s) covering card + disc continuation, both 131,072-byte cards, byte-identical states from two card directories, and the negative controls; `runner.exit_table` and `.self_test` Passed. `docs/runner.md:66-67,842-858` and `docs/saves.md:43-46` document the flow. |
| 7 | The full `cmake --workflow --preset ci` is green and every phase requirement's test is green (plan 21-06 truth 5) | ✓ VERIFIED | `cmake --workflow --preset ci` exit 0 at HEAD `0e1e3324`, with 794/794 tests passed in the main suite and 8/8 in the release suite. Every requirement-linked test passed in that run: `libretro.state.deterministic`, `libretro.state.no_alloc`, `libretro.state.cost`, `core.state.load_no_alloc`, `libretro.info.claims(.self_test)`, `runner.continue`, `runner.exit_table(.self_test)`, `docs.budgets`, `docs.api_names(.self_test)`, and `policy.quality_metrics`. |

**Score:** 7/7 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `libretro/schwaystation_libretro.info.in` | exact `savestate`/`savestate_features` literals | ✓ VERIFIED | lines 18-19; unchanged since ship |
| `tests/cmake/info_claims.cmake` | boolean + exact-value + test mapping | ✓ VERIFIED | lines 93,102-103,128-129; test passes |
| `tests/cmake/info_claims_self_test.cmake` | negative controls | ✓ VERIFIED | self-test passes |
| `tests/libretro/host.c` | deterministic, no-alloc, cost modes | ✓ VERIFIED | all three pass at HEAD |
| `tests/core/test_state.c` | `state.load_no_alloc` with seven rejection classes | ✓ VERIFIED | lines 742-822; passes |
| `libretro/libretro.c` | serialize/unserialize + test-only counters under guard | ✓ VERIFIED | lines 2450-2522; production export check in host test |
| `runner/main.c` | two options, visitor frame read, atomic write, exit 5 | ✓ VERIFIED | lines 933-946, 1175-1187, 1897-1990, 3186 |
| `runner/exit_status.h` | `SCHWAY__EXIT_STATE = 5` | ✓ VERIFIED | line 8 and table row |
| `host/cards.c` / `.h` | `schway_host_file_save_atomic` | ✓ VERIFIED | wired by `runner.continue` |
| `tests/runner/tests.cmake` | `continue` card+disc+negatives | ✓ VERIFIED | lines 2053-2246; passes |
| `tests/retroarch/run_retroarch.cmake` | `MODE=run-ahead` | ✓ VERIFIED | lines 117-226 |
| `tests/retroarch/action.yml` | hosted run-ahead step | ✓ VERIFIED | line 224 |
| `tests/cmake/workflows.cmake` | step assertion | ✓ VERIFIED | line 81 |
| `docs/libretro.md` | claim, cost, rewind buffer, throughput, measured proof | ✓ VERIFIED | lines 84-121 |
| `docs/runner.md`, `docs/saves.md` | options, continuation, exit 5 | ✓ VERIFIED | runner.md 66-67, 842-858; saves.md 43-46 |
| `docs/embedding.md` | no-alloc contract | ✓ VERIFIED | unchanged |
| `quality.json` | refreshed `workload_sha256` + dated reason | ✓ VERIFIED | `policy.quality_metrics` passes; fingerprint `a6a4e57f...` |
| `build/frames/rewind-proof.txt` | rewind proof (only outcome file) | ✓ VERIFIED | read directly; `rewind-gap.txt` absent |
| `build/ra-rewind/rewind-probe.py` | bounded NCI probe, no status query | ✓ VERIFIED | read directly; writes proof only on counter decrease; child terminated |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `tests/libretro/host.c` | `tests/libretro/tests.cmake` | `libretro.state.deterministic` registered | WIRED | test passes |
| `tests/libretro/host.c` | `src/state.c` | envelope core payload vs `schway_save_state` body | WIRED | memcmp at host.c:8144-8153 |
| `libretro/libretro.c` | `tests/libretro/host.c` | test counters resolved through module sym | WIRED | `libretro.state.no_alloc` passes |
| `.info` | `tests/libretro/inventory.txt` | claim maps to three registered state tests | WIRED | `info_claims` passes |
| `runner/main.c` | `host/cards.c` | atomic state writer | WIRED | `runner.continue` passes |
| `runner/main.c` | `include/schwaystation.h` | `schway_state_visit` `instance.frame` | WIRED | visitor field at 1897-1904 |
| `runner/exit_status.h` | `docs/runner.md` | exit table both directions | WIRED | `runner.exit_table` + self-test pass |
| `tests/retroarch/action.yml` | `run_retroarch.cmake` | run-ahead step passes MODE | WIRED | workflows assertion line 81 |
| `docs/libretro.md` | `build/frames/rewind-proof.txt` | rewind paragraph cites measured counters and command | WIRED | lines 104-109 match the proof file |
| `docs/libretro.md` | `src/state.c` | buffer sentence uses the 3,774,446-byte envelope | WIRED | lines 99-102, 113-114 |
| `quality.json` | `tests/retroarch/action.yml` | workload fingerprint covers step sequence | WIRED | `policy.quality_metrics` passes |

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
| Full local CI workflow at HEAD | `cmake --workflow --preset ci` | exit 0; 794/794 main tests and 8/8 release tests passed | ✓ PASS |
| Deterministic envelope round-trip | rerun within the full HEAD workflow: `libretro.state.deterministic` | Passed 13.35 s | ✓ PASS |
| Module + core no-allocation load | rerun within the full HEAD workflow: `libretro.state.no_alloc`, `core.state.load_no_alloc` | Passed 0.17 s / 0.07 s | ✓ PASS |
| `.info` claim and negative controls | rerun within the full HEAD workflow: `libretro.info.claims(.self_test)` | 2/2 Passed | ✓ PASS |
| Runner card+disc continuation | rerun within the full HEAD workflow: `runner.continue` | Passed 25.33 s | ✓ PASS |
| Cost producer exact size | rerun within the full HEAD workflow: `libretro.state.cost` | Passed 16.84 s (asserts 3,774,446) | ✓ PASS |
| Exit table both directions | rerun within the full HEAD workflow: `runner.exit_table(.self_test)` | 2/2 Passed | ✓ PASS |
| Docs gates | rerun within the full HEAD workflow: `docs.budgets`, `docs.api_names(.self_test)` | 3/3 Passed | ✓ PASS |
| Quality registry | rerun within the full HEAD workflow: `policy.quality_metrics` | Passed 107.64 s | ✓ PASS |
| Run-ahead real-host | hosted CI run 49749958344 (head 6f8d62eb), `build (macos-arm64)` "RetroArch host integration" step | conclusion success (includes `-DMODE=run-ahead`) | ✓ PASS |
| Cross-lane identical states | hosted CI run 49749958344 `hash-equality` job (`hashes.cmake MODE=compare COUNT=8`) | conclusion success | ✓ PASS |
| Rewind proof file integrity | `cat build/frames/rewind-proof.txt`; `test ! -f build/frames/rewind-gap.txt`; inspect probe write path | proof present/complete; gap absent; proof written only when `counter_b < counter_a` | ✓ PASS |
| Rewind child process cleanup | `kill -0 16929`; `pgrep -fl RetroArch` | kill -0 exit 1 (gone); pgrep exit 1 (none) | ✓ PASS |

### Probe Execution

The phase declares no `scripts/*/tests/probe-*.sh`. Its rewind "probe" is the task-owned `build/ra-rewind/rewind-probe.py`, whose recorded outcome was read directly.

| Probe | Command | Result | Status |
| ----- | ------- | ------ | ------ |
| `build/ra-rewind/rewind-probe.py` | `python3 -I build/ra-rewind/rewind-probe.py` (recorded 2026-12-14T09:50:59Z) | exit 0; counter A 57 → counter B 56; proof file written, gap absent | PASS (recorded; not re-run because the measured core path is unchanged and the probe drives a local RetroArch) |

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| SERIAL-01 | 21-01 | Constant-size round-trip; rejected state leaves instance and media unchanged | ✓ SATISFIED | `libretro.state.deterministic` Passed at HEAD (13.35 s) |
| SERIAL-02 | 21-01, 21-02, 21-03 | `.info` deterministic claim behind cross-lane and no-alloc tests | ✓ SATISFIED | exact literals + `info_claims` gate; `core.state.load_no_alloc` and `libretro.state.no_alloc` Passed; hosted `hash-equality` success |
| REWIND-01 | 21-05, 21-06, 21-07 | Player can use RetroArch rewind; measured cost/size recorded | ✓ SATISFIED | recorded paused-rewind counter decrease (exit 0, 57→56); `libretro.state.cost` Passed and docs record the claim |
| REWIND-02 | 21-05 | Player can use RetroArch run-ahead; real-host check under `tests/retroarch/` | ✓ SATISFIED | non-vacuous gating run-ahead check wired; hosted step success on run 49749958344 |
| CONTINUE-01 | 21-04 | Runner qualification/continuation with visible hash oracle and two card files | ✓ SATISFIED | `runner.continue` Passed at HEAD (25.33 s; card + disc) |

All five requirement IDs from the plan frontmatter are accounted for. `.planning/REQUIREMENTS.md` marks each `[x]` and the traceability rows (lines 95-98, 104) say Complete. No orphaned requirement IDs map to Phase 21.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX`/`PLACEHOLDER`/`not yet implemented`/`coming soon` markers in the covered files (`grep` exit 1) | — | None |
| — | — | No hardcoded-empty or disabled test in a requirement-linked test file | — | None |

### Human Verification Required

None. The rewind path is proven by a recorded, reproducible command observing a real runtime state transition, and the run-ahead and cross-lane claims are backed by hosted CI runs. No requirement needs an owner-only hardware run beyond what the automation covers (CLAUDE.md rule 6).

### Gaps Summary

No gaps. This pass was triggered because later phases (22 and 23) changed several covered files after the phase's previous verification — `runner/main.c`, `runner/exit_status.h`, `tests/runner/tests.cmake`, `tests/runner/inventory.txt`, `tests/libretro/tests.cmake`, `tests/cmake/workflows.cmake`, `docs/runner.md`, `docs/saves.md`, `docs/testing.md`, `quality.json` — leaving the old `covered_digest` stale. Re-verification at HEAD confirms every phase-21 must-have still holds: the libretro serialization and no-alloc code and tests are byte-for-byte unchanged since the ship merge, the runner continuation options and exit status 5 survive the phase-22/23 additions and `runner.continue` passes, the run-ahead step and cross-lane hash comparison are exercised by a green hosted run, and the recorded rewind proof remains the only outcome file. The full local `cmake --workflow --preset ci` exits 0 at HEAD with 794/794 and 8/8 tests passed, and the fingerprint was regenerated from the covered inputs listed above.

---

_Verified: 2026-12-16T22:36:15Z_
_Verifier: Claude (gsd-verifier)_
