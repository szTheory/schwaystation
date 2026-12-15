---
title: "Let the two be32 media tests run concurrently"
status: completed
priority: P1
resolves_phase: 21
source: "Phase 21 ship, run 49331713573 be32 job logs"
created: 2026-12-14
theme: ci
---

## Goal

Cut the `be32 (media)` shard's wall time from about 37 minutes to about 20 by removing the stale serialization
of `libretro.input.movies`, without losing the timing capture that motivated it.

## Context

The two-lane BE32 split (todo 052) moved `libretro.host` and `libretro.input.movies` into the media shard. In
run 49331713573 the shard ran them back to back: `libretro.host` 1212.11 s, then `libretro.input.movies`
1041.42 s, for a CTest total of 2253.61 s inside a 40m35s job.

A second sample confirms it on run 49240420552: `libretro.host` 1559.04 s then `libretro.input.movies`
1344.25 s, summing to 2903.29 s against a 2903.37 s CTest total, so the two tests ran strictly sequentially and
the property costs the full second test. That same run shows the build is not a factor: the whole `Build and test`
step ran 08:05:45 to 08:42:44 and the 388-target cross build finished at 08:06:11, leaving 26 s of build before
2193 s of tests on the broad shard. The BE32 critical path is entirely test execution. The reason is one line,
`tests/libretro/tests.cmake:444`: `set_tests_properties(libretro.input.movies PROPERTIES RUN_SERIAL TRUE)`,
whose comment says it was serialized "to capture a full host timing" after runs 43271212007 and 43292417084 hit
an old bound. Nothing in the repository consumes that timing today; `libretro.state.cost` is the current
documented cost producer and it is not this test.

The media shard is not otherwise CPU-saturated: with only two tests and a four-vCPU runner, at most two run at
once, so serialization leaves half the machine idle for 1041 s. The `be32 (broad)` shard in the same run used a
mean of 3.89 of 4 slots, so ctest already parallelizes; only this property prevents it here.

This matters for the critical path whenever `be32 (broad)` is fast: in run 49240420552 broad took 37m59s while
media took 52m13s, so media was the longer lane.

## Acceptance Criteria

- The media shard runs both tests concurrently on a four-vCPU runner, or the record shows why it cannot.
- Both tests still pass under concurrent execution on the hosted BE32 lane, and their assertions, timeouts,
  fixtures and JUnit output are unchanged.
- Any timing claim that actually depended on a clean `libretro.host` run is either preserved by a documented
  producer or shown to have no consumer; the stale comment is removed or corrected.
- The native lanes keep their current behaviour, where the property also forces the movie test to run after the
  other 700 tests.
- One hosted changed-head run measures the media job before and after; the workload fingerprint is refreshed
  from that run because `tests/libretro/tests.cmake` is in the projection.
- The `ci.critical_path_s` floor is checked against the new, shorter DAG before the change is kept. This is not
  a formality: with media at about 26 min the critical path becomes `broad` at about 37 min, and
  `changes 7 + openbios 38 + broad 2220 + hash-equality 9 + ci-required 3` is about 2277 s against a 2249 s
  floor. A fast `broad` run can dip under it, so the floor needs a measured lower value rather than a guess.

## Binding

The owner asked on 2026-12-14 for the cheap CI wins to be taken as soon as they can be, rather than waiting for
a phase that happens to touch CI topology. So this lands as its own small ship immediately after the current
phase's release, before the next phase starts — not folded into an unrelated phase, and not deferred to a phase
that may be months away. It carries its own hosted before/after run and its own `quality.json` floor evidence.

Do not fold it into an unrelated phase as bookkeeping: the before/after measurement has to be attributable.

## See also

- Todo 056 (rebalance the shards) depends on this landing first; together they take the run from about 50 to
  about 28 minutes.
- Todo 053 (critical-path variance) should follow both, since this change moves which shard is the long pole.
- The measured profile this rests on is in `.planning/AUTONOMOUS.md`, "Measured CI profile, 2026-12-14".

## Outcome (2026-12-15)

Landed as PR #67, squash `0b56da83`. The property is now set on every lane **except** the powerpc (BE32) one.

Removing it everywhere first failed on macos-x64 in run 49456485017: `libretro.host` timed out at 360.29 s and
`libretro.input.movies` at 240.09 s, because on native lanes the whole suite runs at once and the two tests
contended with the other 787. That is what the property was protecting, exactly as this todo's own acceptance
criteria anticipated. Keying the property on `CMAKE_SYSTEM_PROCESSOR` keeps every other lane unchanged.

Measured on the BE32 media shard:

| Run | `libretro.host` | `libretro.input.movies` | Shard test time |
|---|---|---|---|
| 49240420552 (before) | 1559.04 s | 1344.25 s | 2903.37 s (= sum) |
| 49448700320 (after) | 855.78 s | 717.96 s | 855.89 s (= max) |

The shard's total now equals the longer test to within 0.1 s instead of the sum of both, which is the proof that
they overlap. Job wall time fell from 2903 s to 1824 s in run 49469726800 and 1046 s in run 49448700320; the
spread is host variance, not the change.

The `ci.critical_path_s` floor moved from 2249 s to 2100 s because `be32 (broad)` became the long pole. That
matters more than expected: `broad` measured 2193, 2160, 3310 and **4898** s across four runs, so the critical
path is now dominated by that lane's variance and the 5200 s ceiling was nearly reached. That is todo 053, and it
makes todo 056 (rebalance tests into the now-idle media lane) the next win.
