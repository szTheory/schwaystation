---
title: "Make the CI critical-path metric robust to be32 shard variance"
status: pending
priority: P2
resolves_phase: 21
source: "Phase 21 ship, run 49331713573"
created: 2026-12-14
theme: ci
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Keep `ci.critical_path_s` able to detect a real pipeline regression while it is dominated by the `be32` shard's
host-dependent wall time.

## Context

`scripts/ci-critical-path.sh` computes the critical path as the longest chain and uses the slower of `be32 (broad)`
and `be32 (media)`. On unchanged code that shard swings by more than a factor of two: run 49240420552 measured
`be32 (broad)` `Build and test` at 37m59s and `be32 (media)` at 52m13s, while run 49331713573 measured the same
step at 79m13s and 41m9s. The resulting critical path went from 3178 s to 4968 s on the same workload fingerprint
`a6a4e57ff1887272d7aa3ec93b6896a417d29fe956e71ee9a33d043e87bde5f4`, so the 3293 s ceiling rejected a run whose
code was unchanged. Phase 21 raised the ceiling to 5200 s on that evidence, which covers the measured maximum but
leaves little detection power: a genuine regression under roughly 230 s would pass.

The shard is slow because the suite runs under qemu-user on shared hosted runners. Host contention, not the
repository's code, sets its duration.

## Acceptance Criteria

- The metric distinguishes a change in the pipeline's structure or serial waits from `be32` host variance, using
  evidence from at least two runs of the same workload fingerprint.
- Any replacement bound or aggregation is stated in `quality.json` with its producer measurement and run URL, and
  the existing floor still detects a truncated or partially reported run.
- Every required job, case and assertion stays required; the change adds no runner time and does not relax
  `be32` coverage.
- `tests/cmake/quality.cmake` self-tests and the `CI required` route keep their current controls.
- The workload fingerprint is refreshed from the first hosted run that carries the changed script.

## Binding

The script is part of the workload projection, so changing it invalidates `workload_sha256` and needs one hosted
run to re-pin. Bind this to the first phase that changes CI routing or the timing producer; do not change it as
bookkeeping during an unrelated ship.

## Measured since, 2026-12-16

After the be32 rebalance (PR #82) and the timeout headroom (PR #87), the shard has two samples at two
fingerprints:

| Run | `be32 (broad)` | `be32 (media)` | Critical path | Fingerprint |
|---|---|---|---|---|
| 49919984839 | 44.3 min | 52.6 min | 3209 s | `2e258a84…` |
| 49946696744 | 64.7 min | 71.4 min | 4313 s | `80a84fb8…` |

Both passed; the 1.4x swing between them is the same host variance as before, now spread across two shards
instead of concentrated in one.

**The fingerprint moved between those two runs because PR #87 changed two test timeouts.** That is the sharper
problem this todo should also solve: *any* change to the workload projection invalidates `workload_sha256`, and
refreshing it needs a `quality.json` change, which is a root file, which the classifier marks heavy, which costs
a full matrix. So a one-line timeout tweak buys two matrices — one to measure, one to record the measurement.
That is exactly the shape todo 060 fixed for the quality bounds.

**The stored fingerprint on `main` is therefore stale right now** (`2e258a84…` recorded, `80a84fb8…` measured),
so the next run reports "comparison deferred" and the gate silently stops comparing. Refresh it from the run
that carries the fix, and consider whether the fingerprint belongs in the projection at all: if it only guards
against comparing unlike workloads, it could be derived at compare time rather than stored.
