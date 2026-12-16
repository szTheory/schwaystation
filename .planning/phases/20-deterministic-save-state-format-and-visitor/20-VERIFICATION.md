---
phase: 20-deterministic-save-state-format-and-visitor
verified: 2026-12-16T23:10:00Z
status: passed
score: 24/24 must-haves verified
covered_files: [".planning/phases/20-deterministic-save-state-format-and-visitor/20-01-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-01-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-02-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-02-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-03-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-03-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-04-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-04-SUMMARY.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-05-PLAN.md", ".planning/phases/20-deterministic-save-state-format-and-visitor/20-05-SUMMARY.md", "docs/cheats.md", "docs/embedding.md", "docs/runner.md", "docs/saves.md", "include/schwaystation.h", "libretro/libretro.c", "quality.json", "runner/main.c", "src/instance.c", "src/internal.h", "src/state.c", "src/state.h", "src/state_diagnostic.h", "tests/abi/inventory.txt", "tests/abi/tests.cmake", "tests/api/v11.c", "tests/api/v12.c", "tests/core/inventory.txt", "tests/core/test_run.c", "tests/core/test_state.c", "tests/core/tests.cmake", "tests/fixtures/boot_tests.c", "tests/fixtures/inventory.txt", "tests/fixtures/tests.cmake", "tests/fuzz/memcard.c", "tests/gpu/gpu_tests.c", "tests/gpu/spans.c", "tests/gpu/transfers.c", "tests/header/header.c", "tests/header/header.cpp"]
covered_digest: "v4:sha256:6e06ef8b8859ec8bbcd295a91c3262ba3e447c37d36afaf64f81f0c42fbcbba5"
behavior_unverified: 0
overrides_applied: 0
re_verification:
  previous_status: passed
  previous_score: 24/24
  gaps_closed: []
  gaps_remaining: []
  regressions: []
---

# Phase 20: Deterministic Save State Format and Visitor Verification Report

**Phase Goal:** A player or host can save the whole machine to a fixed-size, validated byte buffer and restore it so the run continues exactly as an uninterrupted run, with memory cards outside the ordinary state.
**Verified:** 2026-12-16T23:10:00Z
**Status:** passed
**Re-verification:** Yes — report refresh after later phases touched covered inputs (not a gap-closure round; no gaps were open)

## Goal Achievement

### Why this report was regenerated

The prior report was stamped 2026-12-12T07:09:18Z with digest `b40f205b…`. Covered inputs changed afterwards: `runner/main.c` (phases 21-23 movies/session), `libretro/libretro.c` (phase 21), `docs/runner.md`, `docs/saves.md`, `docs/embedding.md`, `quality.json`, and `.github/workflows/ci.yml`. Every truth was re-checked against the current tree; the phase-critical lines survived the later edits, and the fresh digest above covers the current inputs.

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | 24-byte header (magic 0-7, format 8-11, behaviour 12-15, total 16-19, body CRC 20-23); save/load/save byte-identical | ✓ VERIFIED | `SCHWAY__STATE_HEADER_SIZE 24u` (src/state.h:24); `SCHWAY__STATE_FORMAT 22u` (src/internal.h:26); `H_FORMAT 8/H_BEHAVIOUR 12/H_TOTAL 16/H_BODY_CRC 20` (src/state.c:24-27); local producer `state.stable_bytes` rc=0 prints `state_bytes=3757758`; round-trip equality asserted (test_state.c `state.round_trip` rc=0) |
| 2 | Visitor emits header fields then body in WRITE order; reproduces saved bytes except zero CRC slot | ✓ VERIFIED | `header_io` explicit VISIT branch src/state.c:70-77; `schway__state_field_io` returns without visiting in VISIT (src/state.h:144-146); `state.visit` rc=0 asserts names[0..4], `c.n==n`, `stream[0..20)==good[0..20)`, `stream[24..n)==good[24..n)`, `stream[20..24)==0`, static name-pointer stability (test_state.c:1379-1435) |
| 3 | Format-21/older refused with `ERR_STATE_VERSION` before body; body corruption → `ERR_STATE_CRC` | ✓ VERIFIED | Load order in `schway__state_load_diagnostic` src/state.c:341-390: magic→min size→format→behaviour→total→CRC→disc→VALIDATE→APPLY; `state.rejects` rc=0 |
| 4 | Behaviour mismatch → `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR` (15) before body | ✓ VERIFIED | src/state.c:352-354 (checked before `state_size_flags`/any body read); `SCHWAY__BEHAVIOUR_REVISION 21u` src/internal.h:25; `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR 15u` include/schwaystation.h:32; `state.rejects` rc=0 |
| 5 | Visitor-derived test cursors absolute; no hardcoded CRC at offset 16 | ✓ VERIFIED | `grep -rnE 'candidate \+ 16u\|SCHWAY__STATE_HEADER_SIZE \+ field\.offset' tests` → no matches; GPU/fuzz corruption tests reseal via `schway__state_seal` (gpu_tests.c:114, spans.c:105, transfers.c:130, memcard.c:191); test uses named `H_BODY_CRC 20u` (test_state.c:22,312,973) |
| 6 | Public version probe reports state_format 22, behaviour_revision 21 | ✓ VERIFIED | src/instance.c:390-391; test_state.c:2608-2609 asserts 22/21; `abi.api_v12` rc=0 |
| 7 | No-content restored instance continues identically (frame/PCM/body) 30 frames; empty rings | ✓ VERIFIED (behavioral) | `core.state.fork_no_content` rc=0 (3.05s in full suite); test_state.c:1672-1740 compares frame hash, PCM hash, pairs and body bytes per frame; asserts audio_count 0 and dropped 0 |
| 8 | spu_tone fixture restored instance continues identically 30 frames; tone started; empty rings | ✓ VERIFIED (behavioral) | `fixtures.boot.spu_fork` rc=0 (4.28s); boot_tests.c:1425-1492, 30 frames × three oracles |
| 9 | Four existing state functions unchanged; four `_with` validate size tag/reserved words/allowed flags before instance | ✓ VERIFIED | src/state.c:236-255 `state_options`; `schway_save_state`/`load`/`visit`/`size` delegate with 0u; `abi.api_v11`/`abi.api_v12` pass; `abi.header.c17`/`cxx17` pass in CI log |
| 10 | NULL options convention (size→0; save/load/visit→default flags); unknown flag → `ERR_ARGUMENT` | ✓ VERIFIED | src/state.c:236-255,319-328,403-413,436-460; `abi.api_v12` rc=0 |
| 11 | `LOAD_IGNORE_DISC` skips both disc checks; receiver keeps identity; never adopts saved | ✓ VERIFIED (behavioral) | src/state.c:362-365,384-386; `disc_override_policy` (test_state.c:1780-1830) exercised inside `state.rejects` rc=0 |
| 12 | API 12 compiles C17/C++17 fatal warnings; v12 touches every new name | ✓ VERIFIED | CI log: `abi.header.c17`, `abi.header.cxx17`, `abi.api_v12`, `docs.api_names` all Passed; `SCHWAY_API_VERSION 12` include/schwaystation.h:14 |
| 13 | `schway_status_string` names new status; embedding guide documents it | ✓ VERIFIED | src/instance.c:666,698-699 (case at 699); docs/embedding.md:773; v12 test rc=0 |
| 14 | Ordinary state excludes cards; cards state = ordinary + 262,152 and ≤ 4,194,304 | ✓ VERIFIED | `cards_io` no-op without flag src/state.c:112-114; `CHECK_EQ_U64(cards, ordinary + 262152u)` test_state.c:662; `state.round_trip` rc=0 |
| 15 | Cards buffers/visitor sized from `schway_state_size_with`; ordinary buffers not enlarged | ✓ VERIFIED | test_state.c:114 `cards_cap = schway_state_size_with`, 117 `cards_cap > state_cap`, five cards buffers 123-127; `state.round_trip`/`state.visit` rc=0 |
| 16 | Cards save/load restores both primary cards' 131,072 bytes and fresh bit | ✓ VERIFIED (behavioral) | src/state.c:110-131; round_trip memcmp both images and fresh bits; rc=0 |
| 17 | Cards APPLY bumps both generations; ordinary APPLY leaves them | ✓ VERIFIED (behavioral) | src/state.c:126-129; round_trip asserts gen+1 and ordinary load leaves receiver cards/gens; rc=0 |
| 18 | Cross-mode loads → `ERR_STATE_VERSION` before apply; format high bit compared not masked | ✓ VERIFIED | src/state.c:63-64,347-350 exact compare; `cards_negative_controls` both directions (test_state.c:1327-1375) inside `state.rejects` rc=0 |
| 19 | Cards visitor exposes four dotted fields; plain visit exposes none; card-only edit doesn't change ordinary bytes; corrupted card byte → CRC | ✓ VERIFIED | test_state.c:1438-1510 cards visitor and exclusion; CRC refusal; `state.visit`/`state.rejects` rc=0 |
| 20 | quality.json state.bytes floor=ceiling=3,757,758 with dated reason and hosted run URL | ✓ VERIFIED | quality.json:10 `{"floor":3757758,"ceiling":3757758}`; reason at quality.json:54 cites run 48939233734 job 150520040036; local producer prints the same value; `cmake -DQUALITY=quality.json -DMETRIC=state.bytes -DMEASURED=3757758 -P tests/cmake/quality.cmake` rc=0 |
| 21 | quality.json size.wasm is a hosted-producer measurement with dated reason and URL (phase head: 1,008,332) | ✓ VERIFIED (superseded, intent intact) | Phase-20 measurement 1008332 remains recorded (quality.json:53, run 48937087646 job 150513052880). Later phases legitimately re-ratcheted the bound (now floor 1055000 / ceiling 1077000, quality.json:7) with dated producer reasons and URLs at quality.json:56-63. Not a phase-20 regression; the bound still tracks hosted producers rather than arithmetic |
| 22 | Guides document 24-byte header, visitor contract, options API, cards policy; runner/cheats say 24-byte | ✓ VERIFIED | docs/embedding.md:584-591,674-711,749,773; docs/runner.md:688-690; docs/saves.md:29-45; docs/cheats.md; CI log `docs.api_names` and `docs.budgets` Passed |
| 23 | DEC.62/DEC.67 dated STATE-04 amendments; preparation note names explicit cards mode | ✓ VERIFIED | DECISIONS.md:126,131 "Amendment 2026-12-11 … explicit `SCHWAY_STATE_INCLUDE_CARDS`"; PSX-PERIPHERALS-AND-SAVES.md:197 "explicit cards mode (`SCHWAY_STATE_INCLUDE_CARDS`, STATE-04, Phase 20)" |
| 24 | Pinned gpu_motion hashes unchanged; full `cmake --workflow --preset ci` green on final head | ✓ VERIFIED | CI log `/tmp/regression-ci.log` (produced at 6f8d62eb, ancestor of current HEAD 539b20cb whose only diff is planning docs): `100% tests passed out of 794` and `100% tests passed out of 8`, exit 0; `fixtures.gpu_motion.state.150` and `.180` both Passed |

**Score:** 24/24 truths verified (0 present, behavior-unverified)

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `src/internal.h` | format 22, behaviour 21 | ✓ VERIFIED | lines 25-26 |
| `src/state.h` | header size 24, options size first with assertions, raw block helper, `io.flags` | ✓ VERIFIED | lines 24,29-33,318-340 |
| `src/state.c` | header VISIT/record, ordering checks, options validator, cards section | ✓ VERIFIED | 1-460 |
| `src/state_diagnostic.h` | trailing flags parameter | ✓ VERIFIED | declaration matches definition |
| `src/instance.c` | version probe 22/21, behaviour status string/case | ✓ VERIFIED | 390-391, 666, 699 |
| `include/schwaystation.h` | API 12, status 15, options struct, two flags, four `_with` | ✓ VERIFIED | 14,32,347-355 and prototypes |
| `runner/main.c` | header size 24, body-only hash | ✓ VERIFIED | 28,145 (4 MiB cap), 1838-1871 (`STATE_HEADER_SIZE 24u`, hash over `buf + STATE_HEADER_SIZE`) |
| `libretro/libretro.c` | diagnostic load passes flags | ✓ VERIFIED | 2513-2514 `schway__state_load_diagnostic(..., 0u)` with envelope check |
| `tests/core/test_state.c` | fork, visit, rejects, round-trip, cards | ✓ VERIFIED | 2767 lines; substantive assertions; rc=0 |
| `tests/fixtures/boot_tests.c` | spu_fork | ✓ VERIFIED | 1425-1492; rc=0 |
| `tests/api/v12.c` | frozen API-12 caller | ✓ VERIFIED | 203 lines; rc=0 |
| `quality.json` | state.bytes exact bound + hosted reasons | ✓ VERIFIED | valid JSON; metric check rc=0 |
| docs (embedding/runner/cheats/saves) | shipped contract | ✓ VERIFIED | greps + docs gates |
| inventory/CMake registrations | core.state.fork_no_content, fixtures.boot.spu_fork, abi.api_v12 | ✓ VERIFIED | all three registered and sorted |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| src/state.c | src/state.h | `header_io` VISIT calls `io->visitor` directly; `schway__state_field_io` returns without visiting in VISIT | WIRED | state.h:144-146, state.c:70-77 |
| src/state.c | src/state.c | `schway_state_visit` walks `state_io` (header+body), not `body_io` | WIRED | state.c:193-197, 415-429 |
| tests/gpu/gpu_tests.c (+spans/transfers/fuzz) | src/state.h | absolute visitor offsets; RECORD-only header add; reseal via `schway__state_seal` | WIRED | no stale-offset grep hits; tests pass |
| tests/core/test_state.c | src/internal.h | drain capacity `SCHWAY__PAL_MAX_PAIRS` (887) | WIRED | test_state.c:1674-1690 |
| tests/fixtures/boot_tests.c | runner/main.c | PCM oracle four little-endian bytes per pair | WIRED | spu_fork rc=0 |
| include/schwaystation.h | src/state.c | `_with` route one validator + `state_size_flags` | WIRED | state.c:236-255,319-460 |
| src/state.c | src/state_diagnostic.h | matching trailing flags parameter | WIRED | declaration/definition agree |
| src/state.c | src/instance.c | `ERR_STATE_BEHAVIOUR` has status string case | WIRED | instance.c:699 |
| src/state.c | src/card.h | `cards_io` reads slot[0]/slot[4] bytes + flag bit 3 | WIRED | state.c:110-131 |
| src/state.c | src/state.h | `schway__state_block` handles SIZE/WRITE/VALIDATE/APPLY/RECORD/VISIT | WIRED | state.h:318-340 |
| src/state.c | include/schwaystation.h | INCLUDE_CARDS sets/compares `0x80000000u` high bit | WIRED | state.c:63-64,347-350 |
| tests/core/test_state.c | include/schwaystation.h | `cards_cap` from `schway_state_size_with` | WIRED | test_state.c:113-126 |
| tests/abi/tests.cmake | tests/api/v12.c | `abi.api_version` requires names in v12 caller | WIRED | `abi.api_v12` passes |
| quality.json | tests/core/test_state.c | `state.stable_bytes` prints value; bound tracks it | WIRED | metric check rc=0 |
| quality.json | .github/workflows/ci.yml | hosted producer authoritative | WIRED | dated run URLs in reasons |
| docs/embedding.md | include/schwaystation.h | every public name documented | WIRED | `docs.api_names` passes |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `schway_state_visit` walk | field values | `state_io` over the live instance | Yes (visit test compares every emitted byte against the saved buffer) | ✓ FLOWING |
| cards section | card bytes/fresh/generation | `inst->card.slot[0]`/`[4]` | Yes (memcmp against loaded images; generations asserted) | ✓ FLOWING |
| runner `--hash-state` | body bytes | `schway_save_state` buffer body | Yes (SHA-256 over `buf + STATE_HEADER_SIZE`, runner/main.c:1871) | ✓ FLOWING |

### Behavioral Spot-Checks

Results at current HEAD (build/ci artifacts):

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Stable body size | `build/ci/tests/schwaystation-test-state state.stable_bytes` | `state_bytes=3757758`, rc=0 | ✓ PASS |
| Visitor reproduces save | `build/ci/tests/schwaystation-test-state state.visit` | rc=0 | ✓ PASS |
| Refusal ordering + disc override + cards negatives | `build/ci/tests/schwaystation-test-state state.rejects` | rc=0 | ✓ PASS |
| Cards round-trip | `build/ci/tests/schwaystation-test-state state.round_trip` | rc=0 | ✓ PASS |
| No-content fork | `build/ci/tests/schwaystation-test-state state.fork_no_content` | rc=0 | ✓ PASS |
| SPU fork | `build/ci/tests/schwaystation-test-boot spu_fork build/ci/fixtures` | rc=0 | ✓ PASS |
| API 12 | `build/ci/tests/schwaystation-test-api-v12` | rc=0 | ✓ PASS |
| state.bytes bound | `cmake -DQUALITY=quality.json -DMETRIC=state.bytes -DMEASURED=3757758 -P tests/cmake/quality.cmake` | `within configured bounds`, rc=0 | ✓ PASS |
| Pinned GPU hashes | `fixtures.gpu_motion.state.150`, `.180` in `cmake --workflow --preset ci` | both Passed | ✓ PASS |
| Full phase gate | `cmake --workflow --preset ci` | exit 0, 794/794 + 8/8 tests | ✓ PASS |

### Probe Execution

Not applicable — the phase declares no `probe-*.sh`; its verification is unit/integration binaries enumerated above.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| STATE-01 | 20-02 | Save/restore whole machine; restored run matches uninterrupted run | ✓ SATISFIED | `core.state.fork_no_content`, `fixtures.boot.spu_fork` pass; 30-frame frame/PCM/body equality |
| STATE-02 | 20-01, 20-03 | Fixed-size versioned header + behaviour revision; refuse truncated/corrupt/out-of-range before apply; no allocation on load | ✓ SATISFIED | header 24B format 22; exact ordering; `state.rejects`; `load_no_alloc` passes |
| STATE-03 | 20-03 | Carries profile + disc identity; mismatched disc → `ERR_STATE_DISC` unless override | ✓ SATISFIED | `disc_override_policy` inside `state.rejects` asserts refusal, override, receiver identity preserved |
| STATE-04 | 20-04 | Cards outside ordinary state; explicit cards mode restores both 128 KB cards | ✓ SATISFIED | cards_io gated; round_trip/visit/rejects assert restore + exclusion |
| STATE-05 | 20-01, 20-03 | Public dotted visitor exposes every field; save/load/size/hash share one walk | ✓ SATISFIED | `state_io` used by SIZE/WRITE/VALIDATE/APPLY/VISIT; runner hash from save |
| STATE-06 | 20-04, 20-05 | Under 4,194,304 ceiling; measured size recorded in quality.json from hosted producer | ✓ SATISFIED | state.bytes 3,757,758 exact; cards ≤ 4 MiB asserted; metric check rc=0 |

All six requirement IDs from the plan frontmatter are accounted for, none orphaned. `REQUIREMENTS.md` now shows STATE-01..STATE-06 checked and the traceability table marks all six Complete (the stale bookkeeping noted in the prior report has since been corrected).

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| — | — | No `TBD`/`FIXME`/`XXX` markers in any phase-modified or phase-covered source/test file | — | None |
| — | — | No disabled/skipped tests in requirement-linked test files | — | None |
| — | — | No `return null` / placeholder / "not yet implemented" in the state path | — | None |

### Test Quality Audit

| Test File | Linked Req | Active | Skipped | Circular | Assertion Level | Verdict |
|-----------|-----------|--------|---------|----------|-----------------|---------|
| tests/core/test_state.c | STATE-01/02/03/04/05/06 | Yes | 0 | No | Behavioral (byte/pixel/PCM equality, generations) | PASS |
| tests/fixtures/boot_tests.c (spu_fork) | STATE-01 | Yes | 0 | No | Behavioral (3 oracles × 30 frames) | PASS |
| tests/api/v12.c | STATE-02/03/05 | Yes | 0 | No | Value (statuses, offsets, pointers) | PASS |

**Disabled tests on requirements:** 0 → no BLOCKER
**Circular patterns detected:** 0 → no BLOCKER
**Insufficient assertions:** 0

### Human Verification Required

N/A — infrastructure/foundation phase (a C core save-state format) with no user-facing elements. Every acceptance criterion above is proven programmatically; no behavior-unverified or insufficient-spec truth exists. Owner UAT is zero by project rule 6.

### Gaps Summary

No gaps. The phase goal is achieved in the current codebase: format-22 states round-trip through save/load/save byte-identically, the public visitor reproduces the saved bytes except the zero CRC slot, refusals are ordered before any byte applies, restored forks continue identically with an empty audio ring, the options/disc/cards APIs behave as specified, and the measured state size is recorded from the hosted producer.

Changes since the prior report touch covered inputs but not phase behavior: later phases extended `runner/main.c` (movies/session) and `libretro/libretro.c` while preserving the 24-byte header, body-only hash and flags-0 diagnostic load; `quality.json` re-ratcheted `size.wasm` for the larger runner (with dated hosted reasons), while `state.bytes` remains exactly 3,757,758 and matches the current local producer. The reviewer-dispositioned IN-04 item (RECORD pass lacking a cards flags parameter) remains a documented non-blocker outside the phase must-haves.

---

_Verified: 2026-12-16T23:10:00Z_
_Verifier: Claude (gsd-verifier)_
