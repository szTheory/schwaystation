---
phase: 19-one-retail-game-plays-locally
plan: "09"
subsystem: testing
tags: [libretro, frame-budget, ps1-exe, audio-fifo]
requires:
  - phase: 19-08
    provides: "Finite-reset guest, public-library reference and cleanup helpers"
provides:
  - "Repeated-reset release and bounded FIFO-onset controls across regions and callback modes"
affects: [19-06, 19-07]
actuals:
  tokens: 9914
  tasks: 2
  commits: 2
tech-stack:
  added: []
  patterns:
    - "Compare every completed-frame reference drain with libretro at the regional maximum pair capacity"
    - "Measure eventual tone without trimming or skipping retained FIFO samples"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-09-SUMMARY.md
  modified:
    - tests/libretro/host.c
    - tests/libretro/tests.cmake
    - tests/libretro/inventory.txt
    - docs/testing.md
key-decisions:
  - "Keep the existing FIFO, incomplete-call and production behavior unchanged; retained silence is part of exact PCM parity."
  - "Derive a fixed regional onset ceiling from the authored guest path and documented queue limits before measuring tone."
patterns-established:
  - "Repeated guest reset controls reuse the finite-reset module/reference path and release only an owned RAM mailbox."
  - "No-log controls reinitialize the same core with the frontend log interface unavailable."
requirements-completed: []
coverage:
  - id: D1
    description: "The authored repeated-reset guest advances through bounded budget stops, suppresses incomplete callbacks, then restores exact video and FIFO PCM; this does not establish retail acceptance."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^libretro[.]frame_budget[.]repeated$' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
  - id: D2
    description: "Both regions, batch/single callbacks and logged/no-log runs reach bounded nonzero tone with exact per-drain reference parity; this does not complete retail compatibility."
    requirement: COMPAT-04
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^libretro[.]frame_budget[.](recovery|repeated)$' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
commits: 2
plan_head_before: d8046afc6454e4b983b33b8ef43dfc42a15187e8
plan_head_after: ed128cac75a36b91ce5d634959b09d2688177865
duration: 30min
completed: 2026-12-05
status: complete
---

# Phase 19 Plan 09: Repeated-reset release and FIFO recovery summary

**The repeated-reset guest now proves bounded progress, callback suppression, exact retained PCM parity and eventual tone across both regions and libretro audio callback modes.**

## Performance

- **Runtime/model:** Codex / gpt-6-luna (executor configuration)
- **Started:** 2026-12-05T16:15:43Z (Plan09 revision base commit)
- **Duration:** 30 minutes through implementation and focused verification
- **Completed:** 2026-12-05
- **Tasks:** 2
- **Files modified:** 5 including the summary; four implementation/test documentation files

## Accomplishments

- Reused the finite-reset helper to run two genuine repeated GP1 reset budget stops, assert progressing guest reset/progress words and ticks, and verify no incomplete video or audio callbacks.
- Released only the authored guest's RAM mailbox; the reference drains with `info.max_audio_frames` on each completed frame and matches the module's pair count and PCM exactly, including retained silence. The finite-reset checks still require immediate nonzero tone.
- Covered NTSC-U/PAL, batch/single callbacks and logged/no-log operation. The test also checks callback transition diagnostics and zero dropped pairs.
- Documented the fixed onset bound and evidence limits. Retail gameplay and compatibility acceptance remain pending for the later retail plans.

## Recovery Bound and Measurements

The generated release-to-key-on path contains 51 static instructions through key-on, 15 additional seven-instruction BRR loop iterations, 4,095 additional three-instruction delay iterations, and a conservative 34-instruction prefix from any reset/poll point to the recovery entry. The total is 12,475 instructions. At the documented maximum of 1,024 cycles per instruction, the path is bounded by 12,774,400 cycles, or 16,634 audio pairs at 768 cycles per pair.

The regional pair bound adds the documented 3,548-pair FIFO capacity, one maximum regional field for tone startup, and one maximum drain for the first nonzero sample to reach the callback. Completed drains produce at least 737 NTSC or 886 PAL pairs.

| Region | Pair ceiling | Drain ceiling | First nonzero PCM | Total drained then |
|---|---:|---:|---|---:|
| NTSC-U | 21,658 pairs | 30 frames | Frame 3, pair 1,492 (pair 16 of frame 3) | 2,214 pairs |
| PAL | 21,956 pairs | 25 frames | Frame 3, pair 1,790 (pair 16 of frame 3) | 2,661 pairs |

All eight repeated-reset combinations produced the same regional onset with and without logging. Every completed drain matched exactly, and `audio.dropped` remained zero.

## Verification

- Sorted libretro/CI inventory checks, CI libretro selector assertion and `git diff --check` preflight — **exit 0**.
- `cmake --preset ci` — **exit 0**.
- `cmake --build --preset ci --target schwaystation-test-libretro-host` — **exit 0**.
- `ctest --test-dir build/ci -R '^libretro[.]frame_budget[.]repeated$' --output-on-failure --no-tests=error -V` — **exit 0**, 1/1; NTSC-U tracer measured onset at frame 3, pair 1,492.
- Post-commit tracer gate (`cmake --preset ci`, focused build, repeated selector) — **exit 0**, 1/1.
- `ctest --test-dir build/ci -R '^libretro[.]frame_budget[.](recovery|repeated)$' --output-on-failure --no-tests=error` — **exit 0**, 2/2; includes finite and repeated controls across both regions, callback modes and log modes.
- Focused beam, CPU and libretro diagnostic companion selector — **exit 0**, 6/6.
- Corrected-bound repeated selector — **exit 0**, 1/1 across all eight variants; measured NTSC-U/PAL onsets remained frame 3, pairs 1,492/1,790.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake` — **exit 0**; `docs/testing.md` is 60,864 bytes under its unchanged 61,440-byte limit.
- `git diff --check origin/main -- tests/libretro/host.c tests/libretro/tests.cmake tests/libretro/inventory.txt tests/inventory/ci.txt docs/testing.md` — **exit 0**.

The first full verification reached the documentation budget and exited 1 when the initial expanded section made `docs/testing.md` 64,213 bytes. The audio evidence section was consolidated without changing its fixed budget; the final budget and diff checks passed.

## Task Commits

1. **Task 1: Prove bounded repeated-reset recovery** — `b7fd94c3` (`test`).
2. **Task 2: Cover region, callback and no-log controls** — `ed128cac` (`test`).

## Decisions Made

- Kept production code, FIFO behavior, public API, execution limits and asset boundaries unchanged.
- Compared the reference and module on the same completed-frame schedule, with no reference drain during incomplete calls.
- Kept RETAIL-01 and COMPAT-04 pending: authored controls do not prove a retail root cause or same-session gameplay.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Test bound correction] Counted the complete release prefix in the fixed onset ceiling**
- **Found during:** Task 2 review
- **Issue:** The initial path estimate counted the direct six-instruction release check but omitted the conservative static span from an arbitrary reset/progress/poll point to the recovery entry.
- **Fix:** Derive that prefix from the generated code indices, increasing the fixed pair ceilings to 21,658 NTSC and 21,956 PAL; the drain ceilings remain 30/25.
- **Files modified:** `tests/libretro/host.c`, `docs/testing.md`
- **Verification:** Corrected-bound repeated selector passed 1/1 across all variants without changing the observed onset.

**2. [Rule 3 - Blocking issue] Kept the updated audio documentation within its existing byte budget**
- **Found during:** Task 2 verification
- **Issue:** The first draft exceeded the unchanged `docs/testing.md` limit.
- **Fix:** Consolidated the prior SPU evidence text with the concise recovery contract and measurements; the final file is 60,864 bytes.
- **Files modified:** `docs/testing.md`
- **Verification:** `cmake -DROOT=. -P tests/cmake/budgets.cmake` exited 0.

## Cleanup

Both generated guest executables were absent after their tests. No PCM, screenshots, logs or other task-owned output was retained. All test commands exited, and no task-owned process remains. The user-owned `.planning/config.json` change and untracked prompt were left untouched.

## Next Phase Readiness

The authored seam is ready for the orchestrator's unchanged 19-06 retail acceptance work, followed by 19-07 review. No user action is needed.

## Self-Check: PASSED

- The summary file exists at the required phase path.
- Task commits `b7fd94c3` and `ed128cac` are ancestors of the current branch head.
- Both generated guest executables are absent.
