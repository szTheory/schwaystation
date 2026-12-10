---
phase: 19-one-retail-game-plays-locally
plan: "46"
subsystem: testing
tags: [cdrom, int4, data-end, eof, eor, readn]
requires:
  - phase: 19-45
    provides: "The cumulative trace and GPU probe that localised the retail wait to the ReadN EOF sector"
provides:
  - "Superseded: the INT4 data-end queueing this plan added was reverted by cb07a8c9; a data read raises INT1 only"
  - "Superseded: cdrom.int4_data_end no longer exists; the shipped contract is covered by cdrom.data_read_int1_only"
affects: [RETAIL-01, COMPAT-04]
actuals:
  tokens: 2653
  tasks: 1
  commits: 1
plan_head_before: c01d96227b983d084edf6919d402a03ab1bb7845
plan_head_after: 3a5bff5a7bc22df7e2424752353b649b00ea958e
runtime-model: "@preset/ivs-flash-sticky"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-46-SUMMARY.md
  modified:
    - src/cdrom_sector.c
    - tests/cdrom/model.c
    - tests/cdrom/tests.cmake
    - tests/cdrom/inventory.txt
    - docs/hardware/cdrom.md
requirements-completed: []
coverage:
  - id: P46-int4-data-end
    description: "Superseded by cb07a8c9: a data read raises INT1 only and never INT4, matching the reference control; the shipped contract is covered by cdrom.data_read_int1_only."
    requirement: RETAIL-01
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^cdrom[.](data_read_int1_only|command|readtoc|post_getid_wait)$' exit 0"
      status: pass
    human_judgment: false
  - id: P46-existing-cdrom-unchanged
    description: "The other cdrom cases that share the same binary still pass after the shipped sector interrupt change."
    requirement: COMPAT-04
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^cdrom[.](bounds|command|data_read_int1_only|delivery|post_getid_wait|profile[.]firmware|readtoc|region|sectors|timing)$' exit 0"
      status: pass
    human_judgment: false
duration: 2min
completed: 2026-12-09
status: complete
---

# Phase 19 Plan 46: CD-ROM INT4 data end Summary

> **Superseded within the phase.** The INT4 queueing this plan added was reverted by `cb07a8c9` ("a data read
> raises INT1 only, never INT4") after the reference control showed the shipped behavior was wrong. The record
> below is the plan's historical account; the coverage rows point at the test that covers the shipped contract,
> `cdrom.data_read_int1_only`. RETAIL-01's acceptance rests on the retail session, not on this plan.

**Mode 2 EOF/EOR sectors now queue INT4 (data end) behind their INT1, immediate or deferred, so a ReadN stream can leave a file's final sector instead of re-seeking it forever**

## Performance

- **Duration:** 2 min
- **Started:** 2026-12-09T17:09:18Z
- **Completed:** 2026-12-09T17:11:23Z
- **Tasks:** 1
- **Files modified:** 5

## Accomplishments

- `schway__cdrom_sector_event` now derives data end from the stored Mode 2 submode (bit 0 EOF or bit 7 EOR) and queues INT4 after the sector's INT1.
- `sector_interrupt` carries a `data_end` argument: the immediate path queues INT1 then INT4; the one-pending path still defers, and `schway__cdrom_sector_ack` queues the deferred INT1's INT4 behind it by reading the newest stored sector's submode.
- `cdrom.int4_data_end` covers an EOF/EOR sector (INT1 then INT4), a non-EOF/EOR control (INT1 only), and a deferral case where a queued INT3 holds the sector INT1.
- `docs/hardware/cdrom.md` documents the data-end contract and cites the preparation sections and SCM.02/SCM.03.

## TDD Evidence

- **Red:** `LC_ALL=C sort -c tests/cdrom/inventory.txt && cmake --preset ci && cmake --build --preset ci --target schwaystation-test-cdrom && ctest --test-dir build/ci -R '^cdrom[.]int4_data_end$' --output-on-failure` — exit 8. The new test failed at model.c:509 and model.c:536 (`hint_status & 7u == 4u failed: 0 != 4`), confirming no INT4 was queued.
- **Green:** the plan's exact `<automated>` command — exit 0. `cdrom.command`, `cdrom.int4_data_end`, `cdrom.post_getid_wait` and `cdrom.readtoc` all passed.
- **Regression sweep:** all ten cases sharing `schwaystation-test-cdrom` passed (exit 0), so existing cdrom behavior is unchanged.

## Task Commits

1. **Task 1: Queue INT4 data-end on an EOF/EOR sector and regress it** - `3a5bff5a` (feat)

**Plan metadata:** pending (SUMMARY only; the orchestrator updates STATE/ROADMAP per the plan output contract)

## Files Created/Modified

- `src/cdrom_sector.c` - `sector_data_end` helper, `sector_interrupt(data_end)`, INT4 queueing in the immediate and deferred paths
- `tests/cdrom/model.c` - `test_int4_data_end` and the `submode` field on the test disc
- `tests/cdrom/tests.cmake` - `cdrom.int4_data_end` selector
- `tests/cdrom/inventory.txt` - sorted selector entry
- `docs/hardware/cdrom.md` - ReadN/ReadS row and the data-end delivery paragraph

## Decisions Made

- Detected data end from the stored sector's submode (Mode 2, data bit 3, then EOF bit 0 or EOR bit 7) rather than adding controller state, keeping the change inside `src/cdrom_sector.c` and the state format unchanged.
- The deferred path reads the newest stored sector's submode when the pending INT1 is pushed; the one-pending model already collapses intervening sector events, so the newest sector is the deferred INT1's sector.
- Mode 1 data and audio CDDA sectors never qualify: the predicate requires a Mode 2 sector whose stored size is not the raw 2352-byte seek/CDDA slot.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- The core now supplies the missing INT4 input. The orchestrator re-runs the local retail acceptance: the `ReadN` stream should advance past the file's EOF sector instead of retrying the same LBA.
- RETAIL-01 acceptance and COMPAT-04 remain unclaimed by this plan; 19-07 stays gated.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-09*

## Self-Check: PASSED
