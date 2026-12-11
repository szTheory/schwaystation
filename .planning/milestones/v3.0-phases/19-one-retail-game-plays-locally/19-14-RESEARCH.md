---
phase: 19-one-retail-game-plays-locally
plan: "14"
updated: 2026-12-05
---

# Plan 19-14 research: bounded BIOS-disc trace

## Observed gap

The owner’s latest RetroArch screenshot still shows the Sony startup logo after the ReadTOC repair. The owner
reports that the intro chime/music plays but the title does not progress into gameplay. This confirms the same
retail boot failure; it does not identify the next command or hardware block. No screenshot or raw commercial
output is retained here.

## Existing diagnostic surface

- `include/schwaystation.h` exposes `SCHWAY_RUN_TRACE`, `schway_trace` and `schway_get_trace`.
- `docs/embedding.md` documents an instance-owned 4,096-record ring populated by `schway_run`; the records
  are not part of machine state or hashes. `schway_run_frame` does not trace.
- `runner/main.c` and `docs/runner.md` expose `--trace first-fault` only for `--exe`; the current CLI rejects
  the option for a normal `--bios --disc` run. `runner/trace.c` already formats the bounded trace tail.
- Plan 19-13 records that its temporary aggregate trace harness exited 139 before producing evidence. Do not
  repeat that harness. Its generated-disc comparison established no post-ReadTOC command or sector result.

## Recommended scope

Extend the maintained runner’s existing trace option to an explicitly frame-bounded BIOS-disc run. The opted-in
route should use the existing trace API and formatter, emit a tail at the requested frame cap, and leave ordinary
BIOS runs unchanged. Do not assume commercial RAM contains the project’s fixture mailbox or classify reaching
the cap as a mailbox hang. Test the route using the existing authored disc and approved public BIOS fixture, and
compare traced and untraced frame/audio results. Then use the runner locally with the owner-authorized BIOS and
selected disc, redirecting raw trace output to a task-owned temporary directory.

## Limits and handling

The trace is a bounded tail, so absence of an event in it does not prove that event never occurred earlier. The
tail can contain firmware or game instructions and values; analyze it locally, retain only safe device-level
aggregate findings, and remove the raw output. Do not expose private paths, screenshots, BIOS/disc bytes, opcodes,
register values or raw trace lines. A candidate device seam needs an authored-input reproduction before any
subsystem repair is planned. If the tail gives no useful signal, keep the cause unknown and report the missing
signal rather than extending the run or creating another harness.

## Sources

- `include/schwaystation.h`: public trace flags, record shape and retrieval API.
- `docs/embedding.md` and `docs/runner.md`: trace capacity, traced execution boundary and runner option contract.
- `runner/main.c`, `runner/trace.c`: CLI validation and existing formatter.
- `.planning/phases/19-one-retail-game-plays-locally/19-13-SUMMARY.md`: ReadTOC result and failed temporary harness.
- Owner-provided RetroArch screenshot and report, 2026-12-05; used ephemerally.
