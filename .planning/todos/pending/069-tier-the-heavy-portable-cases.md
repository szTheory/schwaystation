---
title: "Tier the heavy portable cases by the fault each can actually catch"
status: pending
priority: P1
resolves_phase: 23
source: "v4.0 close-out CI review; be32-junit-broad artifact of run 49736841180"
created: 2026-12-17
theme: ci
---

## Goal

Cut per-push CI time by moving every heavy case to the narrowest lane that can still catch its fault, and by
converting exploratory work into targeted assertions.

## The curve, measured

`be32 (broad)`'s JUnit artifact, run 49736841180 — 741 cases, 272.4 test-minutes:

| Case | Minutes | Share |
|---|---|---|
| `runner.import.bk2` | 39.7 | 15% |
| `runner.import.pjm` | 25.4 | 9% |
| `fixtures.playable.disc` | 16.6 | 6% |
| `runner.disc.legacy` | 14.2 | 5% |
| `fixtures.playable.controls` | 13.3 | 5% |
| `runner.hashes_file` | 12.7 | 5% |
| `fixtures.playable.repeat` | 11.7 | 4% |
| `spu.fixture` | 9.7 | 4% |
| `libretro.content.legacy` | 7.1 | 3% |
| `runner.audio.hash` | 6.7 | 2% |
| `runner.disc.iohist_cumulative` | 6.4 | 2% |
| `runner.continue` | 5.6 | 2% |
| `fixtures.pad_counter.movies` | 4.9 | 2% |
| `spu.model` | 4.6 | 2% |
| `fixtures.playable.direct` | 4.5 | 2% |

Fifteen cases — 2 percent of the suite — are **183.1 minutes, 67 percent of the time**. The top five alone are
109.2 minutes. And these run in every `portable` lane: `ci`, `asan`, `wasm32`, `nofp` and each of the six build
legs, not only `be32`.

## The question for each case

Not "is it slow" but "which fault does it catch, and in which lanes can that fault occur?"

- The `fixtures.playable.*` family proves the owned guest's frame and audio behaviour. It is the reference the
  import cases compare against. Does it need to run in six build legs, or does one native lane plus `be32` prove
  the same thing?
- `runner.disc.legacy`, `runner.disc.iohist_cumulative`, `spu.fixture`, `spu.model` are behavioural references.
  Same question.
- `runner.hashes_file` writes the cross-lane hash file; it is the one case that must stay in `broad` because it
  produces `hashes-be32`.
- The import cases are todo 068's subject — split first, then re-measure before deciding whether they also need
  tiering.

## Acceptance Criteria

- Each case in the table above has a recorded answer: the fault it prevents, the lanes where that fault is
  possible, and its disposition — split, tier, convert or delete — with the reason.
- No case is removed without naming what now catches its fault, or why that fault is unreachable.
- Fuzzing, vector corpora and any generated-input sweep stay out of the per-push path and run in Nightly or
  locally; any finding from them becomes a targeted assertion.
- A hosted before/after records per-lane wall time and the critical path, and `quality.json`
  `workload_sha256` is refreshed in the same run.
- The `ci` inventory check and the hash-equality comparison still pass; the required job set is unchanged.

## Binding

Do this after todo 068 lands, because splitting changes which cases are heavy and re-measuring once is cheaper
than twice. Bind the tiering to the same run as the `workload_sha256` refresh.
