# Plan 19-38 validation

## Binding and offline gate

- Independent exact-set review: PASS for the 1,903-path file set recorded in `19-38-REVIEW.md`.
- Offline preflight: `python3 -B <P37-root>/controller.py --preflight --review-binding-sha256 <reviewed-file-set-sha256>` — exit 0, `P38_PREFLIGHT|status=pass`.
- The preflight rechecked the pinned source, sealed producer subset, exact build, current file map and review binding. It did not call the input supplier.
- Synthetic controls and the content-free runner path passed in the reviewed P38 task context. No source files were changed.

## One bounded local invocation

Command shape, from the repository root:

```text
P19_38_BIOS_INPUT=<owner-supplied PAL BIOS> P19_38_DISC_INPUT=<owner-supplied Europe CHD> python3 -B <P37-root>/controller.py --run-local --review-binding-sha256 <reviewed-file-set-sha256>
```

Exit status: 0. Local run URL: none.

The controller emitted exactly one valid, fixed `P37` record:

```text
P38|status=observed|runner_exit=0|timed_out=no|reaped=yes|duration_ms=5026|stderr_present=no|cleanup=yes|window_opened=no|window_invalidated=no|frame_cap_1200_reached=yes|final_frame_start_in_window=no|final_frame_finish_in_window=no|ram_retired=no|first_retired_region=none
```

The process group was reaped and the task root and private-link subtree were removed. Cleanup verification was `test ! -e <P37-root> && test ! -L <P37-root>` — exit 0. The controller received only the previously supplied exact local input values through its process environment; the values, paths and media bytes are not recorded here.

## Interpretation

The run reached the 1,200-frame cap, but the observer window never opened. Under the Plan 19-37 interpretation rules, `ram_retired=no` is therefore inconclusive: there is no comparable post-RFE observation window. The record does not establish RAM execution, gameplay, a boot transition, or compatibility. No retry was made.
