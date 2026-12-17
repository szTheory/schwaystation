---
id: SEED-261216-subsystem-routing
status: dormant
planted: 2026-12-16
planted_during: milestone v4.0 close-out, CI efficiency review
trigger_when: the CI critical path is short enough that per-lane cost, not wall clock, becomes the constraint, or a phase touches only docs/tests and still pays for every lane
scope: medium
---

# SEED-261216: Route heavy lanes by the subsystem a change can actually affect

## Why This Matters

Today `changes` classifies a diff as heavy or light, and a heavy diff runs every lane: six build legs, `asan`,
`wasm32`, `nofp`, `gpu-reference` and `be32`. That is the right default — every lane proving every commit is
why the suite catches cross-platform faults — but it also means a change to `docs/` plus `tests/` still builds
and runs the WASM module and the full ASan suite.

The measured cost, from run 49919984839 (the be32 rebalance's own PR, which touched `.github/workflows/ci.yml`,
`tests/cmake/workflows.cmake` and two todo files):

| Lane | Duration | Could the change have affected it? |
|---|---|---|
| `wasm32` | 11.6 min | the module links `runner/import.c`; a workflow edit cannot change its bytes |
| `asan` | 21.4 min | no |
| `be32` | 44–53 min | the shard selectors changed, so yes here — but not for most changes |

None of these is on the critical path once the be32 rebalance lands, so this buys **Actions cost, not wall
clock**. That is why it is a seed and not a todo.

## The Shape It Would Take

`scripts/classify-changes.sh` already parses every path and emits several booleans. Extend it with per-lane
inputs — `touches_wasm`, `touches_asan_relevant`, `touches_runner`, `touches_core` — and let each heavy job's
`if:` consult its own, keeping `heavy` as the outer gate. The classifier is fail-closed, so an unreadable diff
keeps every lane.

## What Must Stay True

- Any path the lane's artifact or tests actually cover still selects that lane. A miss here is a silent
  coverage hole, which is worse than the cost saved.
- `CI required` keeps its exact dependency set and still rejects an unexplained skip; `ci_route_controls.cmake`
  gains a case per new lane input.
- The release lane (`release-ci`) stays unconditional: its classifier already fails closed on `CALL_REF`.

## Why Not Now

The critical path is the feedback loop; Actions cost is not, and this milestone's measured wins (routing fix,
be32 rebalance) were both wall-clock wins. Revisit when a phase's work is genuinely cost-bound, or when a
docs-plus-tests change paying for the WASM lane becomes annoying enough to matter.

## Measured addition, 2026-12-17

The allowlist is narrower than it looks. `scripts/classify-changes.sh` treats only `.planning/*`,
`docs/testing.md` and `docs/maintaining.md` as light; **every other `docs/*` page makes a change heavy**. So a PR
that edits `docs/embedding.md` or adds a new page runs the full matrix — 70 minutes for prose that cannot alter
the build.

The one thing those pages can break is `docs.budgets` and `docs.api_names`, both seconds. Routing a docs-only
diff to just those two, plus the required aggregate, would take such a PR from ~70 minutes to about two.
