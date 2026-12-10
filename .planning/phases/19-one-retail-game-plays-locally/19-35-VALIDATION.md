# Plan 19-35 Validation

**Outcome:** one bounded PAL run closed safely with `uncomparable_window`; no activity vector is available.

## Checks

- Source pin and tracked `src/`/`runner/` comparisons: pass.
- Offline dependency archive pin and stamp: pass after correcting the controller's stale cache-path expectation.
- Hook markers, controller syntax, parser fixtures, route checks, output-flood controls, process-group cleanup, observer controls, and real-bus controls: pass.
- Offline CHD runner and bus-control build with warnings as errors: pass.
- Independent scratch/controller review: pass. The final review file-set digest matched the controller preflight binding digest.
- The first fixed preflight failed closed on the archive-path and C string-marker expectations; it did not access local inputs. Both expectations were fixed and independently re-reviewed before the final preflight.
- Final preflight: exit 0, `P35-PREFLIGHT-PASS`.

## One local invocation

- Controller status: `uncomparable_window`.
- Runner exit: 0; timeout: no; process group reaped: yes; duration: 15,245 ms; stderr present: no.
- No validated P34 activity vector was emitted. The fixed marker does not identify which handoff/window gate failed. The raw streams were discarded and there was no retry under this plan.

## Cleanup and scope

- The exact task scratch root is absent, including as a dangling link. The controller reported `reaped=yes`; it removes the root only after the child group is reaped.
- No production source or public diagnostic changed. No CI run or Docker resource was created.
- No local path, private file name, media bytes, capture, raw stdout/stderr, or asset hash is retained.
- `RETAIL-01` remains incomplete; `COMPAT-04` remains unknown. Phase 19 and v3.0 remain open.

```yaml
commits: 0
requirements-completed: []
controller_status: uncomparable_window
runner_exit: 0
timed_out: false
reaped: true
duration_ms: 15245
scratch_removed: true
```
