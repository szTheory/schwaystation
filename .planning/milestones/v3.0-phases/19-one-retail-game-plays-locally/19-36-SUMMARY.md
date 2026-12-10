---
phase: 19-one-retail-game-plays-locally
plan: "36"
subsystem: diagnostic
tags: [pal, cdrom, cpu, bounded-observation]
requires: [19-35]
provides: [reviewed-p36-gate-vector]
affects: [19-06, 19-07, v3.0-audit]
tech-stack:
  added: []
  patterns:
    - Review-bound offline preflight before local input access
    - Fixed gate vectors with independent frame-boundary evidence
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-36-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-36-VALIDATION.md
    - .planning/phases/19-one-retail-game-plays-locally/19-36-SUMMARY.md
  modified:
    - .planning/phases/19-one-retail-game-plays-locally/19-36-PLAN.md
key-decisions:
  - Keep the single PAL run bounded and do not retry after its valid result.
  - Treat the gate vector as headless diagnostic evidence, not gameplay acceptance.
  - Report gameplay incomplete and compatibility unknown.
metrics:
  duration: Not reliably measured across the resumed recovery context.
  runner_duration_ms: 4244
  supplemental_runner_duration_ms: 3803
  completed: 2026-12-06
  status: complete
actuals:
  tokens: 2401
  tasks: 2
  commits: 0
plan_head_before: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
plan_head_after: 68fe7d135d8d187c28c3ba94d6b8c07f063eb7eb
requirements-completed: []
runtime-model: OpenGSD adaptive executor gpt-6-luna/xhigh; independent reviewer gpt-6-luna/xhigh
---

# Phase 19 Plan 36: Bounded PAL gate vector

One independently reviewed, warnings-as-errors scratch build produced a complete gate vector from a single bounded PAL invocation. The full ReadTOC, SetLoc, qualified IRQ, I_STAT clear, matched RFE, and FIFO-generation handoff passed; the final PAL frame started and finished inside the comparable window.

## Findings

The plan-bound diagnostic observed all six handoff gates, no pre-RFE cancellation, no post-RFE invalidation, and successful completion of frame 1,200 while the comparison window remained open. The run exited 0, was reaped without timeout, and completed in 4,244 ms. The plan-bound invocation was not retried.

## Supplemental out-of-plan observation

During recovery, a stale state snapshot still showed Plan 19-36 ready even though its validation and summary artifacts already existed. Before reconciling those artifacts, a second invocation was run against a separately reviewed 1,642-file binding. It passed that binding's offline preflight and returned the same validated vector, runner exit 0, no timeout, `reaped=yes`, and duration 3,803 ms. This additional invocation exceeded the plan's one-run scope; it is disclosed as out-of-plan evidence and is not counted as the plan-bound result. No further local invocation was made.

An observer defect found during review was corrected before the retail run: frame finish can be reported only when that same frame began inside the window. The parser and plan contract also now permit a handoff that opens after frame 1,200 starts to report start=no and finish=no. Read observation is tied to the real mapped K_READ path inside the CPU data-read wrapper.

## Verification

- The offline CHD runner and observer-control executable built with warnings as errors.
- All 21 observer controls passed, covering gate negatives, generation reuse, exception and second-IRQ cancellation, reset/lid cancellation with a fresh attempt, late frame-window opening, mapped I_STAT operations, CPU read scope, DMA/fetch/host exclusions, command admission, and invalidation events.
- The content-free runner marker passed through the same bounded parser.
- Controller syntax and self-tests, the digest-bound independent review, and offline preflight passed before local input access.
- The plan-bound local invocation returned `observed` with `first_unmet=none`; the supplemental out-of-plan observation returned the same vector. Both records and their distinct review bindings are documented in [19-36-VALIDATION.md](19-36-VALIDATION.md).

## Acceptance limits

This headless run does not establish input-driven gameplay, display motion, or audible output. `RETAIL-01` remains incomplete and `COMPAT-04` remains unknown. Phase 19 and milestone v3.0 remain open.

## Deviations from Plan

The plan's frame-1200 implication was clarified after the independent review found a valid late-open boundary case. A successful final-frame finish now requires an in-window start on that same frame; the parser accepts the valid late-open vector without inferring timing the record does not contain. No product source or public interface was changed.

## Coverage

```yaml
coverage:
  - id: P36-gate-vector
    description: Establish all handoff and frame-boundary predicates from one bounded PAL run.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: The plan-bound run emitted a validated vector with all six handoff gates and cap/start/finish yes, and no invalidators.
        status: pass
    human_judgment: false
  - id: P36-retail-gameplay
    description: Reach input-driven gameplay with visible motion and audible output.
    requirement: RETAIL-01
    verification:
      - kind: e2e
        ref: This headless diagnostic does not establish gameplay, input response, display motion, or audible output.
        status: fail
    human_judgment: true
  - id: P36-compatibility
    description: Establish exact-title compatibility predicates required by COMPAT-04.
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: A gate vector is not gameplay acceptance; compatibility remains unknown.
        status: unknown
    human_judgment: false
  - id: P36-cleanup
    description: Reap the runner and remove task-owned scratch resources.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: Runner group reported reaped=yes; the exact scratch root and generic links are absent.
        status: pass
    human_judgment: false
```

```yaml
commits: 0
requirements-completed: []
controller_status: observed
runner_exit: 0
timed_out: false
reaped: true
duration_ms: 4244
scratch_removed: true
supplemental_controller_status: observed
supplemental_runner_exit: 0
supplemental_timed_out: false
supplemental_reaped: true
supplemental_duration_ms: 3803
supplemental_scratch_removed: true
```

## Self-Check: PASSED

- The independent review attestation and validation report exist.
- The exact task scratch root is absent; the runner group was reaped.
- No task commits were created; `plan_head_before` and `plan_head_after` match.
