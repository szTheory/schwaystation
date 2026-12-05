---
phase: 19-one-retail-game-plays-locally
plan: "04"
subsystem: testing
tags: [ci, provenance, github-actions, cmake]
requires:
  - phase: 19-01
    provides: CI preflight and inventory checks
provides:
  - PR checkout receipt producer and fail-closed exact-tree proof selector
  - Synthetic API and Git controls for receipt acceptance and rejection
affects: [19-05 Main CI routing]
actuals:
  tokens: 12151
  tasks: 2
  commits: 2
tech-stack:
  added: []
  patterns:
    - Unverified proof returns false so Main retains full CI
    - Route and proof controls run independently
key-files:
  created:
    - scripts/main-ci-proof.sh
  modified:
    - .github/workflows/ci.yml
    - .github/workflows/nightly.yml
    - .planning/REQUIREMENTS.md
    - tests/cmake/ci_route_controls.cmake
    - tests/cmake/workflows.cmake
    - tests/hygiene/tests.cmake
    - tests/policy/tests.cmake
    - tests/policy/inventory.txt
key-decisions:
  - Require exact tree, PR, workflow, run, attempt, artifact and required-job identity; any ambiguity selects full CI.
  - Keep the Phase 19 check-code allowance at its measured combined minimum of 5,458 lines.
requirements-completed: [COMPAT-04]
coverage:
  - id: checkout-receipt
    description: The PR workflow records the exact merge-checkout commit and tree with run and PR identity.
    requirement: COMPAT-04
    verification:
      - kind: integration
        ref: ctest --test-dir build/ci -R '^ci[.](main_tree_proof|classify_policy)$' --output-on-failure --no-tests=error
        status: pass
    human_judgment: false
  - id: main-tree-proof
    description: The production selector accepts matching full-run evidence and rejects missing, stale, malformed or mismatched proof.
    requirement: COMPAT-04
    verification:
      - kind: integration
        ref: tests/cmake/ci_route_controls.cmake through ci.main_tree_proof
        status: pass
    human_judgment: false
metrics:
  duration: 63 min
  completed: 2026-12-05
  status: complete
plan_head_before: c14d8b048b565d6e83ead63e7041146fe8601b79
plan_head_after: 4afd44a05ee858f48dbfac655de9f58e5cfafea9
---

# Phase 19 Plan 04: Exact-tree Main CI proof summary

The PR workflow now emits a bounded receipt for the exact tested merge checkout, and the selector only returns `true` when a current successful full PR run matches the pushed tree and every required job.

## Performance

- **Runtime/model:** Codex / gpt-6-luna
- **Started:** 2026-12-05 04:04 UTC
- **Completed:** 2026-12-05 05:07 UTC
- **Tasks:** 2
- **Files modified:** 9

## Accomplishments

- Added a PR-only receipt producer and a Main proof checker that returns `false` on absent, stale, ambiguous, malformed or mismatched evidence.
- Added synthetic GitHub API and local Git controls that exercise the production helper, including fork heads, run and attempt gaps, artifact integrity, required-job outcomes and both `release_inputs` branches.
- Preserved full CI routing for this plan; Plan 19-05 owns consuming the boolean in Main routing.
- Set the exact combined Phase 19 allowance to 5,458 lines: the existing 4,809 plus 268 helper lines, 276 added proof-control lines, 99 measured roll-up lines and six workflow predicates. Current count is 5,354.

## Task Commits

1. **Produce exact-tree checkout proof** — `9d35c043`
2. **Verify exact-tree provenance with synthetic API controls** — `4afd44a0`

The plan commit count is measured as 2 from `plan_head_before` through `plan_head_after`. The committed diff measured 48,605 characters, or 12,151 estimate tokens at chars/4.

## Evidence

- `cmake --preset ci` — exit 0; configured `build/ci`.
- `ctest --test-dir build/ci -R '^ci[.](main_tree_proof|classify_policy)$' --output-on-failure --no-tests=error` — exit 0; 2/2 passed in 6.96 seconds.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake` — exit 0.
- `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=5458 -P tests/cmake/line_budget.cmake` — exit 0; 5,354/5,458 lines.
- `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` — exit 0.
- Workflow pin and timeout checks — exit 0; 54 pinned uses and 27 timeout entries.
- Policy inventory sorting, POSIX shell syntax check, and scoped `git diff --check` — exit 0.
- `git diff --check origin/main` — exit 0.

No GitHub workflow was triggered. The full `cmake --workflow --preset ci` run is deferred until Plan 19-05 is integrated because that plan changes the same routing controls; this plan's focused verification passed. No hosted proof or Actions timing is claimed.

## Proof boundary and limitation

GitHub's artifact metadata exposes run identity, head SHA, digest and expiry but does not expose a run-attempt field. The checker binds the artifact through its attempt-suffixed name, receipt attempt, creation time after the attempt start, matching run identity and attempt-specific job results. Missing or conflicting evidence returns `false`, preserving the full-CI fallback. No hosted run was used to validate the end-to-end artifact path.

## Deviations from Plan

### Auto-fixed issues

**1. Rule 1 — Fixed repository validation in the receipt producer**

- **Found during:** Task 2 synthetic success control.
- **Issue:** An unquoted slash glob expanded against the working directory, so a valid repository name was rejected by the shell.
- **Fix:** Replaced the test-expression glob with a `case` check and reran the complete synthetic matrix.
- **Files modified:** `scripts/main-ci-proof.sh`.
- **Committed in:** `4afd44a0`.

The first commit hook run also rejected an email-like string in the synthetic Git fixture. The fixture uses an opaque local identity now; the subsequent hygiene hook passed.

## User Setup Required

None.

## Next Phase Readiness

Plan 19-05 can consume the selector's exact boolean. Unverified Main pushes must retain full CI, and the hosted artifact/attempt integration remains unproven until an actual workflow run.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-05*

## Self-Check: PASSED

- Summary and declared output files exist.
- Task commits `9d35c043` and `4afd44a0` are ancestors of the current head.
