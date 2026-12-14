---
phase: 21-hosts-save-rewind-and-continue
verified: 2026-12-14T09:40:00Z
status: gaps_found
score: 6/7 must-haves verified
covered_files: [".planning/phases/21-hosts-save-rewind-and-continue/21-01-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-01-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-02-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-03-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-04-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-05-SUMMARY.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-PLAN.md", ".planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md", "docs/embedding.md", "docs/libretro.md", "docs/runner.md", "docs/saves.md", "docs/testing.md", "host/cards.c", "host/cards.h", "libretro/libretro.c", "libretro/schwaystation_libretro.info.in", "quality.json", "runner/exit_status.h", "runner/main.c", "tests/cmake/info_claims.cmake", "tests/cmake/info_claims_self_test.cmake", "tests/cmake/workflows.cmake", "tests/core/inventory.txt", "tests/core/test_state.c", "tests/core/tests.cmake", "tests/hygiene/tests.cmake", "tests/libretro/host.c", "tests/libretro/inventory.txt", "tests/libretro/tests.cmake", "tests/retroarch/action.yml", "tests/retroarch/run_retroarch.cmake", "tests/runner/inventory.txt", "tests/runner/tests.cmake"]
covered_digest: "v4:sha256:d1bf7b0d66093eeee1798939ebd6973af15ae5820b366db212968e2aa0cf9bd9"
behavior_unverified: 0
overrides_applied: 0
gaps:
  - truth: "A player can use RetroArch's rewind with the core (roadmap Success Criterion 3, first clause; REWIND-01, first clause)"
    status: failed
    reason: "The only rewind evidence is a one-shot local Network Command Interface probe that exited 1 and wrote `build/frames/rewind-gap.txt` = 'NCI unavailable: SCREENSHOT: no screenshot flushed for capture c after a bounded 10 s poll while paused'. Capture A was taken, but no capture after a REWIND was ever compared, so neither A==C nor A!=B was demonstrated. No rewind path is exercised by the gating `tests/retroarch/` run-ahead check or by CI. The docs state the evidence gap honestly, but the requirement checkbox and `requirements-completed: [REWIND-01]` record it as proven. The same open review finding (WR-02) also notes the ~40 MiB rewind-buffer requirement (the 20 MiB default is smaller than the 3,774,446-byte envelope) is not documented for a player."
    artifacts:
      - path: "build/frames/rewind-gap.txt"
        issue: "Records only the failing SCREENSHOT poll; no successful post-rewind capture exists."
      - path: "docs/libretro.md"
        issue: "States the evidence gap but does not tell a player that rewind needs a rewind_buffer_size of at least eight envelopes (~40 MiB)."
      - path: ".planning/REQUIREMENTS.md"
        issue: "REWIND-01 is checked [x] and traceability says Complete although the rewind clause is unproven."
    missing:
      - "A recorded rewind run that proves a post-REWIND capture equals an earlier capture and differs from the pre-rewind capture (A==C, A!=B), or a follow-up todo bound to the phase that first needs it."
      - "A user-facing statement in docs/libretro.md that rewind needs a rewind_buffer_size of at least eight envelopes (~40 MiB) because the 20 MiB default is smaller than the state."
---

# Phase 21: Hosts save, rewind and continue Verification Report

**Phase Goal:** RetroArch can serialize, rewind and run ahead with the core, and Playstead can continue a session from a saved state.
**Verified:** 2026-12-14T09:40:00Z
**Status:** gaps_found
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `retro_serialize`/`retro_unserialize`/`retro_serialize_size` round-trip the state with a constant size, repeated saves are byte-identical, and a rejected state leaves the instance and its media unchanged (SERIAL-01) | ✓ VERIFIED | `tests/libretro/host.c:8103` `test_state_deterministic` compares each frame's envelope core body with a reference `schway_save_state`, asserts `size == first_size` and `p_serialize_size() == first_size`, memcmps the repeat save, and after a checksum-damaged `p_unserialize` (false) memcmps both 131,072-byte card bytes and 2 MiB system RAM against the baseline. `ctest -R '^libretro\.state\.deterministic$'` → Passed 3.50 s |
| 2 | The `.info` `savestate = "true"` / `savestate_features = "deterministic"` claim is staged behind exact-value gates mapping to registered tests, cross-lane state hashes are byte-identical, and the load path validates without allocating (SERIAL-02) | ✓ VERIFIED | `libretro/schwaystation_libretro.info.in:18-19`; `tests/cmake/info_claims.cmake:93,102-103,128` requires both literals and maps `savestate` to `libretro.cheats.state`, `libretro.state.deterministic`, `libretro.state.no_alloc`; `libretro.info.claims` and `.self_test` pass. `core.state.load_no_alloc` and `libretro.state.no_alloc` pass; counters live under `SCHWAYSTATION_LIBRETRO_TESTING` (`libretro.c:2816-2828`) and `nm -gU` on the production dylib shows 0 counter symbols. Cross-lane: `.github/workflows/ci.yml:822-823` runs `hashes.cmake MODE=compare COUNT=8` over the eight lanes' `state sha256` rows (`tests/cmake/hashes.cmake:50,59,63`) |
| 3 | The measured per-frame save/load cost and state size are recorded as the supported claim (REWIND-01 second clause) | ✓ VERIFIED | `state-cost` mode (`tests/libretro/host.c`) asserts the exact envelope 3,774,446 and prints nearest-rank p50 over 100 warm frames; direct run `build/ci/tests/schwaystation-test-libretro-host build/ci/libretro/schwaystation_libretro.dylib state-cost` → `serialize_size=3774446`, `serialize_us=26174`, `unserialize_us=26480`, exit 0. `docs/libretro.md:102-112` records the composition, 26,168/26,506 µs p50, host, date, command, exit status, and states both exceed the 16.6 ms NTSC budget. `libretro.state.cost` passes |
| 4 | A player can use RetroArch's rewind with the core (REWIND-01 first clause; roadmap SC 3 first clause) | ✗ FAILED | `build/frames/rewind-gap.txt` = "NCI unavailable: SCREENSHOT: no screenshot flushed for capture c after a bounded 10 s poll while paused"; the probe exited 1. No post-REWIND capture was compared, and no gating rewind check exists. See Gaps Summary |
| 5 | A player can use RetroArch's run-ahead with the core, non-vacuously, with the real-host check kept under `tests/retroarch/` (REWIND-02) | ✓ VERIFIED | `tests/retroarch/run_retroarch.cmake:117-228` `MODE=run-ahead` enables `run_ahead_frames = "1"`, fails on any `[Run-Ahead]` log line, and requires enabled capture == runner frame 60, disabled capture == runner frame 59 and != frame 60, plus `verify.py distinct runner59 runner60`. `tests/retroarch/action.yml:216-224` adds the step; `tests/cmake/workflows.cmake` asserts its name and `-DMODE=run-ahead`. Hosted run 49240420552 (`gh run view`) conclusion=success on 46ce1c2c includes the step |
| 6 | A host can qualify a session, run the initial segment and continue from a saved state through the runner, with the visible frame hash as oracle and the save directory holding the two 131,072-byte card files (CONTINUE-01) | ✓ VERIFIED | `runner/main.c` adds `--state-at-frame N:FILE` / `--load-state FILE` with `RUNNER_STATE_MAX_BYTES`, the `instance.frame` visitor read, K<N, start at K+1, and `schway_host_file_save_atomic`; `tests/runner/tests.cmake:2053` `continue` case compares the continuation's frame-120 and state hashes with the baseline, requires both 131,072-byte cards and byte-identical states from two directories, and covers a disc continuation with `--hash` only plus every negative control. `ctest -R '^runner\.continue$'` → Passed 5.76 s |
| 7 | The full `cmake --workflow --preset ci` is green on the final head and every phase requirement's test is green (plan 21-06 truth 5) | ✓ VERIFIED | Summary records exit 0 on 4a3d0389; hosted full CI run 49240420552 green on 46ce1c2c; the only later commits (4a3d0389 quality.json fingerprint; e5d3ed97 docs) have their own gates passing at HEAD (`quality.cmake` exit 0; `docs.budgets`/`docs.api_names` Passed). No hosted run exists on the two docs/registry-only tail commits (noted as residual, not a code gap) |

**Score:** 6/7 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `libretro/schwaystation_libretro.info.in` | exact `savestate`/`savestate_features` literals | ✓ VERIFIED | lines 18-19 |
| `tests/cmake/info_claims.cmake` | boolean + exact-value + test mapping | ✓ VERIFIED | lines 93,102-103,128 |
| `tests/cmake/info_claims_self_test.cmake` | negative controls | ✓ VERIFIED | self-test passes |
| `tests/libretro/host.c` | deterministic, no-alloc, cost modes | ✓ VERIFIED | 8103, 8251, 8349; all pass |
| `tests/core/test_state.c` | `state.load_no_alloc` | ✓ VERIFIED | test passes |
| `libretro/libretro.c` | test-only counters under guard | ✓ VERIFIED | 170-175, 1012, 2816-2828; absent from production dylib |
| `runner/main.c` | two options, visitor frame read, atomic write, exit 5 | ✓ VERIFIED | 143, 885-898, 1121-1237, 1774-1860 |
| `runner/exit_status.h` | `SCHWAY__EXIT_STATE = 5` | ✓ VERIFIED | line 8 |
| `host/cards.c` / `.h` | `schway_host_file_save_atomic` | ✓ VERIFIED | cards.c:797 |
| `tests/runner/tests.cmake` | `continue` card+disc+negatives | ✓ VERIFIED | line 2053 |
| `tests/retroarch/run_retroarch.cmake` | `MODE=run-ahead` | ✓ VERIFIED | lines 117-228 |
| `tests/retroarch/action.yml` | hosted run-ahead step | ✓ VERIFIED | lines 216-224 |
| `tests/cmake/workflows.cmake` | step assertion | ✓ VERIFIED | line 81 |
| `docs/libretro.md` | claim, cost, rewind gap | ✓ VERIFIED | lines 90-112 |
| `docs/runner.md`, `docs/saves.md` | options, continuation, exit 5 | ✓ VERIFIED | exit-table passes |
| `docs/embedding.md` | no-alloc contract | ✓ VERIFIED | line 689 |
| `quality.json` | refreshed `workload_sha256` + dated reason | ✓ VERIFIED | line 16 fingerprint; line 57 reason; `quality.cmake` exit 0 |
| `build/frames/rewind-gap.txt` | rewind evidence (or gap) | ⚠️ PRESENT (gap) | records the failed probe, not a proof |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `tests/libretro/host.c` | `tests/libretro/tests.cmake` | `libretro.state.deterministic` registered | WIRED | test line 482 |
| `tests/libretro/host.c` | `src/state.c` | envelope core payload vs `schway_save_state` body | WIRED | memcmp in `test_state_deterministic` |
| `libretro/libretro.c` | `tests/libretro/host.c` | test counters resolved through `module_sym` | WIRED | `state-no-alloc` mode passes |
| `.info` | `tests/libretro/inventory.txt` | claim maps to three registered state tests | WIRED | `info_claims` passes |
| `runner/main.c` | `host/cards.c` | atomic state writer | WIRED | `schway_host_file_save_atomic` call |
| `runner/main.c` | `include/schwaystation.h` | `schway_state_visit` `instance.frame` only | WIRED | `state_frame_field` matches count 1/width 8 |
| `runner/exit_status.h` | `docs/runner.md` | exit table both directions | WIRED | `runner.exit_table` + self-test pass |
| `tests/retroarch/action.yml` | `run_retroarch.cmake` | run-ahead step passes MODE | WIRED | workflows assertion |
| `quality.json` | `tests/retroarch/action.yml` | workload fingerprint covers step sequence | WIRED | refreshed from run 49240420552 |
| `docs/libretro.md` | `tests/libretro/host.c` | documented p50 from cost producer | WIRED | re-run matches (26,174/26,480 µs) |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `libretro.state.deterministic` | envelope core body | live module instance vs reference | Yes | ✓ FLOWING |
| `libretro.state.cost` | p50 timings | real `retro_serialize`/`retro_unserialize` over 100 frames | Yes | ✓ FLOWING |
| `runner.continue` | frame/state hashes, card files | `gpu_motion.exe` continuation vs baseline; on-disk cards | Yes | ✓ FLOWING |
| `--load-state` | saved frame K | `schway_state_visit` `instance.frame` | Yes | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Deterministic envelope round-trip | `ctest --test-dir build/ci -R '^libretro\.state\.deterministic$'` | Passed 3.50 s | ✓ PASS |
| Module no-allocation load | `ctest --test-dir build/ci -R '^libretro\.state\.no_alloc$'` | Passed 0.09 s | ✓ PASS |
| Core no-allocation load + rejections | `ctest --test-dir build/ci -R '^core\.state\.load_no_alloc$'` | Passed 0.05 s | ✓ PASS |
| `.info` claim and negative controls | `ctest --test-dir build/ci -R '^libretro\.info\.claims(\.self_test)?$'` | 2/2 Passed | ✓ PASS |
| Runner card+disc continuation | `ctest --test-dir build/ci -R '^runner\.continue$'` | Passed 5.76 s | ✓ PASS |
| Cost producer exact size and p50 | `build/ci/tests/schwaystation-test-libretro-host build/ci/libretro/schwaystation_libretro.dylib state-cost` | `serialize_size=3774446`, `serialize_us=26174`, `unserialize_us=26480`, exit 0 | ✓ PASS |
| Exit table both directions | `ctest --test-dir build/ci -R '^runner\.exit_table(\.self_test)?$'` | 2/2 Passed | ✓ PASS |
| Docs gates | `ctest --test-dir build/ci -R '^docs\.(budgets\|api_names)$'` | 2/2 Passed | ✓ PASS |
| Quality registry | `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | exit 0 | ✓ PASS |
| Hosted full CI (measurement head) | `gh run view 49240420552` | conclusion=success, head 46ce1c2c | ✓ PASS |
| Rewind probe | `build/frames/rewind-gap.txt` | `NCI unavailable: SCREENSHOT: ...`, probe exit 1 | ✗ FAIL |
| Run-ahead real-host | recorded `MODE=run-ahead` local run (plan 21-05) | exit 0; enabled==runner60, disabled==runner59 and !=60 | ✓ PASS (not re-run: RetroArch needs the display) |

### Probe Execution

Not applicable — the phase declares no `scripts/*/tests/probe-*.sh`; its only "probe" is the one-shot rewind NCI command recorded in `build/frames/rewind-gap.txt`.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| SERIAL-01 | 21-01 | Constant-size round-trip; rejected state leaves instance and media unchanged | ✓ SATISFIED | `libretro.state.deterministic` passes |
| SERIAL-02 | 21-01, 21-02, 21-03 | `.info` deterministic claim behind cross-lane and no-alloc tests | ✓ SATISFIED | claim literals, gates, 8-lane hash compare, both no-alloc tests pass |
| REWIND-01 | 21-05, 21-06 | Player can use RetroArch rewind; measured cost/size recorded | ✗ BLOCKED | Cost/size half satisfied; rewind half unproven (probe exit 1, no post-REWIND capture) |
| REWIND-02 | 21-05 | Player can use RetroArch run-ahead; real-host check under `tests/retroarch/` | ✓ SATISFIED | non-vacuous gating run-ahead check; hosted run green |
| CONTINUE-01 | 21-04 | Runner qualification/continuation with visible hash oracle and two card files | ✓ SATISFIED | `runner.continue` passes (card + disc) |

All five requirement IDs from the plan frontmatter are accounted for.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX`/`PLACEHOLDER`/stub markers in any phase-modified file | — | None |
| — | — | No hardcoded-empty or disabled test in a requirement-linked test file | — | None |

### Human Verification Required

None beyond the rewind gap; rewind "player can use" would be a real-host human observation, but because the gap is an observable absence of evidence it is recorded as a blocker, not a human-verification item.

### Gaps Summary

The phase delivers four of its five requirement areas in the codebase and proves them with passing gating tests: serialization determinism and no-allocation load (`libretro.state.deterministic`, `libretro.state.no_alloc`, `core.state.load_no_alloc`, the `.info` claim gate, the eight-lane state-hash comparison), run-ahead (the non-vacuous hosted `MODE=run-ahead` check), the measured save/load cost and envelope (exact 3,774,446 bytes; p50 26,174/26,480 µs on re-run, both honestly above the 16.6 ms budget), and runner continuation (`runner.continue` covers cards and disc, the visible hash oracle, two 131,072-byte cards, byte-identical states, and every negative control).

The one unachieved outcome is rewind. REWIND-01's first clause — "A player can use RetroArch's rewind with the core" — is not demonstrated: the sole evidence is a one-shot NCI probe that exited 1 because the pinned RetroArch did not flush a paused screenshot after `REWIND`, so no capture after rewind was ever compared. The gating run-ahead check exercises no rewind path, and no CI test covers rewind. The docs state the gap honestly, but `.planning/REQUIREMENTS.md` checks REWIND-01 `[x]`, traceability says Complete, and `21-06-SUMMARY.md` declares `requirements-completed: [REWIND-01]` — that status overstates the evidence. This is the open code-review warning WR-02, explicitly left for the verifier. A second, smaller part of the same finding is that `docs/libretro.md` never tells a player rewind needs a `rewind_buffer_size` of at least eight envelopes (~40 MiB); at the 20 MiB default rewind holds only a handful of frames even if the frontend path worked.

Plan 21-06 itself permits recording the probe failure as the evidence gap and leaning on the run-ahead and in-process tests. That is a defensible engineering fallback, but it does not satisfy the roadmap Success Criterion and requirement text as written. The gap is therefore reported as failed: either produce a recorded rewind proof (another frontend path or an interactive unpaused capture) or downgrade REWIND-01 to an explicit open verification limit bound to a follow-up, and add the buffer-size sentence to the guide. Run-ahead's correctness proof is sound; its throughput limitation is disclosed in the measured-cost paragraph, though the docs do not spell out that run-ahead at ~52 ms per presented frame is a low-frame-rate option (review IN-01, info-level). `quality.json` IN-07 (serial-less homebrew discs cannot serialize through libretro while the runner accepts them) remains an open info-level documentation asymmetry.

---

_Verified: 2026-12-14T09:40:00Z_
_Verifier: Claude (gsd-verifier)_
