---
title: "Let a planning-only push to main skip the heavy matrix"
status: pending
priority: P2
resolves_phase: 23
source: "Phase 23 close-out, main run 49889391213 on d986c4de"
created: 2026-12-16
theme: ci
---

## Goal

Stop paying a full hosted matrix for a `main` push whose own classifier already says it changed no code.

## Context

Every heavy job in `ci.yml` carries this clause:

```
(github.event_name == 'push' && github.ref == 'refs/heads/main')
```

so a push to `main` runs the matrix whatever `changes` classified. Run 49889391213 is the evidence: its
commit `d986c4de` changes only `.planning/STATE.md` and one todo file, `changes` classified it in seconds,
and 10 heavy jobs still started — the same matrix that costs about 97 job-minutes and 85 minutes of wall
clock on a green run. The classifier is already fail-closed (an unreadable or unknown diff yields
`heavy=true`), so this clause only overrides a confident `heavy=false`.

The same clause is deliberate for release commits: `release-ci` is a `workflow_call` and takes its own
branch of the condition, so it does not depend on this one.

## Acceptance Criteria

- A push to `main` whose `changes` job reports `heavy=false` and `release_inputs=false` runs no heavy job,
  proven by a hosted run on a planning-only commit.
- Any code, workflow, fixture, packaging or release path still takes the heavy matrix on `main`; the
  classifier's fail-closed behaviour and the `duplicate_proof` clause are unchanged.
- The required `CI required` aggregate still reports on every push, so branch protection is satisfied.
- The change records the measured job-minutes and wall time it removes, from the run that carries it.

## Implementation

Landed as PR #79 (`badd8caf`): the clause is gone from all eight heavy jobs, and the rollup allows a matrix
skip on a direct main push when `heavy == "false"`. A called run is unaffected because its classifier fails closed (`CALL_REF`
set), so the release lane still takes the full matrix — the route controls assert that as
`called-release`. `tests/cmake/ci_route_controls.cmake` now expects `main-docs-classified-light` and
`main-release-metadata-classified-light` to skip and still pass the rollup, and the rejection case moved to
`main-heavy-skipped-without-proof`.

Still open: the hosted proof. This change is itself a release input, so the merge that carries it takes the
heavy path. Close this todo once a following `.planning/`-only merge to `main` runs no heavy job, and record
that run's URL here.

## Binding

Bind to the same run as todos 053, 056 and 062 — all four touch the routing projection, so one hosted run
re-pins `workload_sha256` for all of them.
