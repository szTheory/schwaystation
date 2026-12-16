---
phase: 20-deterministic-save-state-format-and-visitor
plan: 04
subsystem: state
tags: [save-state, memory-cards, visitor, size-ceiling]

requires:
  - phase: 20
    plan: 03
    provides: the size-tagged options API and INCLUDE_CARDS flag threaded through the walk

provides:
  - schway__state_block, a raw block field with no per-byte checks
  - a cards-included section after the card-protocol walk (card.slot1/2 bytes and fresh bit 3)
  - the format high bit compared exactly, so a cross-mode load returns ERR_STATE_VERSION
  - cards APPLY bumping both primary generation counters

affects: [20-05, 21]

actuals:
  tokens: 5106
  tasks: 2
  commits: 2
plan_head_before: 93e50e6f41e91176be03ea5bf9281cb67e27acd1
plan_head_after: 7a6c43e176efbdae8ae8798b99102d9644cee75b

tech-stack:
  added: []
  patterns:
    - "A raw block helper advances the cursor in VALIDATE and memcpys in WRITE/APPLY, so the body CRC is the only corruption check"
    - "The cards mode is one additive section over the same six-pass walk, gated by one flag and selected by one format high bit"

key-files:
  created: []
  modified:
    - src/state.h
    - src/state.c
    - tests/core/test_state.c

key-decisions:
  - "cards_io returns before touching the instance without INCLUDE_CARDS, so the ordinary state and visitor never see a card byte"
  - "The format word is SCHWAY__STATE_FORMAT | 0x80000000u in cards mode and is compared exactly in both directions, never masked"
  - "cards APPLY sets bit 3 with an explicit mask and bumps both generations; ordinary APPLY leaves generations with the receiver"
  - "Cards buffers come from schway_state_size_with; the ordinary state_cap is not enlarged"

patterns-established:
  - "A format variant selects a conditional section and an exact format word rather than a masked flag"
  - "A persisted card restore bumps host-visible generation counters so the next host save writes the restored image"

requirements-completed: [STATE-04]

coverage:
  - id: D1
    description: "Cards mode saves and restores both primary cards' 131,072 raw bytes and fresh bit 3, and an ordinary save excludes them; the cards state is ordinary + 262,152 bytes and at most 4,194,304, and both generation counters increase by exactly one on a cards load."
    requirement: STATE-04
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.round_trip"
        status: pass
      - kind: unit
        ref: "ctest --test-dir build/ci -R '^core\\.state\\.(round_trip|stable_bytes)$'"
        status: pass
    human_judgment: false
  - id: D2
    description: "A cards state loaded by an ordinary load and an ordinary state loaded by a cards load both return ERR_STATE_VERSION before any byte applies; a flipped card byte is refused by the body CRC; the four cards fields are visitable through schway_state_visit_with and the plain walk omits them."
    requirement: STATE-04
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.visit"
        status: pass
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.rejects"
        status: pass
      - kind: unit
        ref: "ctest --test-dir build/ci -R '^core\\.state\\.(visit|rejects|record_sweep|round_trip)$'"
        status: pass
    human_judgment: false
  - id: D3
    description: "The cards size is derived from schway_state_size_with and asserted under the 4,194,304-byte ceiling; the ordinary state bytes stay at 3,757,758."
    requirement: STATE-06
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.round_trip (cards == ordinary + 262152 and <= 4194304)"
        status: pass
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.stable_bytes (state_bytes=3757758)"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-12
status: complete
---

# Phase 20 Plan 04: Cards-Included State Mode Summary

**An explicit `SCHWAY_STATE_INCLUDE_CARDS` mode now round-trips both primary memory cards' raw bytes and fresh bits inside a 262,152-byte section, selects itself with a format high bit, and refuses a cross-mode load before any byte applies.**

## Performance

- **Duration:** 5 min
- **Completed:** 2026-12-12
- **Tasks:** 2
- **Files modified:** 3

## Accomplishments

- Added `schway__state_block` to `src/state.h`: a raw block field that memcpys in WRITE and APPLY, only advances the cursor in VALIDATE, counts in SIZE and RECORD, and hands the pointer and count to VISIT. No per-byte range check, no allocation.
- Added `cards_io` in `src/state.c`, called between `schway__card_state_io` and `schway__spu_state_io`: it serializes `card.slot1.bytes`, `card.slot1.fresh`, `card.slot2.bytes` and `card.slot2.fresh` for slots 0 and 4 only, and returns before touching the instance when the flag is absent.
- On cards APPLY it sets fresh bit 3 with an explicit mask, leaves the other flag bits with the receiver, and bumps both primary generation counters once.
- `header_io` writes `SCHWAY__STATE_FORMAT | 0x80000000u` in cards mode, and `schway__state_load_diagnostic` compares the full word exactly against the caller's flags, so either cross-mode direction returns `ERR_STATE_VERSION` before the behaviour, total or CRC checks.
- Extended `state.round_trip` with the cards fork: size delta exactly 262,152 under the 4 MiB ceiling, both 131,072-byte images and fresh bits restored, both generations bumped, ten frames of byte-equal cards saves, and an ordinary load that leaves the receiver's cards untouched.
- Added the negative controls and the cards visitor to `state.rejects` and `state.visit`, using cards-sized buffers from `schway_state_size_with` for every cards save and visit.

## Task Commits

1. **Task 1: Cards section end-to-end through save, load and generation bump** - `129cd203` (feat)
2. **Task 2: Cross-mode refusal, cards visitor and ordinary-state exclusion** - `7a6c43e1` (test)

## Files Created/Modified

- `src/state.h` - `schway__state_block` raw block helper
- `src/state.c` - `cards_io`, the format high bit, and the exact format comparison
- `tests/core/test_state.c` - cards buffers from `schway_state_size_with`, `save_with`, `check_cards_field`, `cards_negative_controls`, and the round-trip/visit/rejects extensions

## Decisions Made

- `cards_io` is a no-op without `SCHWAY_STATE_INCLUDE_CARDS`, so the ordinary bytes and the plain visitor never see a card byte.
- The format high bit is compared exactly for the selected mode and never masked; the size check sits after it, so the ordinary/cards size difference never reaches it.
- Fresh bit 3 is set with `flags = (flags & ~0x08u) | (fresh << 3)`, keeping every other flag bit with the receiver, then both generations increment.
- Cards buffers are sized from `schway_state_size_with`; the ordinary `state_cap` stays the ordinary state size.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- The test file does not include `src/card.h`, so the raw block length uses the public `SCHWAY_MEMCARD_SIZE` rather than the internal `SCHWAY__CARD_SIZE`; the value is identical (131,072).

## Next Phase Readiness

- Plan 05 can record the measured ordinary state size (`state_bytes=3757758`) in `quality.json` and document cards mode in `docs/saves.md`; the cards size stays a test assertion (ordinary + 262,152, under the 4 MiB ceiling), not a second registry key.
- The header stayed frozen at 24 bytes (format 22, behaviour 21), and the ordinary state bytes are unchanged.

---

*Phase: 20-deterministic-save-state-format-and-visitor*
*Completed: 2026-12-12*

## Self-Check: PASSED
