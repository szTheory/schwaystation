---
phase: 21-hosts-save-rewind-and-continue
plan: 07
subsystem: testing
tags: [rewind, libretro, retroarch, nci, evidence, docs, gap-closure]
requires:
  - phase: 21-hosts-save-rewind-and-continue
    provides: the deterministic .info claim, the measured save/load cost and the gating run-ahead check from plans 21-01 to 21-06
provides:
  - a measured local rewind proof: a paused REWIND restored the guest frame counter at 0x80011004 from 57 to 56
  - REWIND-01 reconciled with the proof in REQUIREMENTS.md and a dated gap-closure note in 21-06-SUMMARY.md
  - docs/libretro.md rewind-buffer sizing (eight states, about 40 MiB) and the low-frame-rate run-ahead throughput limit
affects: [21-ship, 22]
actuals:
  tokens: 3868
  tasks: 3
  commits: 2
  plan_head_before: e19da7958e4e49dae166e6e1d283aadeb22e2dcf
  plan_head_after: 4e6a5a67
duration: 8min
tech-stack:
  added: []
  patterns:
    - A guest-memory counter oracle (READ_CORE_MEMORY at 0x80011004) proves rewind without a screenshot flush
    - The pinned NCI VERSION handshake answers with the bare version string, so the probe accepts any non-empty reply
key-files:
  created:
    - build/ra-rewind/rewind-probe.py
    - build/frames/rewind-proof.txt
  modified:
    - docs/libretro.md
    - .planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md
    - .planning/ROADMAP.md
key-decisions:
  - "The rewind oracle is the gpu_motion guest frame counter at 0x80011004, which decreases only when REWIND restores an earlier core state; the measured sequence 7,21,57,60,60,59,57,56 ends with counter B 56 below counter A 57."
  - "REWIND-01 stays complete on the strength of the measured paused-rewind decrease plus the recorded cost and gating run-ahead check; the claim is not broadened to an unpaused session, a hosted gate or netplay."
  - "docs/libretro.md states that rewind needs at least eight 3,774,446-byte states (about 40 MiB), because the 20 MiB default holds only about five envelopes."
requirements-completed: [REWIND-01]
coverage:
  - id: D1
    description: "A bounded local NCI probe proves a paused REWIND restores the guest frame counter to an earlier value, or records the exact evidence gap"
    requirement: REWIND-01
    verification:
      - kind: e2e
        ref: "python3 -I build/ra-rewind/rewind-probe.py (exit 0); build/frames/rewind-proof.txt counter_a=57 counter_b=56 sequence=7,21,57,60,60,59,57,56 pid gone; build/frames/rewind-gap.txt absent"
        status: pass
    human_judgment: false
  - id: D2
    description: "REQUIREMENTS.md REWIND-01 and 21-06-SUMMARY.md match the proof, and ROADMAP.md lists the Wave 6 gap closure"
    requirement: REWIND-01
    verification:
      - kind: other
        ref: "Task 2 automated verify: checked REWIND-01 and Complete traceability match proof exit 0 with counter_b < counter_a; roadmap contains 21-07-PLAN.md (exit 0)"
        status: pass
    human_judgment: false
  - id: D3
    description: "docs/libretro.md states the eight-state rewind buffer requirement, the 20 MiB default shortfall, the ~52 ms run-ahead throughput limit, and cites the measured rewind proof"
    requirement: REWIND-01
    verification:
      - kind: other
        ref: "ctest --test-dir build/ci -R '^(docs\\.budgets|docs\\.api_names)$' (2/2 Passed); Task 3 automated verify greps for rewind_buffer_size, 3,774,446, 20 MiB, eight states, low-frame-rate option, 0x80011004, the probe command, host, date and exit 0 (exit 0)"
        status: pass
    human_judgment: false
status: complete
completed: 2026-12-14
---

# Phase 21 Plan 07: Rewind Evidence Gap Closure Summary

**A bounded local NCI counter-oracle probe proved a paused RetroArch REWIND restores an earlier guest state (frame counter 57 to 56), and the guide now states the eight-state rewind buffer and the ~52 ms run-ahead cost.**

## Performance

- **Duration:** 8 min
- **Started:** 2026-12-14T09:44:00Z
- **Completed:** 2026-12-14T09:52:00Z
- **Tasks:** 3
- **Files modified:** 3 tracked files (plus the gitignored `build/ra-rewind/rewind-probe.py` and `build/frames/rewind-proof.txt`)

## Accomplishments

- Ran a task-owned Python 3 probe against the pinned RetroArch 1.22.2 over the Network Command Interface. It copied the generated `.info` so rewind was enabled, launched the core with a 128 MiB rewind buffer, paused the frontend, and read the `gpu_motion` guest frame counter at `0x80011004`. After `REWIND`, counter B `56` was below counter A `57`; the recorded sequence is `7,21,57,60,60,59,57,56`. The run `python3 -I build/ra-rewind/rewind-probe.py` recorded exit 0 on `macOS-26.6.2-arm64-arm-64bit-Mach-O` at `2026-12-14T09:50:59Z` and left only `build/frames/rewind-proof.txt`.
- Confirmed the recorded child PID is gone, no stale gap file remains, and the probe source contains no status-query literal.
- Appended a dated gap-closure note to `21-06-SUMMARY.md` citing the command, host, date, counter A, counter B and the paused-rewind fact, and marked the Wave 6 gap closure executed in `ROADMAP.md` (phase 21 now 7/7 plans complete).
- Reworked the `docs/libretro.md` rewind paragraph: rewind needs a `rewind_buffer_size` of at least eight states, each the 3,774,446-byte envelope, so about 40 MiB, while the 20 MiB default holds about five; run-ahead is proven for correctness and determinism but its ~52 ms per presented frame save-plus-load cost makes it a low-frame-rate option.
- Replaced the evidence-gap wording with the measured proof and kept the facts that there is no hosted rewind gate and no netplay session tested. Both docs gates pass.

## Task Commits

1. **Task 1: Prove a paused REWIND restores an earlier guest frame counter** - no tracked commit (task-owned `build/` artifacts only). Evidence: `build/frames/rewind-proof.txt`, exit 0.
2. **Task 2: Reconcile REWIND-01 and the 21-06 summary with the probe result** - `f9466ab2` (docs)
3. **Task 3: Document the rewind buffer, the probe evidence and run-ahead throughput** - `4e6a5a67` (docs)

**Plan metadata:** the final SUMMARY/STATE/ROADMAP commit follows this file.

## Files Created/Modified

- `build/ra-rewind/rewind-probe.py` - task-owned standard-library NCI probe with the guest counter oracle
- `build/frames/rewind-proof.txt` - the single outcome file: command, host, UTC date, counter A 57, counter B 56, sequence, child pid, exit 0
- `.planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md` - dated gap-closure note
- `.planning/ROADMAP.md` - Wave 6 gap closure marked executed; 7/7 plans complete
- `docs/libretro.md` - rewind buffer sizing, run-ahead throughput and the measured rewind proof

## Decisions Made

- REWIND-01 remains complete because the probe measured a real counter decrease after a paused REWIND; the claim stays scoped to a paused local probe.
- The counter oracle replaces the failed paused-screenshot approach: screenshots never flushed while paused, but core memory reads do.
- The buffer guidance is stated in states and bytes (eight states, ~40 MiB) so a player can size it, not just as a default.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Accepted the bare version string in the NCI handshake**
- **Found during:** Task 1 (first probe run)
- **Issue:** The pinned RetroArch NCI answers `VERSION` with just `1.22.2`, not a `VERSION ...` line, so the probe's prefix check timed out and wrote a spurious `rewind probe: VERSION: no reply within 15 s` gap.
- **Fix:** The handshake now accepts any non-empty reply as the version answer; a live test confirmed `VERSION -> 1.22.2` and `READ_CORE_MEMORY 80011004 4 -> AE 00 64 00`.
- **Files modified:** `build/ra-rewind/rewind-probe.py` (task-owned, gitignored)
- **Verification:** The re-run recorded `build/frames/rewind-proof.txt` with exit 0 and counter B below counter A; the Task 1 automated verify exited 0.
- **Committed in:** no tracked commit (build artifact)

---

**Total deviations:** 1 auto-fixed (1 bug).
**Impact on plan:** The fix was required before any rewind evidence could be collected; no plan scope was added.

## Issues Encountered

- The pinned frontend's NCI `VERSION` reply format differed from the assumed prefixed line; resolved as above. No status-query command was ever sent or written into the probe.
- RetroArch's Vulkan/audio drivers initialize even with audio disabled; the probe stays bounded and terminates only its own child PID.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- REWIND-01 now rests on a measured local proof plus the recorded cost and the gating run-ahead check; the requirement, historical summary and guide agree.
- The guide gives a player the rewind buffer size and the run-ahead throughput limit.
- No task-owned RetroArch process remains; the proof's recorded PID is gone.

---

*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Self-Check: PASSED

- `build/ra-rewind/rewind-probe.py` and `build/frames/rewind-proof.txt` exist; `build/frames/rewind-gap.txt` is absent.
- Commits `f9466ab2` and `4e6a5a67` are ancestors of HEAD.
- `docs/libretro.md` contains `rewind_buffer_size`, `3,774,446`, `20 MiB`, `eight states`, `low-frame-rate option`, `0x80011004`, counter A `57`, counter B `56`, the host and the date.
- `ctest --test-dir build/ci -R '^(docs\.budgets|docs\.api_names)$'` passed 2/2.
