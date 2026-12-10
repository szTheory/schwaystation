# Plan 19-34 Validation

**Outcome:** bounded run closed safely with `record_invalid`; no P34 vector is available.

## Checks

- Pinned source comparisons: pass.
- Offline CHD runner and both synthetic controls, warnings as errors: pass.
- Controller syntax, parser, route, process-group, bounded-output, and hook-marker checks: pass.
- Independent scratch and controller review: pass.
- Fixed controller preflight: exit 0, `P34-PREFLIGHT-PASS`.

## One local invocation

- Controller result: `record_invalid`.
- Runner exit: 0; timeout: no; process group reaped: yes; duration: 16,615 ms.
- No validated aggregate record was produced. The bounded controller discarded both raw streams and emitted only this safe status; there was no retry.
- An initial interpreter-dispatch attempt failed before controller entry, input lookup, or runner launch. The corrected invocation above was the only run-local controller invocation and the only runner invocation.

## Cleanup and scope

- The exact run root is absent. An inactive task-owned duplicate scratch tree was checked for open files (none) and removed; it contained no generic BIOS/disc input links.
- No task-owned process remains. No source, public diagnostic, compatibility record, or CI/CD change was made. No Docker resource was created.
- The owner-observed RetroArch session remains at the Sony logo; this headless run does not establish gameplay, input response, picture motion, or audible output.
- `RETAIL-01` remains incomplete, `COMPAT-04` remains unknown, Plan 19-06 stays halted, and Plan 19-07 stays gated.

```yaml
commits: 0
requirements-completed: []
controller_status: record_invalid
runner_exit: 0
timed_out: false
reaped: true
duration_ms: 16615
scratch_removed: true
```

## Later recovery observation, outside Plan 19-34

After the workspace had advanced through Plan 19-35 and marked Plan 19-36 ready, a resumed context still pointed at Plan 19-33. Before reconciling that stale checkpoint, one additional invocation of the reviewed P34 controller ran. This observation is outside Plan 19-34's one-run scope and is not counted as its planned result or as a retry under that plan.

- Command shape: process-local authorized inputs plus `python3 "$P19_34_ROOT/controller.py" --run-local --review-binding-sha256 <reviewed-digest>`; controller exit: 0; hosted URL: none.
- Safe result: `observed`; runner exit: 0; timeout: no; process group reaped: yes; duration: 7,244 ms.
- Fixed record: `P34|window_valid=yes|cpu_step_seen=yes|final_cpu_step_seen=yes|final_dma_hold_seen=no|final_backedge_repeated=yes|final_sio_read_repeated=no|final_irq_read_repeated=yes|final_dma_read_repeated=no|final_timer_read_repeated=no|final_gpu_read_repeated=no|final_mdec_read_repeated=no|final_spu_read_repeated=no`.
- The vector establishes a comparable post-RFE window with CPU steps, a repeated backward edge, and repeated IRQ-class reads in the final frame. It does not explain Plan 19-35's uncomparable result, reveal a guest address/value, establish a source defect, or show gameplay.
- The exact task root and dangling-link check passed after the controller reported the process group reaped. No local paths, media identities, raw streams, or captures were retained.

This later observation is supplemental context for Plan 19-36. Plan 19-34's planned result remains `record_invalid`; no requirements are completed.
