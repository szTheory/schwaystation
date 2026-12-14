---
title: "Rebalance the be32 shards once the media lane stops serializing"
status: pending
priority: P2
resolves_phase: 22
source: "Phase 22 ship, run 49240420552 be32 job logs"
created: 2026-12-14
theme: ci
---

## Goal

Keep the `be32` lane balanced after todo 054 removes `RUN_SERIAL`, so the shard that becomes the critical path is
the one that is closest to full CPU utilisation rather than the one carrying the most wall time.

## Context

The measured split in run 49240420552 is exact:

| Shard | Tests | CTest wall | Detail |
|---|---|---|---|
| `be32 (broad)` | 727 | 2193.02 s (36.6 min) | mean 3.89 of 4 vCPUs |
| `be32 (media)` | 2 | 2903.37 s (48.4 min) | `libretro.host` 1559.04 s **then** `libretro.input.movies` 1344.25 s |

1559.04 + 1344.25 = 2903.29 s against a 2903.37 s total: the two tests ran strictly back to back, so
`RUN_SERIAL` is costing the full 1344 s. The build is not a factor — the whole `Build and test` step ran
08:05:45 to 08:42:44 and the 388-target cross build finished at 08:06:11, so 26 s of build precedes 2193 s of
tests. The critical path is entirely test execution.

After todo 054, media becomes about 1559 s (26 min) and broad stays 2193 s (36.6 min), so `broad` becomes the
critical path and the two heavy tests hold only 2 of the 4 vCPUs for 26 minutes. That idle half is free capacity:
moving tests out of `broad` and into `media` shortens the critical path without adding a runner. Absorbing all of
it would put both shards near 26 minutes, taking the run from about 50 minutes to about 28.

The shard variance is large enough that a static split needs care: across three successful runs `broad` measured
36, 36 and 72 minutes while `media` measured 38, 38 and 52. Prefer a deterministic split over test-name order
over a hand-tuned list, and keep the two heavy tests alone in one shard.

## Acceptance Criteria

- The `be32` shards are split deterministically and both finish within a few minutes of each other on a normal
  run, or the record shows why the split cannot be improved.
- `libretro.host` and `libretro.input.movies` keep running concurrently in their own shard; no test is dropped,
  renamed, weakened or given a shorter timeout.
- One hosted changed-head run records both shard wall times before and after, and the `ci.critical_path_s`
  ceiling is re-checked against the shorter DAG.
- The workload fingerprint is refreshed from that run because the shard selectors are part of the projection.

## Binding

Bind this to the phase that first changes the BE32 shard topology, immediately after todo 054 lands, so the
before/after measurement is one hosted run rather than a separate ship.
