---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "13"
subsystem: testing
tags: [github-actions, ci-timing, quality-baseline]
requires:
  - phase: 17-a-measured-and-trustworthy-playability-baseline
    provides:
      - Exact PR timing gap and immutable run identity from Plan 17-12
provides:
  - Complete attempt-3 timing evidence and focused BE32 variance handoff
  - Registry-preservation result after the exact comparator rejected the measurement
affects: [phase-17-verification, TUNE-10]
actuals:
  tokens: 7771
  tasks: 2
  commits: 2
  plan_head_before: 31053229c8dbe106f1a15544f2a2e899f544241d
  plan_head_after: 90007f0f0f4ee64335b0f0aa556a3eac8fc51762
tech-stack:
  added: []
  patterns:
    - Exact hosted-attempt evidence recorded as a single JSON line with linked run and job records
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-13-SUMMARY.md
  modified:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-DELIVERY-EVIDENCE.md
key-decisions:
  - "Retained the 2,249–3,293 second bounds and stored fingerprint after the complete 5,048 second result failed the existing comparator."
  - "Left TUNE-10 open and handed off a focused BE32 timing-variance investigation before any further CI request or source change."
requirements-completed: []
coverage:
  - id: D1
    description: "Recorded the exact current-fingerprint attempt-3 route and authoritative hosted timing result."
    verification:
      - kind: integration
        ref: "Plan 17-13 Task 1 embedded evidence assertion; exit 0; run 46176626003 job 141532410988"
        status: pass
    human_judgment: false
  - id: D2
    description: "Preserved the timing registry after the exact comparator rejection and documented the open TUNE-10 handoff."
    verification:
      - kind: other
        ref: "Plan 17-13 Task 2 reconciliation assertion; exit 0; comparator exit 1 as expected"
        status: pass
    human_judgment: false
duration: 105min
completed: 2026-11-29
status: complete
---

# Phase 17 Plan 13: A measured and trustworthy playability baseline Summary

**The complete PR attempt produced a current-fingerprint 5,048-second critical path; the unchanged timing registry rejected it and TUNE-10 remains open.**

## Performance

- **Duration:** 1h 45m total wall time; about 20m active and 84m 27s waiting for hosted CI.
- **Started:** 2026-11-29T21:47:54Z
- **Completed:** 2026-11-29T23:32:42Z
- **Tasks:** 2
- **Files modified:** 3 planning reports; 1 summary created.
- **Runtime/model:** Codex, OpenGSD 1.23.0, `gpt-6-luna` with xhigh reasoning.

## Accomplishments

- Captured the successful exact PR workflow attempt 3 and its authoritative 5,048-second measurement at fingerprint `2d055afd3aecbb64de846d2cc856b43969002fe519753bd3020572303574ba37`.
- Compared the attempt with same-head BE32 evidence: all three attempts passed 694 tests on Ubuntu image `20261122.9.1` with GNU C/C++ 15.2.0; the two complete route measurements were both above the active ceiling.
- Ran the existing comparator, preserved the full registry and its reasons, and left TUNE-10 open for a focused timing-variance follow-up.

## Verification Evidence

| Command or evidence | Exit | Result |
| --- | ---: | --- |
| Fresh PR/run identity, NUL-delimited Git preflight, exact workload diff, and registry comparison | 0 | PR #50 identities and the recorded merge SHA matched; no non-planning workload changes were found. |
| `gh run rerun 46176626003 --repo szTheory/schwaystation` | 0 | One full rerun request; attempt 3 completed successfully. [Run 46176626003](https://github.com/szTheory/schwaystation/actions/runs/46176626003). |
| Attempt-3 paginated job audit and exact `CI required` log retrieval | 0 | 22 jobs, 20 success, only the expected two skips, both required timing steps passed. [Job 141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988). |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5048 -P tests/cmake/quality.cmake` | 1 (expected) | 5,048 is 1,755 seconds above the unchanged 3,293-second ceiling. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | The existing registry schema and bounds validate. |
| Task 1 and Task 2 embedded acceptance assertions | 0 | Hosted evidence matches the APIs/log; the comparator rejection and unchanged registry branch are recorded accurately. |
| `git diff --check origin/main` and exact diff comparison of `quality.json` against commit `11c432d` | 0 | Planning edits are clean; `quality.json` is unchanged. |

Full commands, job and queue timing, lane comparisons, and the sanitized attempt record are in [`17-MEASUREMENT.md`](17-MEASUREMENT.md). No hosted logs were committed.

## Task Commits

1. **Task 1: Obtain and audit the complete current PR timing route** — `9dae755` (`docs(17-13): record complete timing attempt evidence`)
2. **Task 2: Reconcile the exact result and hand off for review and verification** — `90007f0` (`docs(17-13): reconcile timing and preserve open baseline`)

## Files Created/Modified

- [`17-MEASUREMENT.md`](17-MEASUREMENT.md) — attempt 3 route, timing and BE32 comparison evidence; comparator outcome and commands.
- [`17-BASELINES.md`](17-BASELINES.md) — current timing result, unchanged bounds and variance investigation.
- [`17-DELIVERY-EVIDENCE.md`](17-DELIVERY-EVIDENCE.md) — updated TUNE-10 outcome and next scoped action.
- `17-13-SUMMARY.md` — task outcome and verification record.

## Decisions Made

- Kept the 2,249–3,293-second interval and stored fingerprint `453c9901…`; the exact current-fingerprint result was rejected by the existing comparator.
- Made no source or workflow change. The timeout from attempt 2 did not recur, and hosted logs expose no CPU model/load evidence to explain BE32 timing variation.
- Kept TUNE-10 uncompleted. The next action is a focused BE32 timing-variance investigation before another CI request or source change.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

The first read of the exact required-job log could not write GitHub CLI's default local cache in the sandbox. Redirecting that cache to a task-owned temporary directory retrieved the same log, and the acceptance assertion passed. This did not change or repeat the hosted request.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

The phase orchestrator is the next actor. It should perform focused review and fresh Phase 17 verification. TUNE-10 remains open, so this plan does not claim phase completion or authorize ship/release by itself. This worktree did not modify `STATE.md` or `ROADMAP.md`.

## Self-Check: PASSED

- Summary and all three evidence artifacts exist; both task commits are ancestors of this worktree's HEAD.
- Task 1 and Task 2 acceptance assertions passed, including the supported route and expected comparator-rejection branch.
- Plan commit-scope resolution found the task commits; the timing registry still matches commit `11c432d`, schema validation passed, and `git diff --check origin/main` passed.
