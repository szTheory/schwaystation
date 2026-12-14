---
title: "Let the two be32 media tests run concurrently"
status: pending
priority: P2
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
1041.42 s, for a CTest total of 2253.61 s inside a 40m35s job. The reason is one line,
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
- The `ci.critical_path_s` floor is checked against the new, shorter DAG before the change is kept.

## Binding

Bind this to the first phase that already changes CI test topology or the BE32 shard, so the hosted
before/after run is not a separate ship. Do not change it as bookkeeping during an unrelated ship.
