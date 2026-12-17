---
title: "Add a local compatibility sweep that reports a ladder, not a boolean"
status: pending
priority: P2
resolves_phase: 23
source: "CROSS-PROJECT-LESSONS items 1-2, audited 2026-12-17"
created: 2026-12-17
theme: compat
---

## Goal

Know how far real programs get, in one pass, without committing titles or bytes.

## Acceptance Criteria

- `scripts/compat-sweep.sh`: one process per program, per-program timeout, throwaway save dir.
- Prints counts per rung — `refused(reason) > admitted > video > non-uniform > audio > responds to input >
  playable` — and a first-fault histogram for the refusal reasons.
- Counts only. No titles, paths or bytes in the output, and never in CI.
- A `--self-test` with synthetic programs proves each rung and the refusal grouping.

## Binding

Run it before planning any compatibility work; fold its first-fault histogram into the next milestone's
priorities. Do not turn it into a gate — it reads the owner's library.
