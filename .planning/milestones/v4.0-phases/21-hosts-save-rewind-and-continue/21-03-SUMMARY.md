---
phase: 21-hosts-save-rewind-and-continue
plan: 03
subsystem: testing
tags: [save-state, allocation, libretro, embedding, ctest]

requires:
  - phase: 20-deterministic-save-state-format-and-visitor
    provides: validated load that checks every header and body field before apply
  - phase: 21-hosts-save-rewind-and-continue
    provides: registered core.state.load_no_alloc and libretro.state.no_alloc names and inventories
provides:
  - core.state.load_no_alloc proving a valid load and every rejection class leave the counting allocator unchanged
  - libretro.state.no_alloc proving retro_unserialize allocates nothing on the valid and refused paths
  - test-only module allocation counters under SCHWAYSTATION_LIBRETRO_TESTING exported through SCHWAYSTATION_TEST_EXPORT
  - docs/embedding.md no-allocation load contract
affects: [21-04, 21-05, 22]

actuals:
  tokens: 3468
  tasks: 2
  commits: 2
  plan_head_before: 2bc8fa203e7e90294faeeb8cef3e5fe031a87c98
  plan_head_after: e2822a39a57a77b5682bc8df79b4673a50db352e

tech-stack:
  added: []
  patterns:
    - Snapshot the counting allocator and require the four fields unchanged around each load
    - Test-only module counters are reset immediately before the operation and read after it
    - The production-module export check fails if a testing symbol leaks

key-files:
  created: []
  modified:
    - tests/core/test_state.c
    - libretro/libretro.c
    - tests/libretro/host.c
    - docs/embedding.md

key-decisions:
  - "The core test creates only the receiving instance from alloc_config, so allocations from the source setup never pollute the snapshot."
  - "The module counters live in the existing SCHWAYSTATION_LIBRETRO_TESTING block, incremented in lr_alloc and lr_free and exported with SCHWAYSTATION_TEST_EXPORT."
  - "The state-no-alloc host mode resolves the cards-test-module symbols, so it runs against the card-test build while the deterministic mode keeps checking the production module."

patterns-established:
  - "Allocation proof: snapshot the available counting allocator, run the load, require no change on the valid path and on each rejection class."

requirements-completed: [SERIAL-02]

coverage:
  - id: A1
    description: "core.state.load_no_alloc proves a valid load and the magic, format, behaviour, total, short-input, CRC and other-region rejections leave allocs, frees and byte totals unchanged"
    requirement: SERIAL-02
    verification:
      - kind: unit
        ref: "tests/core/test_state.c#test_load_no_alloc; ctest -R '^core\\.state\\.load_no_alloc$'"
        status: pass
    human_judgment: false
  - id: A2
    description: "libretro.state.no_alloc resets test-only module counters around retro_unserialize and requires zero allocations for a valid and a checksum-rejected envelope"
    requirement: SERIAL-02
    verification:
      - kind: integration
        ref: "tests/libretro/host.c#test_state_no_alloc; ctest -R '^libretro\\.state\\.no_alloc$'"
        status: pass
    human_judgment: false
  - id: A3
    description: "The allocation counters exist only under SCHWAYSTATION_LIBRETRO_TESTING; the production module exports neither symbol and the host export check covers both"
    requirement: SERIAL-02
    verification:
      - kind: other
        ref: "nm -gU build/ci/libretro/schwaystation_libretro.dylib | ! grep schway__libretro_test_alloc; ctest -R '^libretro\\.state\\.deterministic$'"
        status: pass
    human_judgment: false
  - id: A4
    description: "docs/embedding.md states the load paths validate before applying and allocate nothing on either path"
    requirement: SERIAL-02
    verification:
      - kind: other
        ref: "grep -n 'allocates nothing' docs/embedding.md; ctest -R '^docs\\.(api_names|budgets)$'"
        status: pass
    human_judgment: false

duration: 13min
completed: 2026-12-14
status: complete
---

# Phase 21 Plan 03: No-allocating validated load Summary

**Both the library and the libretro module prove that a valid load and a refused load allocate nothing, with test-only counters and a documented contract.**

## Performance

- **Duration:** 13 min
- **Completed:** 2026-12-14
- **Tasks:** 2
- **Files modified:** 4

## Accomplishments

- Added `core.state.load_no_alloc`: a receiving instance is created from `alloc_config`, its counters snapshotted after setup, and a valid load plus the magic, format, behaviour, total-size, one-byte-short, body-CRC and resealed-other-region rejections each leave allocs, frees, alloc bytes and free bytes unchanged.
- Added test-only `schway__libretro_test_alloc_reset` and `schway__libretro_test_alloc_counts` exports under `SCHWAYSTATION_LIBRETRO_TESTING`, incremented in `lr_alloc` and `lr_free`; the production dylib exports neither symbol.
- Added the `state-no-alloc` host mode, which resets the counters immediately before `retro_unserialize` and requires zero allocations and frees for a valid envelope and a checksum-damaged one.
- Extended the production-module export check in `host.c` to fail if either counter symbol appears, and stated the no-allocation contract in `docs/embedding.md`.

## Task Commits

Each task was committed atomically:

1. **Task 1: Prove the core load path allocates nothing** - `06cb1233` (feat)
2. **Task 2: Prove the module load path allocates nothing** - `e2822a39` (feat)

## Files Created/Modified

- `tests/core/test_state.c` - `test_load_no_alloc`, `expect_no_load_allocation`, `../alloc.h` include, `cases` row
- `libretro/libretro.c` - testing-only counters, reset/count exports, increments in `lr_alloc`/`lr_free`
- `tests/libretro/host.c` - counter symbol resolution, `state-no-alloc` mode and dispatch, production-export check
- `docs/embedding.md` - no-allocation load paragraph in "Save states"

## Decisions Made

- Only the receiving instance uses the counting allocator; the source instance's setup allocations never enter the snapshot.
- The counters and their exports stay in the existing `SCHWAYSTATION_LIBRETRO_TESTING` block, so a release build compiles them out entirely.
- `state-no-alloc` is included in `inspect_card2`, running against the card-test module, while `state-deterministic` continues to exercise the production module and its export check.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- The first documentation wording ("allocate nothing") missed the plan's acceptance grep (`allocates nothing`); reworded to "each allocates nothing" and the docs gates passed.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- SERIAL-02's allocation half is proven at both tiers; the deterministic and cost halves remain in plans 21-02 and 21-04.
- No blockers.

---

*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Self-Check: PASSED

- All 4 modified files and this SUMMARY exist on disk.
- Commits 06cb1233 and e2822a39 are ancestors of HEAD.
