---
phase: 20-deterministic-save-state-format-and-visitor
plan: 01
subsystem: state
tags: [save-state, serialization, visitor, format-version, determinism]

requires:
  - phase: 19
    provides: the six-pass state walk, body CRC-32 and public visitor
provides:
  - 24-byte state header with magic, format 22, behaviour revision 21, total and body CRC
  - full-state visitor that walks the header then the body in WRITE order
  - absolute visitor offsets; stale hardcoded CRC and header offsets removed
affects: [20-02, 20-03, 20-04, 20-05, 21]

actuals:
  tokens: 2400
  tasks: 1
  commits: 1
plan_head_before: c51b25ec0dc117b8553427d433227d7b1cc3afd5
plan_head_after: 86a3fa89be4c21e698d62ba6783ebcd7388f5c4d

tech-stack:
  added: []
  patterns:
    - "Explicit VISIT branch for fixed header fields because schway__state_field_io does not call the visitor in VISIT"
    - "Visitor-derived offsets are absolute once schway_state_visit walks the header"

key-files:
  created: []
  modified:
    - src/internal.h
    - src/state.h
    - src/state.c
    - runner/main.c
    - tests/core/test_state.c
    - tests/core/test_run.c
    - tests/gpu/gpu_tests.c
    - tests/gpu/spans.c
    - tests/gpu/transfers.c
    - tests/fuzz/memcard.c

key-decisions:
  - "Header grows to 24 bytes with a distinct behaviour-revision word; the body bytes and body hash are unchanged"
  - "Behaviour-revision mismatch returns ERR_STATE_VERSION for now; plan 03 replaces it with ERR_STATE_BEHAVIOUR"
  - "VISIT passes header.format, header.behaviour_revision, header.total and a zero header.crc as uint32_t locals, never uint64_t"

patterns-established:
  - "One named fixed-field helper drives every non-VISIT pass; VISIT is a separate explicit branch"
  - "Tests locate visitor values by absolute offset and reseal edits with schway__state_seal"

requirements-completed: [STATE-02, STATE-05]

coverage:
  - id: D1
    description: "A saved state starts with a 24-byte header (magic, format 22, behaviour 21, total, body CRC); save, load, save is byte-identical."
    requirement: STATE-02
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.stable_bytes (state_bytes=3757758)"
        status: pass
    human_judgment: false
  - id: D2
    description: "schway_state_visit walks the header then the body in WRITE order, reproducing the saved bytes except the zero CRC slot."
    requirement: STATE-05
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.visit"
        status: pass
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.device_fields (SPU visitor continuation)"
        status: pass
    human_judgment: false
  - id: D3
    description: "A format-21 or older state is refused with ERR_STATE_VERSION before any body byte is read; a body corruption still reports ERR_STATE_CRC."
    requirement: STATE-02
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.rejects"
        status: pass
    human_judgment: false
  - id: D4
    description: "The public version probe reports state_format 22 while behaviour_revision stays 21."
    requirement: STATE-02
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.cpu_fields"
        status: pass
    human_judgment: false
  - id: D5
    description: "No stale header constant, comment or visitor-offset add remains; GPU and fuzz tests reseal through schway__state_seal and pass."
    requirement: STATE-05
    verification:
      - kind: unit
        ref: "ctest -R '^(gpu\\.state\\.|gpu\\.transfer\\.|gpu\\.span\\.|fuzz\\.regress\\.memcard)$'"
        status: pass
    human_judgment: false

duration: 22min
completed: 2026-12-12
status: complete
---

# Phase 20 Plan 01: 24-byte state header, behaviour word and full-state visitor Summary

**Format-22 states now carry a 24-byte header with a distinct behaviour-revision word, and schway_state_visit reproduces the saved buffer except the CRC slot.**

## Performance

- **Duration:** 22 min
- **Completed:** 2026-12-12
- **Tasks:** 1
- **Files modified:** 10

## Accomplishments

- Grew the header to 24 bytes (magic 0-7, format 8-11, behaviour 12-15, total 16-19, body CRC 20-23) and bumped `SCHWAY__STATE_FORMAT` to 22 while keeping `SCHWAY__BEHAVIOUR_REVISION` at 21.
- Rewrote `header_io` with named fixed fields and an explicit VISIT branch; `schway_state_visit` now walks the header and body, so visitor offsets are absolute.
- Updated the load order to check format then behaviour exactly before the total and CRC; a format-21 state is refused with `ERR_STATE_VERSION` before any body byte is read.
- Fixed every stale offset: runner `STATE_HEADER_SIZE` 24, comments, `H_TOTAL` 16, `H_BODY_CRC` 20, absolute visitor cursors in GPU/fuzz tests, and hardcoded `+16u` CRC writes replaced with `schway__state_seal`.
- Kept the body bytes and body hash unchanged: the pinned `fixtures.gpu_motion.state.*` hashes still pass and `state.stable_bytes` reports 3,757,758.

## Task Commits

1. **Task 1: 24-byte header, behaviour word and full-state visitor** - `86a3fa89` (feat)

## Files Created/Modified

- `src/internal.h` - `SCHWAY__STATE_FORMAT` 22u; behaviour revision stays 21u
- `src/state.h` - `SCHWAY__STATE_HEADER_SIZE` 24u and layout comment
- `src/state.c` - header offsets, named `header_io` VISIT/RECORD branch, behaviour load check, full-state visitor
- `runner/main.c` - `STATE_HEADER_SIZE` 24u and both header-size comments
- `tests/core/test_state.c` - H_TOTAL 16, H_BODY_CRC 20, format-22 versions, header-first VISIT expectations, format-21 reject
- `tests/core/test_run.c` - removed the unused `H_BODY_CRC` define
- `tests/gpu/gpu_tests.c`, `tests/gpu/spans.c` - absolute visitor offset, `schway__state_seal`
- `tests/gpu/transfers.c`, `tests/fuzz/memcard.c` - absolute visitor offset

## Decisions Made

- Behaviour-revision mismatch returns `SCHWAY_STATUS_ERR_STATE_VERSION` in this plan; plan 03 introduces `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR`.
- `test_visit` and `test_spu_state_continuation` assert `c.n == n`, compare `stream[0..20)` and `stream[24..n)` to the saved bytes, and assert the CRC slot `stream[20..24)` is zero.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## Next Phase Readiness

- Format-22 header and visitor are frozen; plans 02-04 build on this header (cards mode, options API, behaviour status) without moving the body bytes.
- `state.bytes` and `size.wasm` ratchets remain for plan 05; the local producer reports 3,757,758 as expected.

---
*Phase: 20-deterministic-save-state-format-and-visitor*
*Completed: 2026-12-12*
