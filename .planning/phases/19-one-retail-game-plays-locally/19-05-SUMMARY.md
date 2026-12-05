---
phase: 19-one-retail-game-plays-locally
plan: "05"
subsystem: ci
tags: [github-actions, ci-routing, cmake, jq]
requires:
  - phase: 19-04
    provides: exact tested-tree PR proof and fail-closed Main proof checker
provides:
  - Exact-proof-gated duplicate Main matrix routing
  - Production CI required roll-up controls for every dependency and allowed skip route
affects: [ci-workflows, maintainer-guidance, repository-check-budget]
actuals:
  tokens: 10216
  tasks: 2
  commits: 4
tech-stack:
  added: []
  patterns:
    - Extract and execute the production roll-up expression against synthetic needs data
    - Treat absent or ambiguous route outputs as a full-matrix decision
key-files:
  created: []
  modified:
    - .github/workflows/ci.yml
    - .github/workflows/nightly.yml
    - .planning/REQUIREMENTS.md
    - .planning/todos/completed/001-ci-required-gate.md
    - docs/maintaining.md
    - tests/cmake/ci_route_controls.cmake
    - tests/cmake/workflows.cmake
    - tests/hygiene/tests.cmake
    - tests/policy/inventory.txt
    - tests/policy/tests.cmake
key-decisions:
  - "Only a successful exact full PR proof for the same tested tree may skip duplicate Main matrix jobs."
  - "Keep the actual QUALITY_CI_ROLLUP expression under test and require its complete dependency key set."
  - "Use the measured 5,460-line Phase 19 ceiling; preserve TODO-027, TODO-028 and TODO-051 separately."
requirements-completed: []
coverage:
  - id: D1
    description: "Only an exact successful full PR proof can skip duplicate Main matrix work; all direct or unverified Main pushes retain the full matrix."
    verification:
      - kind: unit
        ref: "ctest --test-dir build/ci -R '^ci[.](main_tree_proof|classify_policy|required_rollup)$' --output-on-failure --no-tests=error"
        status: pass
      - kind: integration
        ref: "cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake"
        status: pass
    human_judgment: false
  - id: D2
    description: "CI required validates every expected dependency result and permits only route-specific skips."
    verification:
      - kind: unit
        ref: "ci.required_rollup in the focused CTest run; production expression extracted from ci.yml"
        status: pass
      - kind: integration
        ref: "cmake --workflow --preset hygiene"
        status: pass
    human_judgment: false
duration: 39min
completed: 2026-12-05
status: complete
plan_head_before: 2bfc8f83c8b4228cd1e769082822fc41bf220f46
plan_head_after: 70d49bad1b3ef51c2127a7f18313fc15cf063c0c
---

# Phase 19 Plan 05: Fail-closed Main CI routing summary

**Main skips duplicate matrix jobs only after the exact tested-tree PR proof succeeds, while every other Main push keeps full CI.**

## Performance

- **Runtime/model:** Codex / gpt-6-luna xhigh
- **Started:** 2026-12-05T05:19:36Z
- **Completed:** 2026-12-05T05:58:50Z
- **Active duration:** 39m14s total; Task 1 12m22s, Task 2 about 24m35s
- **Tasks:** 2
- **Files modified:** 10

## Accomplishments

- Main matrix jobs skip only when the direct push is to `main` and the `changes` job has a successful exact-tree proof. Missing or ambiguous classifier and proof outputs select the full matrix, including documentation-only and release-metadata Main pushes.
- Preserved normal PR and called Release matrices, hygiene, and the always-run required check. The required roll-up now checks the exact 14 dependency keys and rejects missing, malformed, failed, cancelled, or unexplained skipped results.
- Added `ci.required_rollup`, which extracts and runs the actual marked `QUALITY_CI_ROLLUP` shell block with fixtures and mutation controls. Each focused CTest mode (`classify_policy`, `main_tree_proof`, `required_rollup`) ran once in the final focused invocation.
- Folded TODO-001 into the completed list. TODO-027, TODO-028 and TODO-051 remain separate and unchanged.
- Updated maintainer guidance to explain the proof boundary, full fallback, hosted-only artifact handoff, and that the duplicate Main route does not establish a speedup.

## Task Commits

1. **Route exact-proof Main matrix work** — `8f0c8e3c` (`feat`)
2. **RED: production roll-up route controls** — `36346f63` (`test`)
3. **GREEN: enforce exact roll-up routes and document them** — `fcd9c864` (`feat`)
4. **Move TODO-001 into completed** — `70d49bad` (`docs`)

Measured plan commits: 4 from `2bfc8f83c8b4228cd1e769082822fc41bf220f46` through `70d49bad1b3ef51c2127a7f18313fc15cf063c0c`. The committed diff measured 40,864 characters (10,216 estimate tokens at chars/4).

## Verification

- `cmake --preset ci` — exit 0.
- RED check, before roll-up implementation: `ctest --test-dir build/ci -R '^ci[.]required_rollup$' --output-on-failure --no-tests=error` — exit 8 as expected; the production roll-up rejected the proven duplicate-Main success route.
- Final focused checks: `ctest --test-dir build/ci -R '^ci[.](required_rollup|main_tree_proof|classify_policy)$' --output-on-failure --no-tests=error` — exit 0, 3/3 passed in 9.30s; each mode ran once in this invocation.
- `cmake --workflow --preset hygiene` — exit 0, 22/22 passed; repository-tree hygiene took 68s.
- `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` — exit 0.
- `actionlint -shellcheck= -pyflakes= -ignore 'label "ubuntu-26\.04(-arm)?" is unknown' -ignore 'unexpected key "queue" for "concurrency" section' .github/workflows/ci.yml .github/workflows/release.yml .github/workflows/nightly.yml` — exit 0.
- `act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase19-05/act-cache -P ubuntu-26.04=catthehacker/ubuntu:act-latest -j changes -W .github/workflows/ci.yml pull_request` — exit 0; route only. It does not populate proof outputs or establish hosted artifact and permission behavior.
- `git diff --check origin/main` — exit 0.

No hosted workflow was triggered. The first eligible post-merge Main run must confirm the GitHub artifact and permission handoff at ship; no hosted speedup is claimed. Broad local CI remains assigned to Plan 19-07 because Plans 19-04 and 19-05 change the same routing controls. COMPAT-04 remains pending: these CI controls do not measure retail title, profile, media or playability predicates.

## Deviation

The exact coverage-preserving minimum measured 5,460 repository-check lines: the 5,354-line pre-edit total plus 10 Main route controls and 96 production roll-up cases. The previous 5,458 allowance was short by two lines. The bound and consumers in REQUIREMENTS, CI, Nightly, hygiene and workflow assertions were synchronized to exactly 5,460; no required assertion was removed.

## Self-Check: PASSED

- Summary file created at the plan's required path.
- All four task commits exist on the current branch.
- The recorded plan base and head produce the measured four-commit count.

---
*Phase: 19-one-retail-game-plays-locally*
*Plan: 05*
*Completed: 2026-12-05*
