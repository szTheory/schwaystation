---
title: "Split the import cases so their independent runs execute in parallel"
status: pending
priority: P1
resolves_phase: 23
source: "v4.0 close-out CI review; runs 49919984839 and 49946696744"
created: 2026-12-17
theme: ci
---

## Goal

Move the CI critical path's floor. Today one test sets it, and no amount of sharding or caching can help.

## The floor, measured

`runner.import.bk2` is a single ctest case that runs the 1501-frame schedule **five times** in sequence:

| Run | Purpose | Depends on |
|---|---|---|
| `native` | reference frame/audio/state hashes | — |
| `imported` | the BK2 drives the same hashes | — |
| `recorded` | an imported run records a replayable movie | — |
| `replayed` | the movie replays to the same hashes | `recorded` |
| `deflate_hashes` | the DEFLATE entry path | — |

Four of the five are independent; only `replayed` consumes an artifact `recorded` produces. Measured under qemu
in run 49946696744, the whole case took **2319.95 s (38.7 min)** on the fast run and over 3360 s on the slow one,
and `be32 (media)` — 71.4 minutes that run — is the CI critical path with this case as its floor. `runner.import.pjm`
has the same shape with four runs.

Splitting the independent runs into separate ctest cases puts them on the shard's four vCPUs at once. Predicted
`be32 (media)`: about 71 minutes down to the low twenties, with `be32 (broad)` unchanged.

## Design

- One ctest case per run, each invoking the existing Python program with a `PHASE` argument, writing its
  artifact into a shared `OUT` directory.
- Ordering only where it is real: `runner.import.bk2.replay` declares `FIXTURES_REQUIRED` on the case that
  writes the movie, so ctest runs the producer first and the replay concurrently with everything else.
- A final `runner.import.bk2.compare` case asserts the equality the single case asserts today — native,
  imported, recorded and replayed hashes identical — and requires all four producers.
- The refusal cases stay where they are: they run one frame and cost seconds.

## Acceptance Criteria

- Every assertion the current `runner.import.bk2` and `runner.import.pjm` cases make still exists, in a named
  case, and the comparison case fails if any producer's artifact is missing — a skipped producer must never
  look like a pass.
- `tests/runner/inventory.txt` stays sorted and every new case is registered; the `ci` inventory check passes.
- The hosted changed-head run records both shard wall times and the critical path before and after, and
  `quality.json` `workload_sha256` is refreshed from that run — in the same run, because the projection changes.
- If the split does not shorten the shard by at least a quarter, record why and revert rather than keeping the
  extra cases.

## Binding

Bind it to the first CI change after the fingerprint question in todo 053 is settled; both touch the workload
projection, so doing them in one run re-pins the fingerprint once instead of twice.
