---
phase: 20-deterministic-save-state-format-and-visitor
plan: 03
subsystem: state
tags: [save-state, api-version, options, disc-identity, visitor]

requires:
  - phase: 20
    plan: 01
    provides: the 24-byte format-22 header with a behaviour-revision word
  - phase: 20
    plan: 02
    provides: fork continuation cases on the same state walk

provides:
  - SCHWAY_STATUS_ERR_STATE_BEHAVIOUR (15) refused before the body, with a status string and guide row
  - API 12 with a frozen tests/api/v12.c caller
  - size-tagged schway_state_options and the four _with entry points, validated before use
  - SCHWAY_STATE_LOAD_IGNORE_DISC override that skips both disc refusals without adopting the saved identity

affects: [20-04, 20-05, 21]

actuals:
  tokens: 10217
  tasks: 3
  commits: 3
plan_head_before: 92ba7a6704cfd2d00101354207beea8c87e1cb98
plan_head_after: d50d8fc4a92c66f4b5954da0caa18f636dc2c083

tech-stack:
  added: []
  patterns:
    - "One options validator checks the size tag, reserved words and allowed flag mask before any instance field"
    - "state_size_flags is the single SIZE path the four _with entry points share"

key-files:
  created:
    - tests/api/v12.c
  modified:
    - include/schwaystation.h
    - src/state.h
    - src/state.c
    - src/state_diagnostic.h
    - src/instance.c
    - docs/embedding.md
    - tests/core/test_state.c
    - tests/api/v11.c
    - tests/abi/tests.cmake
    - tests/abi/inventory.txt
    - tests/header/header.c
    - tests/header/header.cpp

key-decisions:
  - "A behaviour-revision mismatch returns ERR_STATE_BEHAVIOUR before the total and CRC; a format mismatch stays ERR_STATE_VERSION"
  - "schway_state_size_with returns 0 for NULL instance, NULL options or any invalid options, while save/load/visit treat NULL options as default flags"
  - "The disc override skips both the attached-without-identity pre-check and the post-VALIDATE disc_mismatch, so a genuinely different disc is never masked"

patterns-established:
  - "Options are validated against a per-call allowed mask; not-allowed and unknown flags share ERR_ARGUMENT"
  - "The released four state functions delegate to flag-aware walks with flags 0, so their behaviour is unchanged"

requirements-completed: [STATE-02, STATE-03, STATE-05]

coverage:
  - id: D1
    description: "A behaviour-revision mismatch returns SCHWAY_STATUS_ERR_STATE_BEHAVIOUR (15) before any body byte is read; a format-21 state still returns ERR_STATE_VERSION, and the receiver is unchanged after each refusal."
    requirement: STATE-02
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.rejects"
        status: pass
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-api-v12 (status string is non-NULL and not the unknown text)"
        status: pass
    human_judgment: false
  - id: D2
    description: "The four _with entry points validate the size tag, both reserved words and the allowed flag mask before the instance is touched; a short tag is ERR_STRUCT_SIZE, an unknown or not-allowed flag is ERR_ARGUMENT, and schway_state_size_with returns 0 for any unusable input."
    requirement: STATE-02
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-api-v12"
        status: pass
      - kind: other
        ref: "ctest --test-dir build/ci -R '^(abi\\.(api_v11|api_v12|api_version|header\\.c17|header\\.cxx17)|docs\\.api_names)$'"
        status: pass
    human_judgment: false
  - id: D3
    description: "SCHWAY_STATE_LOAD_IGNORE_DISC skips both disc refusals: a mismatched disc and an attached disc with no identity both load with the override, the receiver keeps its own identity bytes, and its next save writes that identity rather than the saved one."
    requirement: STATE-03
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-state state.rejects (disc override policy)"
        status: pass
    human_judgment: false
  - id: D4
    description: "The ordinary four state functions keep their signatures and behaviour; schway_state_visit_with with NULL options reproduces schway_state_visit call count and name pointers, and API 12 compiles under C17 and C++17 with warnings fatal."
    requirement: STATE-05
    verification:
      - kind: unit
        ref: "build/ci/tests/schwaystation-test-api-v12 and build/ci/tests/schwaystation-test-state state.visit"
        status: pass
      - kind: other
        ref: "ctest --test-dir build/ci -R '^abi\\.header\\.(c17|cxx17)$'"
        status: pass
    human_judgment: false

duration: 7min
completed: 2026-12-12
status: complete
---

# Phase 20 Plan 03: Behaviour Status, API 12 and the Options API Summary

**A behaviour-revision mismatch now has its own status and API 12, and every state entry point has a validated `_with` twin whose disc override loads without adopting the saved identity.**

## Performance

- **Duration:** 7 min
- **Completed:** 2026-12-12
- **Tasks:** 3
- **Files modified:** 13 (12 modified, 1 created)

## Accomplishments

- Added `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR` (15), a status string, a guide status row, and changed the load behaviour check to return it; format mismatches still return `ERR_STATE_VERSION`.
- Bumped `SCHWAY_API_VERSION` to 12 and created `tests/api/v12.c`, registered as `abi.api_v12` with a sorted inventory row; relaxed the v11 version pins to `>= 11`.
- Added `struct schway_state_options` with `SCHWAY_STATE_INCLUDE_CARDS` and `SCHWAY_STATE_LOAD_IGNORE_DISC` plus `schway_state_size_with`, `schway_save_state_with`, `schway_load_state_with` and `schway_state_visit_with`.
- Validated the options size tag, both reserved words and a per-call allowed flag mask before the instance is touched; the released four functions delegate with flags 0.
- Implemented the disc override: it skips both the attached-without-identity pre-check and the post-VALIDATE `disc_mismatch`, while APPLY still never writes the saved identity.
- Documented the 24-byte header, format 22, behaviour 21, API 12, the new status and the options API in `docs/embedding.md`.

## Task Commits

1. **Task 1: Add behaviour status and API 12** - `91d0545d` (feat)
2. **Task 2: Add size-tagged state options and _with entry points** - `6f68833b` (feat)
3. **Task 3: Cover the disc-mismatch override** - `d50d8fc4` (test)

## Files Created/Modified

- `include/schwaystation.h` - behaviour status, API 12, options struct, two flags and four `_with` prototypes
- `src/state.c` - `state_size_flags`, `state_options`, flag-aware save/load/visit walks and the override
- `src/state.h` - `SCHWAY__STATE_OPTIONS_SIZE_FIRST` with its static assert and `io.flags`
- `src/state_diagnostic.h` - trailing `uint32_t flags` on the diagnostic load declaration
- `src/instance.c` - `text_state_behaviour` and its status case
- `docs/embedding.md` - 24-byte header, API 12 / format 22 / behaviour 21, status row, options and version text
- `tests/api/v12.c` - frozen API-12 caller with struct offsets, flags, function pointers and runtime checks
- `tests/api/v11.c` - version pins relaxed to `>= 11`
- `tests/core/test_state.c` - behaviour-revision refusals, two `0u` diagnostic arguments and the disc override policy
- `tests/abi/tests.cmake`, `tests/abi/inventory.txt` - `abi.api_v12` registration and sorted row
- `tests/header/header.c`, `tests/header/header.cpp` - options `SIZE_FIRST` and four function-pointer pins

## Decisions Made

- `schway_state_size_with` returns 0 even for a NULL options pointer (the release convention for an unusable input), while save, load and visit treat NULL options as default flags.
- The options validator runs before any instance dereference; a short tag reports `ERR_STRUCT_SIZE`, a nonzero reserved word or a not-allowed flag reports `ERR_ARGUMENT`.
- A receiver whose disc is attached with no identity cannot save, so that refusal is checked directly rather than through `expect_refused`.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- Discovered the plan's locked convention that `schway_state_size_with` returns 0 for NULL options (unlike save/load/visit); adjusted the size function and the guide wording to match rather than testing the opposite.

## Next Phase Readiness

- Plan 04 can carry `SCHWAY_STATE_INCLUDE_CARDS` through the walk: the flag is accepted on size, save, load and visit and `io.flags` is already threaded.
- The header stayed frozen at 24 bytes (format 22, behaviour 21); the body bytes and body-only CRC are unchanged.

---

*Phase: 20-deterministic-save-state-format-and-visitor*
*Completed: 2026-12-12*

## Self-Check: PASSED
