---
phase: 19-one-retail-game-plays-locally
plan: "03"
subsystem: testing
tags:
  - libretro
  - diagnostics
  - privacy
  - RetroArch
requires:
  - phase: "19-01"
    provides: Existing region resolution, CMake test inventory, and owned fixture path
provides:
  - Privacy-safe libretro profile and runtime diagnostics
  - Local guidance for interpreting diagnostics and restoring session options
affects:
  - libretro
  - tests/libretro
  - docs/testing.md
actuals:
  tokens: 8826
  tasks: 2
  commits: 4
  plan_head_before: 83cc50ea98143ff9a24910422265118940745954
  plan_head_after: fadab8caca58b982d293468712af39d5e5571c21
tech-stack:
  added: []
  patterns:
    - Frontend log diagnostics emit only changed runtime states
key-files:
  created: []
  modified:
    - libretro/libretro.c
    - tests/libretro/host.c
    - tests/libretro/tests.cmake
    - tests/libretro/inventory.txt
    - docs/testing.md
key-decisions:
  - Preserve serial, licence, executable, and NTSC-U fallback priority while identifying explicit overrides.
  - Log profile categories and bounded state labels only; never log asset paths, serial values, or guest/output bytes.
patterns-established:
  - Suppress repeated frontend diagnostics and reset suppression on load and unload.
requirements-completed: []
coverage:
  - id: D1
    description: The libretro adapter reports profile provenance and bounded runtime delivery states.
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^libretro[.]diagnostics$' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
  - id: D2
    description: Local operators can interpret the diagnostic states and keep session evidence private.
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "cmake -DROOT=. -P tests/cmake/budgets.cmake"
        status: pass
    human_judgment: false
metrics:
  duration: 46min
  completed: "2026-12-04"
runtime_model: "Codex / gpt-6-luna"
duration: 46min
completed: "2026-12-04"
status: complete
---

# Phase 19 Plan 03: Privacy-safe libretro diagnostics Summary

**The libretro adapter reports content-profile provenance and bounded video/runtime transitions without logging private assets or guest data.**

## Performance

- **Duration:** 46 min from the first RED evidence run
- **Started:** 2026-12-05T03:11:36Z (first recorded RED test)
- **Completed:** 2026-12-05T03:57:40Z
- **Runtime/model:** Codex / gpt-6-luna
- **Tasks:** 2
- **Files modified:** 5
- **Hosted URL:** None; verification was local and no hosted run was part of this plan.

## Accomplishments

- Added a successful-load profile summary with region, provenance category, probe result category, and selected board. Region resolution priority and the default fallback are unchanged.
- Added change-suppressed runtime diagnostics for execution errors/stops, video retrieval/validation/conversion failures, display-disabled black scanout, successful video delivery, and a missing video callback. The A/V callback order remains unchanged, and repeated states are logged again after recovery or content reload.
- Added `libretro.diagnostics` coverage through the existing frontend log interface and documented a private-safe RetroArch diagnosis sequence, including per-session override restoration and the existing local asset driver boundary.

## Task Commits

1. **Task 1 RED:** `618b77da` — add the failing libretro diagnostics control.
2. **Task 1 RED expansion:** `caeee6a1` — cover diagnostic transitions and test-only scanout controls.
3. **Task 1 GREEN:** `fa7de8da` — add privacy-safe libretro diagnostics.
4. **Task 2:** `fadab8ca` — document local libretro diagnosis.

**Measured task commits:** 4 commits between `plan_head_before` and `plan_head_after` above. The separate plan-metadata commit follows this summary.

## TDD Gate Compliance

- **RED:** `libretro.diagnostics` executed and failed on the expected missing profile/runtime log assertions (CTest exit 8). The current JUnit record passed `gsd_run check tdd-red-evidence` with `RED_EVIDENCE_OK`; semantic inspection confirmed the test setup and frame callback ran successfully. The record and reports are retained under ignored `.gsd/tdd-evidence/19-03/`.
- **GREEN:** The adapter now reports metadata and state transitions through `RETRO_ENVIRONMENT_GET_LOG_INTERFACE`. The final focused suite passed 10/10 tests.
- **REFACTOR:** No standalone refactor commit. The successful path logs after the existing video and audio callbacks to keep their order intact.
- **Commit order:** RED test commits precede the GREEN implementation commit.

## Files Created/Modified

- `libretro/libretro.c` — content-profile summary, bounded runtime transitions, and load/unload suppression reset.
- `tests/libretro/host.c` — log-interface controls, metadata privacy assertions, and state-transition coverage.
- `tests/libretro/tests.cmake` — registers the diagnostic integration test.
- `tests/libretro/inventory.txt` — adds the sorted `libretro.diagnostics` row.
- `docs/testing.md` — explains local diagnostic interpretation, session overrides, hotkey handling, and the local asset boundary.
- `.planning/phases/19-one-retail-game-plays-locally/19-03-SUMMARY.md` — this execution record.

## Decisions Made

- Preserve the existing serial, disc licence, executable, and fallback selection order; identify a recognized explicit region option as `override`.
- Report only public profile categories and bounded status/stage names. No file path, serial value, guest bytes, image/audio samples, or BIOS identifier is included.
- Keep `RETAIL-01` and `COMPAT-04` pending. This diagnostic plan does not establish owner-selected retail gameplay or a measured compatibility row.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Loaded an owned executable for live display-state coverage**
- **Found during:** Task 1 RED.
- **Issue:** The no-content path reused cached scanout state, and per-pixel assertions produced an oversized failure report.
- **Fix:** The diagnostic control now loads the self-authored `pad_counter.exe` fixture and checks the black frame with one aggregate assertion.
- **Files modified:** `libretro/libretro.c`, `tests/libretro/host.c`, `tests/libretro/tests.cmake`.
- **Verification:** The test produced valid RED evidence, then passed as part of the final 10-test focused suite.
- **Committed in:** `caeee6a1` (test setup) and `fa7de8da` (implementation).

**2. [Rule 1 - Bug] Restored automatic region selection before the fallback reload assertion**
- **Found during:** Task 1 focused verification.
- **Issue:** The test still had its explicit NTSC-U option active while expecting fallback provenance.
- **Fix:** Set the option to `auto` before reloading the no-content profile.
- **Files modified:** `tests/libretro/host.c`.
- **Verification:** The final focused suite passed 10/10.
- **Committed in:** `fa7de8da`.

**3. [Rule 3 - Blocking] Kept the testing guide within its existing byte budget**
- **Found during:** Task 2 verification.
- **Issue:** The first documentation draft made `docs/testing.md` 63,658 bytes, above its 61,440-byte limit.
- **Fix:** Condensed the adjacent libretro metadata-claims explanation while preserving its assertions and kept the final file at 61,423 bytes.
- **Files modified:** `docs/testing.md`.
- **Verification:** The budget check, `git diff --check origin/main`, and diagnostic CTest all passed.
- **Committed in:** `fadab8ca`.

---

**Total deviations:** 3 auto-fixed (2 Rule 1, 1 Rule 3).
**Impact on plan:** Required test and documentation corrections stayed within the declared files; no emulator behavior outside this plan changed.

## Verification

- `LC_ALL=C sort -c tests/libretro/inventory.txt` — exit 0.
- `rg -n 'NAME libretro\.diagnostics|libretro\.diagnostics' tests/libretro/tests.cmake tests/libretro/inventory.txt && rg -n 'libretro\.diagnostics' tests/libretro/inventory.txt | wc -l` — exit 0; selector is registered once.
- `cmake --preset ci` — exit 0.
- `cmake --build --preset ci` — exit 0.
- `cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^libretro[.](diagnostics|content[.](boot|profile|lifecycle)|options[.]profile|video[.](geometry|geometry_edges))$' --output-on-failure --no-tests=error` — exit 0; 10/10 passed.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake && git diff --check origin/main && ctest --test-dir build/ci -R '^libretro[.]diagnostics$' --output-on-failure --no-tests=error` — exit 0; docs budget passed at 61,423/61,440 bytes and the diagnostic test passed 1/1.
- The first Task 2 budget check returned exit 1 at 63,658 bytes; the documentation correction above resolved it.
- The accepted RED evidence classifier command `gsd_run check tdd-red-evidence .gsd/tdd-evidence/19-03/record.json --raw` — exit 0, `RED_EVIDENCE_OK`; its target CTest exit was 8 as expected.
- `git diff --check origin/main` — exit 0. The changed-file scan found no added stub markers or personal absolute paths; task commits contain no deletions.

## Issues Encountered

No unresolved implementation issues. The absent-DEV0 behavior remains the separate Plan 19-02 blocker; this plan neither changes nor clears it.

## User Setup Required

None for this plan. No local BIOS, disc, or RetroArch session was accessed.

## Next Phase Readiness

Plan 19-03 is complete. Plan 19-02 remains blocked on evidence for absent-DEV0 behavior. The phase-level retail gameplay and compatibility requirements remain pending until their own measured acceptance work is complete.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-04*

## Self-Check: PASSED

The summary and all five declared source/documentation files exist. All four measured task commits are ancestors of the plan head recorded above. The worktree still contains only the owner's preserved configuration change and untracked prompt outside this plan.
