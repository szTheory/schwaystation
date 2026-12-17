---
title: "Rebalance the be32 shards once the media lane stops serializing"
status: completed
priority: P2
resolves_phase: 22
source: "Phase 22 ship, run 49240420552 be32 job logs"
created: 2026-12-14
theme: ci
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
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

Todo 054 landed as PR #67 (`0b56da83`) and the measurements below are post-change:

| Run | `be32 (broad)` | `be32 (media)` | Critical path |
|---|---|---|---|
| 49240420552 (before) | 2193 s | 2903 s | media, 2903 s |
| 49448700320 (after) | 3310 s | 1046 s | broad, 3310 s |
| 49469726800 (after) | **4898 s** | 1824 s | broad, 4898 s |

Media is no longer the long pole, which was the goal. But `broad` has now measured 2160, 2193, 3310 and 4898 s
across four runs — a 2.3x spread — and at 4898 s it sits close to the 5200 s `ci.critical_path_s` ceiling. So the
critical path is now dominated by `broad`'s host-dependent wall time rather than by any fixed cost, which is todo
053's problem arriving in force.

That makes the rebalance more valuable than when it was written, and it is still nearly free: media holds only 2
of 4 vCPUs for its whole run, so tests moved out of `broad` use idle capacity with no extra runner. Prefer a
deterministic split over test-name order over a hand-tuned list, and keep the two heavy tests alone in one shard.
Because `broad` is the variable lane, the split should also be measured over at least two hosted runs before its
bounds are trusted.

Measured again after phase 23, in run 49749958344: `be32 (broad)` 85.5 min against `be32 (media)` 23.6 min, so
about 62 minutes of media capacity is idle. Broad's JUnit artifact reports 741 cases and 272.4 min of test time;
the cases to move first are the two import cases (65.1 min) and the four `fixtures.playable.*` cases (46.1 min),
which is about 111 minutes of work — roughly 34 minutes of broad's wall time at its measured parallelism. Both
shards already run the same qemu lane, so the move costs nothing.

## Implementation

The media selector now matches the two `libretro` cases plus every `runner.import.*` and
`fixtures.playable.*` case — 14 tests, verified against the real test names — and `broad` excludes exactly
that pattern, so the partition stays exact and the `hash-equality` merge still checks the union against the
whole portable inventory. `runner.hashes_file` stays in `broad`, which is the only shard that uploads
`hashes-be32`, so the hash comparison is unchanged. `RUN_SERIAL` is already off on the powerpc lane, so the
moved cases run concurrently there.

Predicted from the measured split: broad drops about 111 of its 272.4 test-minutes (roughly 49 minutes of wall
at 3.3x), media rises to about 42 minutes with `runner.import.bk2` as its longest single case, so the critical
path should fall from 85 to about 50 minutes. The hosted changed-head run decides whether that holds; record
both shard wall times and the critical path from it.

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

## Result

Landed as PR #82 (`46df392f`). Measured on run 49919984839, the first changed-head run under the new split:

| Shard | Before (49749958344) | After (49919984839) |
|---|---|---|
| `be32 (broad)` | 85.5 min | 44.3 min |
| `be32 (media)` | 23.6 min | 52.6 min |
| Whole-run critical path | ~5100 s | 3209 s |

The pole moved from broad to media, as predicted; the magnitude missed, because `runner.import.bk2` alone is
39.7 minutes and now sits entirely in media. Media is the next target: splitting the two import cases across
the shards is the obvious lever. The 2100-5200 s bounds are unchanged — one sample at a new fingerprint is not
evidence for tightening, and todo 053 owns that.
