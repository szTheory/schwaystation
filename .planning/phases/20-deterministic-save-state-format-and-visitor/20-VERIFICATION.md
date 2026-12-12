---
phase: 20-deterministic-save-state-format-and-visitor
verified: 2026-12-12T07:09:18Z
status: passed
score: 24/24 must-haves verified
covered_files: [".planning/phases/20-deterministic-save-state-format-and-visitor/20-01-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-01-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-02-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-02-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-03-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-03-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-04-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-04-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-05-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-05-SUMMARY.md", "docs/cheats.md", "docs/embedding.md", "docs/runner.md", "docs/saves.md", "include/schwaystation.h", "libretro/libretro.c", "quality.json", "runner/main.c", "src/instance.c", "src/internal.h", "src/state.c", "src/state.h", "src/state_diagnostic.h", "tests/abi/inventory.txt", "tests/abi/tests.cmake", "tests/api/v11.c", "tests/api/v12.c", "tests/core/inventory.txt", "tests/core/test_run.c", "tests/core/test_state.c", "tests/core/tests.cmake", "tests/fixtures/boot_tests.c", "tests/fixtures/inventory.txt", "tests/fixtures/tests.cmake", "tests/fuzz/memcard.c", "tests/gpu/gpu_tests.c", "tests/gpu/spans.c", "tests/gpu/transfers.c", "tests/header/header.c", "tests/header/header.cpp"]
covered_digest: "v4:sha256:b40f205b0b89946121e33c8885a4fd16cee257b66689f89c3e99af18ad0290a6"
behavior_unverified: 0
overrides_applied: 0
---

# Phase 20: Deterministic Save State Format and Visitor Verification Report

**Phase Goal:** A player or host can save the whole machine to a fixed-size, validated byte buffer and restore it so the run continues exactly as an uninterrupted run, with memory cards outside the ordinary state.
**Verified:** 2026-12-12T07:09:18Z
**Status:** passed
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | 24-byte header (magic 0-7, format 8-11, behaviour 12-15, total 16-19, body CRC 20-23); save/load/save byte-identical | ✓ VERIFIED | `SCHWAY__STATE_HEADER_SIZE 24u` (src/state.h:24); `SCHWAY__STATE_FORMAT 22u` (src/internal.h:26); `H_BEHAVIOUR 12/H_TOTAL 16/H_BODY_CRC 20` (src/state.c:24-27); `state.stable_bytes` rc=0, `state_bytes=3757758`; round-trip equality asserted in test_state.c |
| 2 | Visitor emits header fields then body in WRITE order; reproduces saved bytes except zero CRC slot | ✓ VERIFIED | `header_io` VISIT branch src/state.c:70-77; `state.visit` rc=0 asserts names[0..4]=header.*, `c.n==n`, `stream[0..20)==good[0..20)`, `stream[24..n)==good[24..n)`, `stream[20..24)==0` (test_state.c:1320-1335) |
| 3 | Format-21/older refused with `ERR_STATE_VERSION` before body; body corruption → `ERR_STATE_CRC` | ✓ VERIFIED | Order in `schway__state_load_diagnostic` src/state.c:335-367: magic→size→format→behaviour→total→CRC→disc→VALIDATE; `state.rejects` rc=0 covers format 21/19/17/5 and body/CRC corruption |
| 4 | Behaviour mismatch → `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR` (15) before body | ✓ VERIFIED | src/state.c:352-354; `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR 15u` include/schwaystation.h:32; `state.rejects` behaviour 20/22 cases rc=0 |
| 5 | Visitor-derived test cursors are absolute; no hardcoded CRC at offset 16 | ✓ VERIFIED | `grep -rnE 'candidate \+ 16u|SCHWAY__STATE_HEADER_SIZE \+ field\.offset' tests` → no matches; GPU/fuzz tests reseal via `schway__state_seal`; gpu/transfer/span/fuzz tests pass |
| 6 | Public version probe reports state_format 22, behaviour_revision 21 | ✓ VERIFIED | src/instance.c:390-391; test_state.c:2518-2519 asserts 22/21 |
| 7 | No-content restored instance continues identically (frame/PCM/body) 30 frames; empty rings | ✓ VERIFIED (behavioral) | `core.state.fork_no_content` passed 0.64s; test_state.c:1582-1635 compares frame hash, PCM hash, body bytes each frame; `run_frame_drain` asserts dropped==0 and audio_count==0 |
| 8 | spu_tone fixture restored instance continues identically 30 frames; tone started; empty rings | ✓ VERIFIED (behavioral) | `fixtures.boot.spu_fork` passed 1.06s; boot_tests.c:1429-1492, tone_started asserted 1, 30 compared frames |
| 9 | Four existing state functions unchanged; four `_with` validate size tag/reserved words/allowed flags before instance | ✓ VERIFIED | src/state.c:238-261 `state_options`; `abi.api_v11`/`abi.api_v12` pass; header c17/cxx17 pass |
| 10 | NULL options convention (size→0; save/load/visit→default flags); unknown flag → `ERR_ARGUMENT` | ✓ VERIFIED | src/state.c:320-462; v12 test rc=0 covers NULL, short tag, reserved word, unknown flag, not-allowed flag |
| 11 | `LOAD_IGNORE_DISC` skips both disc checks; receiver keeps identity; never adopts saved | ✓ VERIFIED (behavioral) | src/state.c:361-384; `disc_override_policy` test_state.c:1691-1760 asserts OK, receiver identity preserved, next save writes receiver identity |
| 12 | API 12 compiles C17/C++17 fatal warnings; v12 touches every new name | ✓ VERIFIED | `abi.header.c17`, `abi.header.cxx17`, `abi.api_v12`, `abi.api_version`, `docs.api_names` all pass; `SCHWAY_API_VERSION 12` |
| 13 | `schway_status_string` names new status; embedding guide documents it | ✓ VERIFIED | src/instance.c:666,698-699; docs/embedding.md status row; v12 test asserts non-NULL/non-unknown |
| 14 | Ordinary state excludes cards; cards state = ordinary + 262,152 and ≤ 4,194,304 | ✓ VERIFIED | Cards `cards_io` no-op without flag src/state.c:112-114; `state.round_trip` asserts `cards == ordinary + 262152`, `cards <= 4*1024*1024` (test_state.c:661-663) |
| 15 | Cards buffers/visitor sized from `schway_state_size_with`; ordinary buffers not enlarged | ✓ VERIFIED | test_state.c:113-126 `cards_cap` from `state_size_with`, `cards_cap > state_cap`, five cards buffers |
| 16 | Cards save/load restores both primary cards' 131,072 bytes and fresh bit | ✓ VERIFIED (behavioral) | src/state.c:100-133; round_trip memcmp both images and fresh bits (test_state.c:676-682) |
| 17 | Cards APPLY bumps both generations; ordinary APPLY leaves them | ✓ VERIFIED (behavioral) | src/state.c:127-129; round_trip asserts gen+1 for both slots, ordinary load leaves receiver cards/gens (test_state.c:683-695) |
| 18 | Cross-mode loads → `ERR_STATE_VERSION` before apply; format high bit compared not masked | ✓ VERIFIED | src/state.c:64-66,347-350 exact compare; `cards_negative_controls` both directions + receiver unchanged (test_state.c:1237-1290) |
| 19 | Cards visitor exposes four dotted fields; plain visit exposes none; card-only edit doesn't change ordinary bytes; corrupted card byte → CRC | ✓ VERIFIED | Cards visitor test_state.c:1384-1410; ordinary exclusion 1402-1410; CRC refusal 1274-1282 |
| 20 | quality.json state.bytes floor=ceiling=3,757,758 with dated reason and hosted run URL | ✓ VERIFIED | quality.json:10 `{"floor":3757758,"ceiling":3757758}`; reason cites run 48939233734 job 150520040036 (gh API conclusion=success); `cmake -DMETRIC=state.bytes -DMEASURED=3757758` rc=0 |
| 21 | quality.json size.wasm floor=ceiling=1,008,332 with dated reason and run URL | ✓ VERIFIED | quality.json:17; reason cites wasm32 job 150513052880 (measured 1008332; the green run 48939233734 wasm32 job passed against the 1008332 bound) |
| 22 | Guides document 24-byte header, visitor contract, options API, cards policy; runner/cheats say 24-byte | ✓ VERIFIED | docs/embedding.md:688-689,742-745,766-772; runner.md:566; cheats.md:52; saves.md:36-41; no "20-byte" remains; `docs.api_names`/`docs.budgets` pass |
| 23 | DEC.62/DEC.67 dated STATE-04 amendments; preparation note names explicit cards mode | ✓ VERIFIED | DECISIONS.md:126,131 amendments c. 2026-12-11; PSX-PERIPHERALS-AND-SAVES.md:197 explicit cards mode |
| 24 | Pinned gpu_motion hashes unchanged; full `cmake --workflow --preset ci` green on final head | ✓ VERIFIED | `fixtures.gpu_motion.state.150/180` pass; full local workflow on head 32c623e8 exit 0, 775 tests + 8 release tests passed, package generated (`/tmp/phase20-ci-gate.log`, `CI_WORKFLOW_RC=0`) |

**Score:** 24/24 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `src/internal.h` | format 22, behaviour 21 | ✓ VERIFIED | lines 25-26 |
| `src/state.h` | header size 24, options size first with append-safe asserts, raw block helper, `io.flags` | ✓ VERIFIED | lines 24,29-33,63,320 |
| `src/state.c` | header VISIT/record, ordering checks, options validator, cards section | ✓ VERIFIED | 1-470 |
| `src/state_diagnostic.h` | trailing flags parameter | ✓ VERIFIED | declaration matches definition |
| `src/instance.c` | behaviour status string/case | ✓ VERIFIED | 666,698 |
| `include/schwaystation.h` | API 12, status 15, options struct, two flags, four `_with` | ✓ VERIFIED | 14,32,350-355 and prototypes |
| `runner/main.c` | header size 24, body-only hash | ✓ VERIFIED | 1676,1707 |
| `libretro/libretro.c` | diagnostic load passes flags | ✓ VERIFIED | build passes |
| `tests/core/test_state.c` | fork, visit, rejects, round-trip, cards | ✓ VERIFIED | substantive assertions; rc=0 |
| `tests/fixtures/boot_tests.c` | spu_fork | ✓ VERIFIED | 1429-1492; rc=0 |
| `tests/api/v12.c` | frozen API-12 caller | ✓ VERIFIED | rc=0 |
| `quality.json` | state.bytes and size.wasm exact bounds + hosted reasons | ✓ VERIFIED | valid JSON; registry rc=0 |
| docs (embedding/runner/cheats/saves) | shipped contract | ✓ VERIFIED | greps + docs gates |
| inventory/CMake registrations | core.state.fork_no_content, fixtures.boot.spu_fork, abi.api_v12 | ✓ VERIFIED | all three registered and sorted |

Automated `verify.artifacts` reported `total: 0` because the plans declare artifacts as plain strings, not `{path, provides}` objects; each listed artifact was confirmed manually.

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| src/state.c | src/state.h | `header_io` VISIT calls `io->visitor` directly; `schway__state_field_io` returns without visiting | WIRED | state.h:147-149, state.c:70-77 |
| src/state.c | src/state.c | `schway_state_visit` walks `state_io` (header+body), not `body_io` | WIRED | state.c:432 via `visit_state_flags`→`state_io` |
| tests/gpu/gpu_tests.c (+spans/transfers/fuzz) | src/state.h | absolute visitor offsets; RECORD-only header add; reseal via `schway__state_seal` | WIRED | no stale-offset grep hits; tests pass |
| tests/core/test_state.c | src/internal.h | drain capacity `SCHWAY__PAL_MAX_PAIRS` (887) | WIRED | test_state.c:259,269,283 |
| tests/fixtures/boot_tests.c | runner/main.c | PCM oracle four little-endian bytes per pair | WIRED | fork_pcm_hash boot_tests.c:268-281 |
| include/schwaystation.h | src/state.c | `_with` route one validator + `state_size_flags` | WIRED | state.c:238-261,315-462 |
| src/state.c | src/state_diagnostic.h | matching trailing flags parameter | WIRED | declaration/definition agree |
| src/state.c | src/instance.c | `ERR_STATE_BEHAVIOUR` has status string case | WIRED | instance.c:698 |
| src/state.c | src/card.h | `cards_io` reads slot[0]/slot[4] bytes + flag bit 3 | WIRED | state.c:100-133 |
| src/state.c | src/state.h | `schway__state_block` handles all six passes | WIRED | state.h:320-348 |
| src/state.c | include/schwaystation.h | INCLUDE_CARDS sets/compares `0x80000000u` high bit | WIRED | state.c:64-66,347-350 |
| tests/core/test_state.c | include/schwaystation.h | `cards_cap` from `schway_state_size_with` | WIRED | test_state.c:113-126 |
| tests/abi/tests.cmake | tests/api/v12.c | `abi.api_version` requires names in v12 caller | WIRED | tool verified=true; `abi.api_v12` passes |
| quality.json | tests/core/test_state.c | `state.stable_bytes` prints value; bound tracks it | WIRED | registry rc=0 |
| quality.json | .github/workflows/ci.yml | hosted preflight/WASI producer authoritative | WIRED | run URLs in reasons; run 48939233734 green |
| docs/embedding.md | include/schwaystation.h | every public name documented | WIRED | `docs.api_names` passes |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `schway_state_visit` walk | field values | `state_io` over the live instance | Yes (517 fields recorded, 353 body + 22 header swept) | ✓ FLOWING |
| cards section | card bytes/fresh/generation | `inst->card.slot[0]`/`[4]` | Yes (memcmp against loaded images) | ✓ FLOWING |
| runner `--hash-state` | body bytes | `schway_save_state` buffer body | Yes (SHA-256 over `buf+24`) | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Stable body size | `build/ci/tests/schwaystation-test-state state.stable_bytes` | `state_bytes=3757758`, rc=0 | ✓ PASS |
| Visitor reproduces save | `... state.visit` | rc=0 | ✓ PASS |
| Refusal ordering | `... state.rejects` | rc=0 | ✓ PASS |
| Cards round-trip | `... state.round_trip` | rc=0 | ✓ PASS |
| No-content fork | `... state.fork_no_content` | rc=0 (0.64s) | ✓ PASS |
| SPU fork | `... schwaystation-test-boot spu_fork build/ci/fixtures` | rc=0 | ✓ PASS |
| API 12 | `build/ci/tests/schwaystation-test-api-v12` | rc=0 | ✓ PASS |
| Pinned GPU hashes | `ctest -R '^fixtures\.gpu_motion\.state\.(150|180)$'` | 2/2 passed | ✓ PASS |
| Full phase gate | `cmake --workflow --preset ci` | exit 0, 775 + 8 tests | ✓ PASS |

### Probe Execution

Not applicable — the phase declares no `probe-*.sh`; its verification is unit/integration binaries enumerated above.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| STATE-01 | 20-02 | Save/restore whole machine; restored run matches uninterrupted run | ✓ SATISFIED | `core.state.fork_no_content`, `fixtures.boot.spu_fork` pass; 30-frame frame/PCM/body equality |
| STATE-02 | 20-01, 20-03 | Fixed-size versioned header (magic/format/size/CRC) + behaviour revision; refuse truncated/corrupt/out-of-range before apply; no allocation on load | ✓ SATISFIED | header 24B format 22; exact ordering; `state.rejects`; no malloc/file/env/clock in src/state.c |
| STATE-03 | 20-03 | Carries profile + disc identity; mismatched disc → `ERR_STATE_DISC` unless override | ✓ SATISFIED | `disc_override_policy` asserts refusal, override, receiver identity preserved |
| STATE-04 | 20-04 | Cards outside ordinary state; explicit cards mode restores both 128 KB cards | ✓ SATISFIED | cards_io gated; round_trip/visit/rejects assert restore + exclusion |
| STATE-05 | 20-01, 20-03 | Public dotted visitor exposes every field; save/load/size/hash share one walk | ✓ SATISFIED | `state_io` used by SIZE/WRITE/VALIDATE/APPLY/VISIT; record sweep 517 fields; runner hash from save |
| STATE-06 | 20-04, 20-05 | Under 4,194,304 ceiling; measured size recorded in quality.json from hosted producer | ✓ SATISFIED | state.bytes 3,757,758 from green run 48939233734; cards ≤ 4 MiB asserted; registry check rc=0 |

All six requirement IDs from the plan frontmatter are accounted for. Note: `REQUIREMENTS.md` still shows STATE-06 unchecked and ROADMAP Progress "In Progress" — stale planning bookkeeping, not a code gap; the requirement's substance (hosted-produced measurement in quality.json) is present.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX`/`PLACEHOLDER`/stub markers in any phase-modified file | — | None |
| — | — | No disabled/skipped tests in requirement-linked test files | — | None |
| — | — | No circular expected-value generation; values come from independent per-frame oracles and pinned hashes | — | None |

### Decision Coverage

No trackable decisions in CONTEXT.md.

### Test Quality Audit

| Test File | Linked Req | Active | Skipped | Circular | Assertion Level | Verdict |
|-----------|-----------|--------|---------|----------|-----------------|---------|
| tests/core/test_state.c | STATE-01/02/03/04/05/06 | Yes | 0 | No | Behavioral (multi-step, byte/pixel equality) | PASS |
| tests/fixtures/boot_tests.c (spu_fork) | STATE-01 | Yes | 0 | No | Behavioral (3 oracles × 30 frames) | PASS |
| tests/api/v12.c | STATE-02/03/05 | Yes | 0 | No | Value (statuses, offsets, pointers) | PASS |

**Disabled tests on requirements:** 0 → no BLOCKER
**Circular patterns detected:** 0 → no BLOCKER
**Insufficient assertions:** 0

### Human Verification Required

N/A — infrastructure/foundation phase (a C core save-state format) with no user-facing elements. Every acceptance criterion above is proven programmatically; no behavior-unverified or insufficient-spec truth exists.

### Gaps Summary

No gaps. The phase goal is achieved in the codebase: format-22 states round-trip through save/load/save byte-identically, the public visitor reproduces the saved bytes except the zero CRC slot, refusals are ordered before any byte applies, restored forks continue identically with an empty audio ring, the options/disc/cards APIs behave as specified, and the measured size is recorded from the hosted producer. Two non-blocking observations: (1) the `size.wasm` reason cites job 150513052880 from run 48937087646, which measured 1008332 there and failed only because the bound had not yet been raised — the later green run 48939233734 confirmed the same measurement; (2) the final-head hosted run 48944922720 on 32c623e8 was still in progress at verification time, while the full local `cmake --workflow --preset ci` on that same head passed (the intervening commits were documentation/comment/static-assert only). The RECORD pass lacking a cards flags parameter (IN-04) remains a documented deferred non-blocker in 20-REVIEW-DISPOSITION.md and is outside the phase's must-haves.

---

_Verified: 2026-12-12T07:09:18Z_
_Verifier: Claude (gsd-verifier)_
