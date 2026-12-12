---
phase: 20-deterministic-save-state-format-and-visitor
reviewed: 2026-12-12T00:00:00Z
depth: standard
files_reviewed: 30
files_reviewed_list:
  - src/state.c
  - src/state.h
  - src/state_diagnostic.h
  - src/internal.h
  - src/instance.c
  - include/schwaystation.h
  - runner/main.c
  - libretro/libretro.c
  - tests/core/test_state.c
  - tests/core/test_run.c
  - tests/core/tests.cmake
  - tests/core/inventory.txt
  - tests/fixtures/boot_tests.c
  - tests/fixtures/tests.cmake
  - tests/fixtures/inventory.txt
  - tests/api/v11.c
  - tests/api/v12.c
  - tests/abi/tests.cmake
  - tests/abi/inventory.txt
  - tests/gpu/gpu_tests.c
  - tests/gpu/spans.c
  - tests/gpu/transfers.c
  - tests/fuzz/memcard.c
  - tests/header/header.c
  - tests/header/header.cpp
  - docs/embedding.md
  - docs/saves.md
  - docs/runner.md
  - docs/cheats.md
  - quality.json
findings:
  critical: 0
  warning: 2
  info: 4
  total: 6
  necessity: 0
status: findings
---

# Phase 20: Code Review Report

**Reviewed:** 2026-12-12
**Depth:** standard
**Files Reviewed:** 30
**Status:** findings

## Summary

I read every changed file and traced the new six-pass state walk end to end: the 24-byte header
(magic 0-7, format 8-11, behaviour 12-15, total 16-19, body CRC 20-23), the header VISIT branch, the
`ERR_STATE_BEHAVIOUR` ordering, the size-tagged options validator and four `_with` entries, the disc
override, the cards section, and every offset/constant ripple (runner, libretro, gpu/fuzz tests, API v12,
header pins, docs, quality.json).

The core mechanics are correct and I could not prove a defect in any of the named risk classes:

- Save and visit stay byte-symmetric: `state.visit` proves `c.n == n` with the header reproduced except the
  zero CRC slot, and the cards walk reproduces the cards save the same way; both cases pass locally.
- Load ordering is magic -> header size -> format -> behaviour -> total -> body CRC -> disc pre-check ->
  VALIDATE -> disc mismatch -> APPLY, so a behaviour/format mismatch is reported before the body CRC is
  computed, and VALIDATE writes no instance field (APPLY cannot change anything a refusal was supposed to
  preserve).
- `state_options` validates size, both reserved words and a per-call allowed mask before any instance access;
  `LOAD_IGNORE_DISC` is accepted only by `schway_load_state_with`, and both disc refusals are skipped while
  APPLY never adopts the saved identity.
- `cards_io` is a true no-op without `SCHWAY_STATE_INCLUDE_CARDS`, serializes slots 0/4 only, uses the format
  high bit compared exactly in both directions, and bumps both generations only on APPLY.
- `schway_state_size`/`schway_save_state` and every `_with` pair share `state_size_flags` with identical flags,
  so their sizes cannot diverge. Header VISIT locals are `uint32_t`, so the big-endian lane is correct.
- No allocation occurs on any state path (cards use stack pointers/raw blocks).
- Every stale offset is gone: `H_TOTAL` 16, `H_BODY_CRC` 20, runner `STATE_HEADER_SIZE` 24, absolute
  visitor/record offsets in gpu/fuzz tests, `schway__state_seal` replaces hardcoded `+16u` CRC writes.

The findings below are documentation-contract and forward-compatibility defects, not runtime corruption. I
ran `core.state.fork_no_content`, `state.visit`, `state.record_sweep`, `state.stable_bytes` (3757758) and
`abi.api_v12` against the built tree; all exited 0, the fork case in 0.66 s. `quality.json`'s `state.bytes`
and `size.wasm` bounds match the recorded hosted measurements. No necessity findings: nothing in the changed
code guards a state that cannot occur in this stack.

## Warnings

### WR-01: Cards mode makes unconditional "loads never touch card data/generations" prose false

**File:** `docs/embedding.md:587`, `docs/embedding.md:693-694`, `docs/embedding.md:699`
**Category:** documentation
**Issue:** Three statements still describe every state load as leaving card bytes and generation counters with
the receiver, and say only a completed guest write changes a generation. The new
`SCHWAY_STATE_INCLUDE_CARDS` mode contradicts all three:

- line 587: "Loading a state therefore never rewinds persistent card data, including after a completed write."
- lines 693-694: "card bytes and generation counters stay with the receiving instance across state loads."
- line 699: "Loading restores card protocol progress, not the card image or its generation: those remain with
  the receiving instance, and only a newly completed valid write changes them."

`src/state.c:108-129` (`cards_io`) restores both primary images and bumps both generations on APPLY, and the
options paragraph earlier in the same file (lines 676-684) says so. `docs/saves.md` was qualified with
"ordinary"; this guide was not. A library consumer reading only these sentences can build a rewind/run-ahead
path with `INCLUDE_CARDS` and silently roll back real memory-card data — exactly the rollback hazard the docs
warn about elsewhere.
**Fix:** Qualify each sentence with "ordinary states" and state the cards-mode exception, e.g. "An ordinary
state load never rewinds card data; a `SCHWAY_STATE_INCLUDE_CARDS` load restores both primary images and bumps
both generations."

### WR-02: `SCHWAY__STATE_OPTIONS_SIZE_FIRST` is pinned to the current sizeof, so a future append would reject released callers

**File:** `src/state.h:28-30`, used as the minimum at `src/state.c:241-242`
**Category:** robustness / forward compatibility
**Issue:** `_Static_assert(sizeof(struct schway_state_options) == SCHWAY__STATE_OPTIONS_SIZE_FIRST)` forces the
minimum accepted size tag to equal the struct's current size (16). When a field is appended (this is a public,
kept-forever ABI struct), the assert fails; the obvious fix is to raise the constant, which makes
`state_options`' `schway__instance_check_size(options, first, ...)` reject a released 16-byte caller as
`ERR_STRUCT_SIZE`. That violates the append-only promise in `docs/embedding.md:759` ("a program built against
an earlier header runs unchanged"). The project's already-grown structs avoid this by keeping `*_SIZE_FIRST` a
literal (e.g. `SCHWAY__PROFILE_SIZE_FIRST 8u`, `internal.h:377`). This is latent today but the assert actively
enforces the wrong invariant.
**Fix:** Keep `SCHWAY__STATE_OPTIONS_SIZE_FIRST` at 16 as the released minimum and drop the equality assert (or
assert a separate `SCHWAY__STATE_OPTIONS_SIZE_CURRENT`). Pass the literal minimum as `first` and
`sizeof *options` as `ours`.

## Info

### IN-01: API v12 test comment contradicts the documented and asserted size semantics

**File:** `tests/api/v12.c:95`
**Issue:** `/* NULL options mean default flags for size, save, load and visit. */` is followed by
`CHECK_EQ_U64(schway_state_size_with(inst, NULL), 0u);`. The code and `docs/embedding.md:672-674` deliberately
return 0 for `schway_state_size_with` on NULL options; only save/load/visit treat NULL as defaults. Future
readers may "correct" the size function to match the comment.
**Fix:** Reword to "NULL options mean default flags for save, load and visit; `schway_state_size_with` returns 0
for NULL options".

### IN-02: State layout comment omits the new cards section

**File:** `src/state.c:3-16`
**Issue:** The file-header layout comment enumerates the body ("... card protocol, including staged write
payloads, SPU, CD-ROM and MDEC machine state") but does not mention the conditional cards section added in this
phase (`card.slot1/2.bytes` and `.fresh` after `schway__card_state_io`). The comment is the layout contract a
future maintainer reads first.
**Fix:** Add one line naming the optional cards section after the card-protocol walk and before SPU.

### IN-03: API v12 history bullet lists only the status, not the options API

**File:** `docs/embedding.md:764-765`
**Issue:** "version 12 appends `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR`." omits the other public additions this
phase froze in v12: `struct schway_state_options`, `SCHWAY_STATE_INCLUDE_CARDS`,
`SCHWAY_STATE_LOAD_IGNORE_DISC`, and the four `_with` functions. The API history is otherwise exhaustive per
version, so this entry understates v12.
**Fix:** Name the options struct, flags and four `_with` entries alongside the status.

### IN-04: RECORD cannot describe the cards layout, unlike the other passes

**File:** `src/state.c:263-276` (no options/flags parameter), `src/state.c:221-229`
**Issue:** `schway__state_record` takes no options and always walks with flags 0, so the four cards fields are
invisible to the RECORD pass even though SIZE/WRITE/VALIDATE/APPLY/VISIT can be driven with
`SCHWAY_STATE_INCLUDE_CARDS`. The phase context claimed the six passes stay symmetric; RECORD is the exception,
so a future record-based cards test would silently pass without ever seeing the fields.
**Fix:** Either add a flags/options parameter to the internal record hook so cards fields can be recorded, or
document expressly that RECORD is ordinary-layout only.

---

_Reviewed: 2026-12-12_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
