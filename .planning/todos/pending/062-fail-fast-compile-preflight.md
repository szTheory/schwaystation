---
title: "Stop a broken build from running the whole matrix"
status: pending
priority: P2
resolves_phase: 23
source: "Phase 23 ship, run 49700558388 nofp job timings and run 49705045874 wasm32 failure"
created: 2026-12-16
theme: ci
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Report a compile or configure failure in minutes instead of letting every heavy lane discover it
independently.

## Context

In run 49700558388 a GCC-only `-Wformat-truncation` error surfaced in `nofp` 13 seconds after that job
started. Nothing stopped the other 22 jobs: the run still took 23.5 minutes of wall clock and 96.7
job-minutes to report one line of compiler output. The same shape recurred in run 49705045874, where the
`wasm32` size check failed about two minutes in and the matrix ran to completion anyway.

GitHub Actions cannot cancel sibling jobs when one fails, so the only lever is ordering: a job that does the
cheap part first and gates the rest.

## Acceptance Criteria

- A compile-only job — configure plus build on one Linux GCC lane, no tests — runs before the heavy matrix
  and the matrix declares `needs:` on it.
- A broken build fails the run in single-digit minutes, measured on a deliberately broken head.
- The added wall time on a green run is measured and stated; if it exceeds about five minutes, run it
  alongside `changes` and `openbios` rather than after them.
- The preflight adds no test execution and removes no case from any lane, so the inventory, the hash-equality
  check and every existing gate stay exactly as they are.
- `quality.json` `ci.critical_path_s` is refreshed from the measuring run, since the projection changes.

## Binding

Bind to the same run as todos 053 and 056 — all three change the routing projection, so one hosted run
re-pins `workload_sha256` for all of them. Do not land this alone during an unrelated ship.

## Widened, 2026-12-17: cheap signal must gate expensive work

The current graph starts the expensive lanes after `changes` (7 s) and `openbios` (38 s). **Nothing depends on
`hygiene` (70 s) or `title` (5 s)**, so a repo-check failure still lets the whole matrix run to completion.

| Job | Cost | Gates today | Should gate |
|---|---|---|---|
| `changes` | 7 s | everything | everything |
| `openbios` | 38 s | build, asan, be32, wasm32 | same |
| `title` | 5 s | nothing | the matrix |
| `hygiene` | 70 s | nothing | the matrix |
| compile-only preflight | ~4–5 min | nothing yet | the matrix |

The rule this todo should enforce: **every cheap static check completes before any expensive lane starts**, and a
compile-only preflight sits between them. Serialising the cheap tier costs about 70 seconds on a green run and
can save an hour on a red one — the failure that costs most is the one discovered by 23 jobs at once.

Watch the coupling: `hash-equality`'s `needs: [changes, build, be32, wasm32]` is asserted verbatim by
`tests/cmake/workflows.cmake:80`, so any change to that list needs the control updated in the same commit, and
`ci-required`'s dependency set must keep matching its rollup.
