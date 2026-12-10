# Plan 19-28 Independent Review

## PASS

The independent review found three issues during convergence; each is resolved in the final plan:

- Added system I_MASK CD-ROM bit 2 so aggregate CPU pending from another source cannot be attributed to SetLoc.
- Changed CPU-entry attribution to re-read live CD-ROM I_STAT, system I_MASK, CPU SR source mask, and aggregate pending at the entry hook. Earlier FIFO-head snapshots are descriptive only.
- Required every absent command write to have `accepted=no`, `command_pending=no`, and `interrupt_pending=no`, including unobserved/interrupted gates.

The final structure has two tasks, Plan 19-27 as its dependency, and fixed predicate constraints that preserve the owner-acceptance gate. Privacy, one-run bounds, process-group reap, and exact scratch cleanup are adequate. The phase index lists Plan 19-28 as runnable. It reports existing wave-declaration warnings for older plans; Plan 19-28 itself has no dependency/wave warning.

Independent reviewer: gpt-6-luna/xhigh.
