---
phase: 21-hosts-save-rewind-and-continue
plan: 01
subsystem: testing
tags: [libretro, save-state, deterministic, cmake, ctest, inventory]

requires:
  - phase: 20-deterministic-save-state-format-and-visitor
    provides: fixed 24-byte state header, format 22, behaviour revision, validated load
provides:
  - libretro.state.deterministic proving every-frame envelope round-trip against a reference instance
  - registered names for libretro.state.no_alloc, libretro.state.cost, core.state.load_no_alloc, runner.continue
  - libretro host target links runner/clock.c with _POSIX_C_SOURCE=200809L on every lane
  - removal of the stale .info savestate-claim comment
affects: [21-02, 21-03, 21-04, 21-05, 22]

actuals:
  tokens: 4339
  tasks: 3
  commits: 3

tech-stack:
  added: []
  patterns:
    - Reference-instance state comparison mirrors the module's default two-dualshock input snapshot
    - Test names are registered and inventoried before their implementations

key-files:
  created: []
  modified:
    - tests/libretro/host.c
    - tests/libretro/tests.cmake
    - tests/libretro/inventory.txt
    - tests/core/tests.cmake
    - tests/core/inventory.txt
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
    - libretro/libretro.c

key-decisions:
  - "The reference instance receives the same default dualshock snapshot the module queues each frame, so the serialized bodies compare byte for byte."
  - "Later-phase test names are registered now, but their verify only lists them with ctest -N; they are not run until their implementations land."

patterns-established:
  - "Envelope proof: step the module beside a reference, compare core bodies, repeat-save and size each frame, then reject a damaged checksum and require media/RAM invariance."

requirements-completed: [SERIAL-01, SERIAL-02]

coverage:
  - id: D1
    description: "libretro.state.deterministic proves every-frame save/load against a reference, byte-identical repeat saves, constant size and post-rejection card/RAM invariance"
    requirement: SERIAL-01
    verification:
      - kind: integration
        ref: "tests/libretro/host.c#state-deterministic; ctest -R '^libretro\\.state\\.deterministic$'"
        status: pass
    human_judgment: false
  - id: D2
    description: "libretro.state.no_alloc, libretro.state.cost, core.state.load_no_alloc and runner.continue are registered and inventoried before implementation"
    requirement: SERIAL-02
    verification:
      - kind: other
        ref: "ctest -N -R '^(libretro\\.state\\.(deterministic|no_alloc|cost)|core\\.state\\.load_no_alloc|runner\\.continue)$' lists 5 tests; sort -c on three inventories"
        status: pass
    human_judgment: false
  - id: D3
    description: "The libretro host target compiles runner/clock.c with _POSIX_C_SOURCE=200809L under strict C17 warnings-as-errors"
    verification:
      - kind: other
        ref: "cmake --build build/ci --target schwaystation-test-libretro-host"
        status: pass
    human_judgment: false
  - id: D4
    description: "The stale libretro.c comment that described the .info savestate claim as unavailable is removed"
    verification:
      - kind: other
        ref: "! grep -q 'savestate claim remains disabled' libretro/libretro.c"
        status: pass
    human_judgment: false

duration: 30min
completed: 2026-12-14
status: complete
---

# Phase 21 Plan 01: In-process deterministic envelope proof and test skeleton Summary

**Every-frame libretro envelope round-trip proven against a reference instance, with the phase's later test names seeded and the stale claim comment removed.**

## Performance

- **Duration:** 30 min
- **Started:** 2026-12-14T06:04:00Z (approx)
- **Completed:** 2026-12-14T06:35:00Z
- **Tasks:** 3
- **Files modified:** 8

## Accomplishments

- Added `libretro.state.deterministic`, which saves and reloads the envelope on each of 30 frames, compares the core body with a reference `schway_save_state` body, asserts byte-identical repeated saves and a constant serialize size, then proves a checksum-damaged envelope is rejected without changing card bytes or system RAM.
- Registered `libretro.state.no_alloc`, `libretro.state.cost`, `core.state.load_no_alloc` and `runner.continue` in their own directory inventories and `tests.cmake` files, keeping each later plan's inventory disjoint.
- Added `runner/clock.c` to the libretro host target with `_POSIX_C_SOURCE=200809L`, so the cost producer can reuse the portable monotonic clock under the strict C17 build.
- Removed the `libretro/libretro.c` comment that contradicted the `.info` claim staged in plan 21-02.

## Task Commits

Each task was committed atomically:

1. **Task 1: In-process deterministic envelope proof** - `a0e5786c` (feat)
2. **Task 2: Phase test skeleton in the three directories** - `2114db21` (feat)
3. **Task 3: Remove the stale claim comment** - `4d612bca` (docs)

## Files Created/Modified

- `tests/libretro/host.c` - `state-deterministic` mode, `test_state_deterministic`, and the default-input reference helper
- `tests/libretro/tests.cmake` - registers deterministic/no_alloc/cost and links `runner/clock.c`
- `tests/libretro/inventory.txt` - three state rows in byte order
- `tests/core/tests.cmake` - `state.load_no_alloc` in the state-case loop
- `tests/core/inventory.txt` - `core.state.load_no_alloc`
- `tests/runner/tests.cmake` - `runner.continue` registration
- `tests/runner/inventory.txt` - `runner.continue`
- `libretro/libretro.c` - stale claim comment removed

## Decisions Made

- The reference instance is fed the module's default two-dualshock snapshot each frame (legacy arrays and `controllers[port][0]`) so the serialized bodies match; the plain `step` helper alone left the reference without that input and diverged deep in the body.
- The Task 2 verify lists the four future test names with `ctest -N` instead of running them, because their implementations land in later plans.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Reference input snapshot was missing from the deterministic comparison**
- **Found during:** Task 1 (in-process deterministic envelope proof)
- **Issue:** The module queues a default dualshock snapshot every frame; the reference instance ran with `NULL` input, so the core bodies first diverged at a pad/SIO byte.
- **Fix:** Added `set_reference_default_input`, which mirrors both the legacy device/axes arrays and `controllers[port][0]` with dualshock and centred axes before each reference frame.
- **Files modified:** tests/libretro/host.c
- **Verification:** `libretro.state.deterministic` passes (3.5 s) and the direct host invocation exits 0.
- **Committed in:** a0e5786c (Task 1 commit)

---

**Total deviations:** 1 auto-fixed (1 bug)
**Impact on plan:** The fix was required for the proof to compare the same inputs; no scope change.

## Issues Encountered

- The first implementation shadowed the file-scope `frame` pixel buffer with a loop variable under `-Wshadow -Werror`; renamed the loop variables.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Plan 21-02 can publish the `.info` claim against `libretro.cheats.state`, `libretro.state.deterministic` and the staged `libretro.state.no_alloc`.
- Plans 21-03/21-04 implement `core.state.load_no_alloc`, `libretro.state.no_alloc` and `runner.continue`; until then those registered tests fail if run, which is expected for the inventory-first order.
- No blockers.

---
*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Self-Check: PASSED

- All 8 modified files and the SUMMARY exist on disk.
- Commits a0e5786c, 2114db21 and 4d612bca are ancestors of HEAD.
