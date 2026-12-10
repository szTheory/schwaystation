---
id: SEED-261210-load-scheduler-sync
status: dormant
planted: 2026-12-10
planted_during: Phase 19 re-pin blocker diagnosis
trigger_when: the next phase that changes the frame boundary, the GPU beam, or the scheduler after content load
scope: small
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261210: The GPU beam is frozen until the guest's first device access

## Why This Matters

`schway_create` and `schway_set_profile` compute the scheduler's next deadline while no content is loaded, so the
deadline holds no GPU beam event. `schway_load_bios` and `schway_load_exe` set `exe_loaded` without a scheduler
sync. Until the guest's first device access recalculates the scheduler, `schway_run_frame` advances up to one full
field per call without the beam moving, so those calls stop on `SCHWAY_STOP_BUDGET` and complete no frame.

Measured on the owned playable fixture (BIOS-disc boot, NTSC-U): the first three host calls each ran 566,221
cycles and stopped on BUDGET at frame 0 before the beam started. The same three calls appear in the Phase 18-era
core (commit `82d5073c`), so this predates Phase 19.

## Why It Was Not Fixed Here

A local fix (`schway__sched_sync` after `exe_loaded` in both load paths, and after `exe_loaded` in `power_on`)
makes the first frame end at the field wrap, but it shifts the boot frame timeline. The Phase 18 RetroArch host
integration's fixed offsets (`INPUT_FRAME_OFFSET=2`, `CAPTURE_FRAME_OFFSET=1`, `VIDEO_INDEX_OFFSET=2`) were tuned
against the frozen beam, so the fix has to be paired with a re-derived alignment and a re-run of the retail
session. That is larger than the re-pin it would have blocked.

## What This Does Not Establish

The frozen beam has not been measured against a real console boot. Treat the fix as an accuracy change with its
own evidence, not as a cleanup.
