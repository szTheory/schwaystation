---
phase: 21-hosts-save-rewind-and-continue
plan: 05
subsystem: testing
tags: [retroarch, run-ahead, save-state, libretro, cost-measurement, docs, ctest]
requires:
  - phase: 20-deterministic-save-state-format-and-visitor
    provides: frozen state format 22 and behaviour revision the deterministic claim relies on
  - phase: 21-hosts-save-rewind-and-continue
    provides: the published deterministic .info claim and the registered libretro.state.cost case
provides:
  - MODE=run-ahead in tests/retroarch/run_retroarch.cmake with enabled and disabled controls
  - the hosted "RetroArch runs ahead with deterministic save states" step and its workflows assertion
  - the libretro.state.cost producer printing the exact envelope and warm p50 timings
  - docs/libretro.md envelope composition and measured cost claim; docs/testing.md host-check sentence
affects: [21-06, 22]
actuals:
  tokens: 5358
  tasks: 2
  commits: 2
  plan_head_before: 33e55bd79728f18858b533f486a05f17e89fc653
  plan_head_after: cd81f20747946f428db663d99bba4e47b428e358
tech-stack:
  added: []
  patterns:
    - A run-ahead capture at frontend frame N equals the runner's frame N+1; the disabled control proves the offset
    - A timing producer prints the measured p50 and asserts only the exact envelope and positive timings
    - A measured cost is a documented claim with a one-shot producer, never a quality.json metric
key-files:
  created: []
  modified:
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/action.yml
    - tests/cmake/workflows.cmake
    - tests/libretro/host.c
    - docs/libretro.md
    - docs/testing.md
key-decisions:
  - "The run-ahead mode is a self-contained early block that returns before the generic modes; it fails on any [Run-Ahead] log line and requires the two runner frames to be distinct so the offset cannot pass vacuously."
  - "The cost producer asserts the exact envelope 3,774,446 and positive p50 values but no microsecond ceiling; the measured 26.1 ms serialize and 26.5 ms unserialize are recorded honestly in docs/libretro.md, including that both exceed the 16.6 ms NTSC budget."
  - "The cost producer lives in tests/libretro/host.c against the production module and reuses schway__clock_ns from runner/clock.c, which the host target already links."
requirements-completed: [REWIND-02, REWIND-01]
coverage:
  - id: A1
    description: "MODE=run-ahead enables run_ahead_frames = 1 with the secondary instance off, requires no [Run-Ahead] log line, and proves the enabled capture equals runner frame 60 while the disabled capture equals frame 59 and differs from 60, with the two runner frames distinct"
    requirement: REWIND-02
    verification:
      - kind: e2e
        ref: "cmake -DMODE=run-ahead -DFRAMES=60 ... -P tests/retroarch/run_retroarch.cmake (exit 0; enabled matched runner 60, disabled matched 59 and differed from 60); python3 tests/retroarch/verify.py distinct runner59.bmp runner60.bmp (exit 0)"
        status: pass
    human_judgment: false
  - id: A2
    description: "The hosted RetroArch job gains the run-ahead step and workflows.cmake requires its name and mode so it cannot be removed silently"
    requirement: REWIND-02
    verification:
      - kind: other
        ref: "cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake (exit 0)"
        status: pass
    human_judgment: false
  - id: A3
    description: "libretro.state.cost loads content, runs a warm frame, asserts the exact envelope 3,774,446 and prints serialize_us and unserialize_us as nearest-rank p50 over 100 frames with both calls succeeding"
    requirement: REWIND-01
    verification:
      - kind: integration
        ref: "build/ci/tests/schwaystation-test-libretro-host build/ci/libretro/schwaystation_libretro.dylib state-cost (serialize_size=3774446, serialize_us=26168, unserialize_us=26506, exit 0); ctest -R '^libretro\\.state\\.cost$'"
        status: pass
    human_judgment: false
  - id: A4
    description: "docs/libretro.md states the envelope composition, the measured p50 with host, date, command, exit status and the 16.6 ms frame-budget comparison, and that state.bytes is the only CI-enforced half with cards excluded; docs/testing.md names the run-ahead gate and the cost producer"
    requirement: REWIND-01
    verification:
      - kind: other
        ref: "grep -n '3,774,446\\|serialize_us\\|unserialize_us\\|16.6 ms' docs/libretro.md; ctest -R '^docs\\.(budgets|api_names)$'"
        status: pass
    human_judgment: false
duration: 3min
completed: 2026-12-14
status: complete
---

# Phase 21 Plan 05: Real-host run-ahead and the measured save/load cost Summary

**RetroArch is proven to run the core one frame ahead with deterministic states on a cheap EXE, and the exact 3,774,446-byte envelope plus its measured save/load cost are documented as the supported claim.**

## Performance

- **Duration:** 3 min
- **Started:** 2026-12-14T07:18:49Z
- **Completed:** 2026-12-14T07:21:26Z
- **Tasks:** 2
- **Files modified:** 6

## Accomplishments

- Added `MODE=run-ahead` to `tests/retroarch/run_retroarch.cmake`: it generates enabled and disabled configs, runs RetroArch at `--max-frames=59` with `gpu_motion.exe`, fails on any `[Run-Ahead]` log line, and compares native 256x240 captures with the runner. The enabled capture equals runner frame 60, the disabled capture equals frame 59 and differs from frame 60, and `verify.py distinct` proves the two runner frames differ.
- Added the `RetroArch runs ahead with deterministic save states` step to `tests/retroarch/action.yml` after the disc screenshot step, and extended the `yaml_job_has(tests/retroarch/action.yml runs ...)` pattern so `workflows.cmake` requires the step name, `gpu_motion.exe` and `-DMODE=run-ahead`.
- Added `libretro.state.cost` to `tests/libretro/host.c`: it loads content, runs a warm frame, asserts the exact envelope `3,774,446 = 32 + 16,656 + 3,757,758`, times `retro_serialize` and `retro_unserialize` over 100 warm frames with `schway__clock_ns`, and prints `serialize_size=`, `serialize_us=` and `unserialize_us=` as nearest-rank p50 values. It requires both p50 values at or above 1 microsecond and no microsecond ceiling.
- Recorded the measured cost in `docs/libretro.md`: envelope composition, `serialize_us=26168` and `unserialize_us=26506` on macOS 26.6.2 arm64 (Apple M5 Pro) on 2026-12-14 from the Release `build/ci` command, exit 0, both exceeding the 16.6 ms NTSC budget, with `state.bytes` named as the only CI-enforced half and cards excluded. Added the host-check sentence to `docs/testing.md` under "Local libretro diagnosis".

## Task Commits

Each task was committed atomically:

1. **Task 1: Hosted run-ahead check with its disabled control** - `a716dce0` (feat)
2. **Task 2: Measured save/load cost producer and docs claim** - `cd81f207` (feat)

## Files Created/Modified

- `tests/retroarch/run_retroarch.cmake` - `MODE=run-ahead` early block with the sips-only BMP helper and both controls
- `tests/retroarch/action.yml` - the run-ahead step
- `tests/cmake/workflows.cmake` - the appended run-ahead assertion segment
- `tests/libretro/host.c` - `state-cost` dispatch, `test_state_cost`, the ascending comparator, and the `runner/clock.h` include
- `docs/libretro.md` - "Measured save and load cost" paragraph
- `docs/testing.md` - the run-ahead and cost-producer sentence

## Decisions Made

- The run-ahead check is a cheap EXE run, not a playable run, and the 9-minute job timeout is unchanged; a hosted changed-head measurement is still required before any timeout change.
- The measured p50 exceeds the 16.6 ms NTSC frame budget (about 26.1 ms serialize and 26.5 ms unserialize), which is recorded honestly rather than hidden; it was not tuned to fit a bound, and no timing metric was added to `quality.json`.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- The recorded Release p50 (26.1 ms serialize, 26.5 ms unserialize) is above the 16.6 ms frame budget. This is a measured result, not a failure: the producer asserts only the exact envelope and positive timings, and the docs state the comparison. Optimising the envelope path is out of this plan's scope.
- The `tests/retroarch/action.yml` change invalidates `quality.json` `ci.critical_path_s.workload_sha256`; the fingerprint must be refreshed from the changed-head hosted run URL, which only a hosted run can establish.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- REWIND-02's real-host run-ahead half is gated and cannot pass vacuously; REWIND-01's measured cost and state-size half is documented. Plan 21-06 adds the one-shot local rewind probe and the supported-claim paragraph.
- Before ship, measure the changed-head RetroArch job and refresh the CI critical-path fingerprint from its run URL; do not widen the 9-minute timeout without that measurement.
- No blockers.

---

*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Self-Check: PASSED

- All 6 modified files and this SUMMARY exist on disk.
- Commits a716dce0 and cd81f207 are ancestors of HEAD.
