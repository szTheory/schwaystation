---
phase: 21-hosts-save-rewind-and-continue
plan: 06
subsystem: testing
tags: [rewind, run-ahead, libretro, retroarch, quality, docs, ci-fingerprint]
requires:
  - phase: 21-hosts-save-rewind-and-continue
    provides: the deterministic .info claim, the gating run-ahead check and the measured save/load cost from plans 21-01 to 21-05
provides:
  - a recorded one-shot local rewind probe command and exit status, with the paused-screenshot evidence gap
  - docs/libretro.md rewind, run-ahead and netplay-caveat section; docs/testing.md host-check boundary
  - the changed-head CI workload fingerprint and a dated reason in quality.json
  - Phase 21's 5,500-line gate limit enforced and the stale perf and wasm bounds refreshed from hosted producer evidence
affects: [21-ship, 22]
actuals:
  tokens: 1856
  tasks: 3
  commits: 4
  plan_head_before: 2cd0fe196d91c2382792ecb30bfb64e64b7ff3bc
  plan_head_after: 4a3d0389866debbe3dc13ea98a9294938c832a16
duration: 96min
tech-stack:
  added: []
  patterns:
    - A one-shot real-host probe records a command and exit status; an unusable frontend path becomes an exact evidence gap, never a new harness
    - A CI workload fingerprint is copied from the changed-head run's printed value, never recomputed locally
    - Exact quality bounds track a hosted producer measurement with a dated reason and run URL
key-files:
  created: []
  modified:
    - docs/libretro.md
    - docs/testing.md
    - quality.json
    - tests/hygiene/tests.cmake
key-decisions:
  - "The paused rewind probe could capture frame A but the pinned RetroArch 1.22.2 does not flush SCREENSHOT while the paused runloop is not iterating, so captures B and C never appear; the exact failure is recorded in build/frames/rewind-gap.txt rather than inventing another harness."
  - "The documented rewind claim now rests on the measured cost and envelope plus the gating run-ahead check and the in-process save/load tests; the docs state the evidence gap explicitly."
  - "The changed-head run 49240420552 printed workload_sha256 a6a4e57ff1887272d7aa3ec93b6896a417d29fe956e71ee9a33d043e87bde5f4 with a 3178 s critical path inside the unchanged 2249-3293 s bound; the RetroArch host integration step took about 4m16s under its 9-minute timeout."
  - "The hosted gate exposed two stale phase-21 registrations: the hygiene gate budget still used the Phase 19 5,460-line limit while Phase 21 declares 5,500, and the exact perf and wasm bounds were three to five thousand units behind the hosted producer. Both were fixed from producer evidence."
requirements-completed: [REWIND-01]
coverage:
  - id: D1
    description: "A bounded one-shot local RetroArch rewind probe reconciles frames A, B and C, or records an exact NCI evidence gap"
    requirement: REWIND-01
    verification:
      - kind: e2e
        ref: "bash build/ra-rewind/rewind-probe.sh (exit 1; wrote build/frames/rewind-gap.txt); test -f build/frames/rewind-a.bmp || grep -q '^NCI unavailable: ' build/frames/rewind-gap.txt (exit 0)"
        status: pass
    human_judgment: false
  - id: D2
    description: "docs/libretro.md states rewind and run-ahead support, the evidence gap, no hosted rewind gate and no netplay session, and docs/testing.md states the one-shot rewind boundary"
    requirement: REWIND-01
    verification:
      - kind: other
        ref: "cmake --preset ci; ctest --test-dir build/ci -R '^(docs\\.api_names|docs\\.budgets)$' --output-on-failure (exit 0); grep for rewind, no hosted rewind gate, no netplay session and one-shot local command"
        status: pass
    human_judgment: false
  - id: D3
    description: "quality.json ci.critical_path_s.workload_sha256 equals the changed-head run's printed fingerprint with a dated reason naming the literal workload_sha256, the fingerprint and the run URL"
    requirement: REWIND-01
    verification:
      - kind: other
        ref: "changed-head run 49240420552 printed measured=3178 s fingerprint=a6a4e57ff1887272d7aa3ec93b6896a417d29fe956e71ee9a33d043e87bde5f4; quality.json regex check and cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake (exit 0)"
        status: pass
    human_judgment: false
  - id: D4
    description: "The full cmake --workflow --preset ci is green on the final head 4a3d0389"
    requirement: REWIND-01
    verification:
      - kind: integration
        ref: "cmake --workflow --preset ci (exit 0 on head 4a3d0389)"
        status: pass
    human_judgment: false
status: complete
completed: 2026-12-14
---

# Phase 21 Plan 06: Rewind evidence, the host-check boundary and the CI workload fingerprint Summary

**RetroArch rewind and run-ahead support is documented at the strength the evidence carries, the paused-screenshot probe failure is recorded as an exact evidence gap, and the CI workload fingerprint now tracks changed-head run 49240420552 on a fully green local phase gate.**

## Performance

- **Duration:** 96 min
- **Started:** 2026-12-14T07:23:18Z
- **Completed:** 2026-12-14T09:00:00Z
- **Tasks:** 3
- **Files modified:** 4 tracked files (plus the ignored `build/frames/rewind-gap.txt` evidence)

## Accomplishments

- Ran a bounded one-shot local RetroArch 1.22.2 Network Command Interface probe against `build/ci/libretro/schwaystation_libretro.dylib` and `gpu_motion.exe` with rewind enabled, granularity 1 and a 40 MiB buffer. Capture A succeeded; captures B and C did not, because the pinned frontend writes no screenshot while the paused runloop is not iterating after `REWIND`. The exact failure is recorded in `build/frames/rewind-gap.txt` (`NCI unavailable: SCREENSHOT: ...`), and the probe exited 1.
- Added the `## Rewind and run-ahead` section to `docs/libretro.md`: both capabilities derive from the deterministic claim, run-ahead is gated under `tests/retroarch/`, rewind rests on the `libretro.state.cost` p50 values and the 3,774,446-byte envelope, the probe is an evidence gap with no hosted rewind gate, and no netplay session is tested.
- Added the `docs/testing.md` boundary sentence: rewind is a one-shot local command and exit status with no CI test while the run-ahead check under `tests/retroarch/` is gating. The page remains under its 61,440-byte budget (61,268 bytes).
- Refreshed `quality.json` `ci.critical_path_s.workload_sha256` to `a6a4e57ff1887272d7aa3ec93b6896a417d29fe956e71ee9a33d043e87bde5f4` with a dated reason naming the fingerprint, the 3178 s measured critical path and run 49240420552. The bounds stay 2249-3293 s.
- Confirmed the RetroArch host integration step in the changed-head run took about 4m16s (08:11:44Z to 08:16:00Z) under its 9-minute timeout; no timeout change.
- Fixed the hosted gate's stale phase-21 limits from producer evidence: the hygiene `policy.gate_budget` test now enforces Phase 21's declared 5,500-line ceiling, and `quality.json` tracks the run 49238831805 measurements for `ir_per_frame.testcard` (1620392), `ir_per_frame.gpu_motion` (138406455) and `size.wasm` (1013690).
- Opened draft pull request #63 as the measurement vehicle and left it unmerged. The full local `cmake --workflow --preset ci` exits 0 on the final head 4a3d0389.

## Task Commits

1. **Task 1: One-shot local rewind probe** - no tracked commit (task-owned local artifacts only); the command and exit status are recorded above and the evidence gap is in `build/frames/rewind-gap.txt`.
2. **Task 2: Guides state rewind and the host-check boundary** - `940a852d` (docs)
3. **Task 3: CI workload fingerprint and the full phase gate** - `4a3d0389` (chore), preceded by `46ce1c2c` (fix, hosted gate limits) and `593f594c` (chore, retrigger)

**Plan metadata:** the final SUMMARY/STATE/ROADMAP commit follows this file.

## Files Created/Modified

- `docs/libretro.md` - rewind and run-ahead section with the evidence gap and netplay caveat
- `docs/testing.md` - one-shot rewind vs gating run-ahead boundary
- `quality.json` - refreshed workload fingerprint, dated reasons, and the hosted perf/wasm bounds
- `tests/hygiene/tests.cmake` - `policy.gate_budget` uses Phase 21's 5,500-line ceiling

## Decisions Made

- The paused-screenshot limitation is recorded as an exact evidence gap, per the plan's fallback, instead of adding a second harness. REWIND-01's recurring claim is carried by the gating run-ahead check and the in-process save/load tests.
- The fingerprint is copied from the run's printed `ci timing:` line; it is not recomputed locally.
- The RetroArch composite step stays inside its 9-minute timeout (about 4m16s measured), so no timeout change is justified.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Synchronized the hygiene gate budget to Phase 21's 5,500-line ceiling**
- **Found during:** Task 3 (the first hosted changed-head run failed `hygiene`)
- **Issue:** `tests/hygiene/tests.cmake` still registered `policy.gate_budget` with the Phase 19 limit of 5,460, while `.planning/REQUIREMENTS.md` declares Phase 21's ceiling as 5,500 and both workflows and `workflows.cmake` already used 5,500; the producer measures 5,469.
- **Fix:** Changed the registration to `-DLIMIT=5500` and updated its comment.
- **Files modified:** `tests/hygiene/tests.cmake`
- **Verification:** `ctest --test-dir build/hygiene -R '^policy\.gate_budget$'` passes.
- **Committed in:** `46ce1c2c`

**2. [Rule 3 - Blocking] Refreshed the stale hosted perf and wasm bounds from producer evidence**
- **Found during:** Task 3 (the first hosted changed-head run failed `perf` and `wasm32`)
- **Issue:** `ir_per_frame.testcard` measured 1620392 against a 1620389 ceiling, `ir_per_frame.gpu_motion` measured 138406455 against 138406452, and `size.wasm` measured 1013690 against 1008332.
- **Fix:** Set the exact floor and ceiling to those hosted producer measurements and appended dated reasons with the run URL; the same-run relative perf verdicts were 0 basis points.
- **Files modified:** `quality.json`
- **Verification:** `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` exits 0; the next changed-head run (49240420552) passed hygiene, perf and wasm32.
- **Committed in:** `46ce1c2c`

**3. [Process] Retriggered the changed-head run after the PR title check failed**
- **Found during:** Task 3
- **Issue:** The first draft PR title `feat(21): ...` failed `scripts/check-title.sh` because a Conventional Commit scope must start with a letter; the live title was fixed to `feat(hosts): save, rewind and continue`, but `pull_request` runs do not re-evaluate an edited title.
- **Fix:** Pushed the empty retrigger commit `593f594c` so a fresh changed-head run could measure the workload with a valid title.
- **Files modified:** none (empty commit)
- **Verification:** run 49240420496 `title` passed; run 49240420552 was fully green.
- **Committed in:** `593f594c`

---

**Total deviations:** 2 auto-fixed blocking issues plus 1 process retrigger.
**Impact on plan:** The blocking fixes restore the hosted gate to the phase's declared limits and current producer measurements; no plan scope was added.

## Issues Encountered

- The pinned RetroArch 1.22.2 does not flush `SCREENSHOT` while the paused runloop is not iterating, and `REWIND` while paused unpauses the runloop; the intended A/B/C paused sequence therefore cannot complete. This is recorded as the plan's evidence gap rather than worked around with another harness.
- The first changed-head run classified as heavy but failed on the stale hygiene/perf/wasm limits and on the PR title; these were fixed and re-measured (runs 49238831805 and 49240420552).

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- REWIND-01's measured cost, envelope and support claim are documented; the one-shot rewind probe's limitation is recorded as an exact evidence gap with a windows-ledger entry.
- The CI workload fingerprint and the exact perf/wasm bounds now track hosted producer measurements; the draft PR #63 is the measurement vehicle and remains unmerged for the ship step.
- The final head 4a3d0389 passed the full local `cmake --workflow --preset ci`; the ship step should confirm the final-head hosted run is green before merging.

---

*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Gap Closure (2026-12-14)

Plan 21-07 replaced the failed paused-screenshot probe with a counter-oracle probe and proved the rewind
path that this summary originally recorded as an evidence gap. The bounded local run
`python3 -I build/ra-rewind/rewind-probe.py` exited 0 on host
`macOS-26.6.2-arm64-arm-64bit-Mach-O` at `2026-12-14T09:50:59Z`: after pausing the frontend it read the guest
frame counter at `0x80011004` as counter A `57`, sent `REWIND`, and read counter B `56`, a lower value that is
an earlier core state. The recorded sequence is `7,21,57,60,60,59,57,56`. This proves a paused REWIND restores
an earlier guest state; it does not broaden the claim to an unpaused session, a hosted rewind gate or netplay,
none of which is tested. `REWIND-01` therefore stays complete on the strength of this measured decrease plus the
recorded save/load cost and the gating run-ahead check.

## Self-Check: PASSED

- `docs/libretro.md`, `docs/testing.md`, `quality.json` and `tests/hygiene/tests.cmake` exist and contain the recorded changes.
- Commits `940a852d`, `593f594c`, `46ce1c2c` and `4a3d0389` are ancestors of HEAD.
- `build/frames/rewind-gap.txt` begins with `NCI unavailable: SCREENSHOT:`.
- The final-head `cmake --workflow --preset ci` exited 0.
