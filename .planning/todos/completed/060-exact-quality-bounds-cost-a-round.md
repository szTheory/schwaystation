---
title: "Stop exact quality bounds from costing a CI round on every code change"
status: completed
priority: P1
resolves_phase: 22
source: "Phase 22 ship and PR #70, runs 49405040619, 49414314577, 49424692896, 49611551785"
created: 2026-12-15
theme: ci
---

## Goal

Keep the regression detection these metrics provide while removing the guaranteed extra pipeline that every
binary-changing commit currently pays.

## The problem, measured

`quality.json` stores `floor == ceiling` for `ir_per_frame.testcard`, `ir_per_frame.gpu_motion` and `size.wasm`.
An exact bound means any change that alters the binary or the runner fails the gate, and the correct value can only
be learned from the run that fails. So the shape of every such change is: push → CI measures → gate fails → edit
`quality.json` → push → full pipeline again.

In one session this cost four separate rounds:

| Run | Metric | Measured | Bound | Outcome |
|---|---|---|---|---|
| 49405040619 | `ir_per_frame.testcard` / `.gpu_motion` | 1620429 / 138406492 | 1620392 / 138406455 | failed, +37 each |
| 49405040619 | `size.wasm` | 1049217 | 1013690 | failed |
| 49414314577 | `size.wasm` | 1046800 | 1049217 | failed, below floor |
| 49611551785 | `size.wasm` | pending | 1046800 | failed again after a PBP change |

Each round restarts a pipeline whose critical path is `be32` at 36-82 minutes. The third row is the clearest
evidence that these bounds are not detecting anything: the value moved *down* by 2,417 bytes and still failed,
because the floor is exact too.

## Why the absolute bounds add little detection value

The perf job already gates regressions relatively: it measures the same fixture on the merge base and prints
`perf testcard head=<n> base=<n> delta_bp=<n> verdict=PASS|FAIL` under an unchanged 100-basis-point limit. In run
49405040619 that relative verdict was **0 basis points — PASS** while the absolute gate failed. The absolute bound
did not catch a regression; it caught that the number had changed at all.

`size.wasm` has no relative gate, so its absolute bound is the only check. That one genuinely needs a ceiling —
but it does not need the ceiling to be exact, and it certainly does not need a floor that fails when the module
gets smaller.

## Acceptance Criteria

- A commit that legitimately changes `ir_per_frame` or `size.wasm` by a small amount passes without a second push,
  or the record shows why it cannot.
- A real regression still fails: demonstrate with a deliberately inflated measurement that the gate rejects it.
- The relative perf gate (100 basis points against the merge base) is unchanged, and remains the primary
  regression signal for instructions per frame.
- `size.wasm` keeps a ceiling that rejects real growth; its floor either gains a tolerance or is dropped as a
  truncated-measurement detector that `quality.cmake` already enforces through its positive-integer check.
- The reasons log keeps recording each measured value, so the trend stays visible even when the gate passes.
- Bounds are still never widened without producer evidence: the change is to the *shape* of the bound, not to
  whether a measurement justifies it.

## Binding

Bind this to the next phase that touches CI, alongside todo 053. Do not fold it into a product phase.

## Outcome (2026-12-16)

Landed as PR #71, squash `8aaa72a2`. `ir_per_frame.testcard` is 1604000-1636000, `gpu_motion`
137000000-139800000 and `size.wasm` 1036000-1057000 — about one percent around the last hosted measurement.
`quality_controls.cmake` rejects an exact pair on those three metrics, so the churn cannot return quietly, and
the guard tolerates the supported `unbounded` shape. `state.bytes` stays exact because it is the serialized
contract.

Verified: current values pass, +2 percent fails above the ceiling, a truncated 900000-byte module fails below the
floor, and restoring an exact pair fails the policy test.
