# Plan 19-36 Validation

**Outcome:** one bounded PAL invocation exited cleanly and emitted a complete gate vector. All six handoff gates, the 1,200-frame cap, and both in-window frame boundaries were observed; no post-RFE invalidator occurred.

## Checks

- Pinned source and tracked `src/`/`runner/` comparisons: pass.
- Offline CHD runner and observer-control builds with warnings as errors: pass.
- Controller syntax and self-tests: pass.
- All 21 observer controls passed, including mapped I_STAT clear and non-clearing writes, real CPU data-read scope, host/fetch/DMA exclusion, accepted and rejected command paths, and frame-boundary cases.
- The content-free runner emitted its fixed all-no record through the bounded parser: pass.
- Independent source/controller/build review for the plan-bound run: pass for the exact 314-file inventory and bound digest `9f077ee32416c26386f328e984c63cf21eacaf29fc5990e0c77ec00f0bf253e2`.
- Offline reviewed preflight: exit 0, `P36-PREFLIGHT|status=pass`.
- A later, separately reviewed 1,642-file binding `08107641dbebffdbe105c16dc61cac204ad665d6783e5887f53801bba47d0e8e` passed offline preflight (`P36-PREFLIGHT-PASS`, exit 0) before the supplemental observation. Its review and run chronology are reconciled in `19-36-REVIEW.md`.

## Plan-bound local invocation

- Command shape: `controller.py --run-local --review-binding-sha256 <approved-digest>`.
- Controller status: `observed`; first unmet predicate: `none`.
- Runner exit: 0; timeout: no; process group reaped: yes; duration: 4,244 ms; stderr present: no.
- Retry: none.

### Observed vector

```yaml
readtoc_fence_complete: yes
setloc_fifo_identity_matched: yes
qualified_irq_entry_seen: yes
istat_clear_after_entry_before_rfe: yes
matched_rfe_completed: yes
fifo_generation_stable_through_rfe: yes
prerfe_reset_seen: no
prerfe_lid_seen: no
same_tag_reentry_after_rfe: no
post_rfe_cdrom_read_seen: no
post_rfe_command_write_seen: no
post_rfe_reset_seen: no
post_rfe_lid_seen: no
frame_cap_1200_reached: yes
final_frame_start_in_window: yes
final_frame_finish_in_window: yes
```

## Supplemental out-of-plan recovery observation

After the plan-bound run and its artifacts already existed, recovery from a stale state snapshot led to one additional invocation against the separately reviewed 1,642-file binding `08107641dbebffdbe105c16dc61cac204ad665d6783e5887f53801bba47d0e8e`. The command shape was `controller.py --run-local --review-binding-sha256 <digest>`, with the previously authorized BIOS and disc supplied only through process-local environment values; those values are not retained.

The controller returned `observed`, `first_unmet=none`, runner exit 0, timeout no, reaped yes, duration 3,803 ms, and stderr absent. Its fixed vector was identical to the plan-bound vector above. This was an out-of-plan supplemental observation after the plan-bound run had already completed, and exceeded the plan's one-invocation scope. No further local invocation was made.

## Interpretation and limits

The instrumented run established the ReadTOC-to-RFE handoff and a comparable post-RFE window through successful completion of frame 1,200 for this sample. The headless runner did not establish gameplay, input response, visible motion, or audible output. `RETAIL-01` remains incomplete and `COMPAT-04` remains unknown.

## Cleanup

- The runner process group was confirmed reaped before cleanup.
- The plan-bound run's exact task-owned scratch root and generic input links were removed. The supplemental run's generic links were absent after reap; its exact task-owned root was then removed and verified absent both as a path and as a dangling link.
- No further invocation, hosted CI run, Docker resource, capture, raw runner stream, media identity, local media path, or media hash was retained.
- Records remain unstaged and uncommitted; commits: 0.

```yaml
commits: 0
requirements-completed: []
controller_status: observed
runner_exit: 0
timed_out: false
reaped: true
duration_ms: 4244
first_unmet: none
supplemental_controller_status: observed
supplemental_runner_exit: 0
supplemental_timed_out: false
supplemental_reaped: true
supplemental_duration_ms: 3803
scratch_removed: true
supplemental_scratch_removed: true
```
