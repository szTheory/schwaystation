---
phase: 19-one-retail-game-plays-locally
plan: "08"
subsystem: testing
tags: [libretro, frame-budget, ps1-exe, deterministic-av]
requires:
  - phase: 19-02
    provides: "Guest-visible GPU reset and frame-budget behavior"
  - phase: 19-03
    provides: "Libretro host diagnostics and public-library reference harness"
provides:
  - "Guest-driven finite-reset budget-stop and two-frame A/V recovery regression"
affects: [19-09, 19-06, 19-07]
actuals:
  tokens: 8756
  tasks: 2
  commits: 2
tech-stack:
  added: []
  patterns:
    - "Generate authored PS-EXE bytes inside the host test and remove them after each case"
    - "Compare libretro execution with the same public-library guest reference"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-08-SUMMARY.md
  modified:
    - tests/libretro/host.c
    - tests/libretro/tests.cmake
    - tests/libretro/inventory.txt
key-decisions:
  - "Keep the CI directory selector unchanged because it already selects the libretro inventory."
  - "Keep production code unchanged; this plan proves the existing adapter contract only."
patterns-established:
  - "A self-authored guest can prove a real GP1 reset, bounded stop, callback suppression, and reference-matched recovery without injected stop codes."
requirements-completed: []
coverage:
  - id: D1
    description: "The owned guest regression proves a real budget stop with no incomplete-call video/audio callbacks, then exact nonblack video and nonzero PCM on two later frames for NTSC-U and PAL with batch and single callbacks; retail acceptance remains pending."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^libretro[.]frame_budget[.]recovery$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
commits: 2
plan_head_before: 263282d3eaffbec9d6d9fb77b2d17e81abdc9252
plan_head_after: fd6215fa886bcbe705718714c6f99aa79accc3ac
duration: 23min
completed: 2026-12-05
status: complete
---

# Phase 19 Plan 08: Guest-driven finite-reset recovery summary

**A self-authored guest now proves the libretro adapter suppresses callbacks at a genuine budget stop and restores matching video and audio on two later frames across both regions and callback modes.**

## Performance

- **Runtime/model:** Codex / gpt-6-luna (executor configuration)
- **Duration:** 23 minutes, measured from the plan-start branch commit to this summary
- **Started:** 2026-12-05T15:08:04Z (plan-start commit timestamp)
- **Completed:** 2026-12-05T15:30:38Z
- **Tasks:** 2
- **Files modified:** 6 including the summary and planning trackers; three implementation files

## Accomplishments

- Added a generated, self-authored PS-EXE guest that writes a progress mailbox, performs exactly one runtime GP1(00h) reset near the original field wrap, and configures an owned display fill and BRR tone through guest instructions.
- The same guest bytes run through the ordinary libretro module and public-library reference. The regression checks a real budget stop, unchanged frame, bounded positive tick advance, matching guest counters, and no video or audio callback for the incomplete call.
- Verified the next completed field and following frame each deliver valid reference-matched video and PCM across NTSC-U/PAL and batch/single callback modes. Guest bytes are removed after every case; no commercial content is used or retained.

## Verification

- `LC_ALL=C sort -c tests/libretro/inventory.txt` plus selector/row and scoped diff checks — **exit 0**.
- `cmake --preset ci` — **exit 0**.
- `cmake --build --preset ci --target schwaystation-test-libretro-host` — **exit 0**.
- `ctest --test-dir build/ci -R '^libretro[.]frame_budget[.]recovery$' --output-on-failure --no-tests=error` — **exit 0**, 1/1 test; covers four region/callback combinations.
- `ctest --test-dir build/ci -R '^gpu[.]beam[.](public_field_wrap|reset_call_bound|status_fields|status_controls)$|^cpu[.]exception[.]dev0_preboot$|^libretro[.]diagnostics$' --output-on-failure --no-tests=error` — **exit 0**, 6/6 controls.
- `git diff --check origin/main -- tests/libretro/host.c tests/libretro/tests.cmake tests/libretro/inventory.txt tests/inventory/ci.txt` — **exit 0**.
- The CI selector file was left unchanged because it already selects `libretro`; configure-time exact inventory validation included the new test.
- No task-owned test process remains, and `build/ci/tests/libretro-frame-budget-recovery/guest.exe` is absent.

## Task Commits

1. **Task 1: Add genuine finite-reset recovery regression** — `b4e07aaa` (`test`).
2. **Task 2: Cover PAL and single-sample recovery paths** — `fd6215fa` (`test`).

## Files Created/Modified

- `tests/libretro/host.c` — guest generation, module/reference comparison, callback assertions, and four-case matrix.
- `tests/libretro/tests.cmake` — gating recovery test registration with the existing emulator, labels, and timeout.
- `tests/libretro/inventory.txt` — sorted exact inventory row.
- `.planning/phases/19-one-retail-game-plays-locally/19-08-SUMMARY.md` — execution evidence and scope.

## Decisions Made

- Left `tests/inventory/ci.txt` unchanged because its existing `libretro` directory entry already includes this test.
- Kept the work test-only. The result establishes the adapter contract and does not explain the retail boot stall.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Accepted the new host mode in argument validation**
- **Found during:** Task 1
- **Issue:** The first CTest launch exited through the usage path before loading the guest because the new mode was missing from the existing allowlist.
- **Fix:** Added the mode to the host argument allowlist; the next run reached and passed the guest assertions.
- **Files modified:** `tests/libretro/host.c`
- **Verification:** Final recovery selector passed 1/1; focused companion controls passed 6/6.
- **Committed in:** `b4e07aaa` (part of Task 1).

**Total deviations:** 1 auto-fixed (Rule 1 - Bug).
**Impact on plan:** The correction stayed within the owned test harness. No production behavior or claim changed.

## Issues Encountered

The initial new-test invocation was a harness setup failure rather than behavioral RED evidence: it rejected the mode before executing assertions. After fixing mode dispatch, the semantic test passed because the existing core and adapter already provide finite-reset recovery. No implementation change was needed. The plan-level TDD gate does not apply because this plan is `type: execute`; the test-only outcome and invalid initial run are recorded here.

## User Setup Required

None — no external configuration is required.

## Next Phase Readiness

Plan 19-09 can extend the same guest helper for repeated resets, release behavior, and no-log controls. RETAIL-01 and COMPAT-04 remain pending; this owned seam does not establish a retail cause or retail acceptance.

## Self-Check: PASSED

- Summary file exists at the required phase path.
- Task commits `b4e07aaa` and `fd6215fa` are ancestors of the current branch head.
- The generated guest executable is absent from the task work directory.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-05*
