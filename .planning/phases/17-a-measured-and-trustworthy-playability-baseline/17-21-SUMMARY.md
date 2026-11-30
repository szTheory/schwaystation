---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "21"
subsystem: ci-measurement
tags: [github-actions, be32, ctest, junit, quality]
requires:
  - phase: 17-20
    provides:
      - Fresh monolithic control and rejected three-lane measurement for an evidence-led candidate
provides:
  - Reviewed broad/media BE32 candidate with exact selector, report, hash, and timing controls
affects:
  - TUNE-10
  - Phase 17 verification
  - CI release route
actuals:
  tokens: 7488.75
  tasks: 2
  commits: 5
plan_head_before: 32c5b436e0a16dcfe792d3b57f63bb118730a140
plan_head_after: e09afad2159144c38b2fec9a1fce57b499584f4a
tech-stack:
  added: []
  patterns:
    - Keep both long portable tests in one private media matrix lane and verify the exact 692/2 partition.
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-21-MEDIA-REVIEW.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-21-SUMMARY.md
  modified:
    - .github/workflows/ci.yml
    - scripts/ci-critical-path.sh
    - tests/cmake/quality_controls.cmake
    - tests/cmake/workflows.cmake
    - docs/testing.md
key-decisions:
  - Prepare the two-lane hypothesis only; leave TUNE-10 open until Plan 17-22 measures the complete hosted route against the unchanged bounds.
  - Require exact broad/media selectors, merge both JUnit reports through the unchanged inventory checker, and publish BE32 hashes from broad only.
requirements-completed: []
coverage:
  - id: broad-media-candidate
    description: Two private same-configuration BE32 lanes own the exact 692-case broad and 2-case media partition; merged JUnit, broad hashes, required route timing, and controls remain bound. Hosted measurement is pending.
    requirement: TUNE-10
    verification:
      - kind: integration
        ref: ctest --preset ci --show-only=json-v1 -L '^portable$'; task-owned selector/JUnit validator; actual merge wrapper and tests/cmake/check_junit.cmake
        status: pass
      - kind: other
        ref: tests/cmake/quality_controls.cmake and tests/cmake/workflows.cmake (disc_registration); scripts/ci-critical-path.sh line budget
        status: pass
      - kind: other
        ref: .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-21-MEDIA-REVIEW.md
        status: pass
    human_judgment: false
  - id: full-route-dryrun
    description: Sanitized PR routing and the complete 23-job heavy release-input route parse locally; no hosted job or producer measurement was started.
    requirement: TUNE-10
    verification:
      - kind: other
        ref: act --dryrun with sanitized PR #50 payload; forced-output temporary workflow dryrun in 17-21-MEDIA-REVIEW.md
        status: pass
    human_judgment: false
runtime: Codex/OpenGSD 1.23.0; typed GSD executor model gpt-6-luna
duration: 52min
completed: 2026-11-30
status: complete
---

# Phase 17 Plan 21: broad/media BE32 candidate

**Prepared and independently reviewed a two-lane BE32 candidate that preserves all 694 portable cases, with 692 broad cases and both long libretro tests together in media; the hosted measurement remains for Plan 17-22.**

## Performance

- **Duration:** About 52 minutes elapsed from 2026-11-30T13:43:31Z through closeout. Active work was approximately 45 minutes and reviewer/command waiting about 7 minutes, reconstructed from the execution timeline rather than a dedicated active-time timer.
- **Runtime/model:** Codex/OpenGSD 1.23.0; typed executor model gpt-6-luna.
- **Tasks:** 2.
- **Plan task commits:** 5; the final summary/state/roadmap commit is separate.
- **Files changed by this plan:** 9 tracked files including source, documentation, review, summary, and state/roadmap bookkeeping.

## Accomplishments

- Added broad and media BE32 matrix entries with separate private workspaces, identical CHD-on setup, run-local media/OpenBIOS downloads, and unchanged test scheduling. Broad excludes `libretro.host` and `libretro.input.movies`; media runs both. The complete JUnit merge still uses the unchanged inventory checker, and only broad publishes `hashes-be32` for the existing eight-hash comparison.
- Updated the existing 23-job critical-path producer to require both BE32 identities and use the slower complete lane duration before downstream hash validation, while preserving all other required jobs and DAG branches, including release rehearsal and cleanup.
- The current CTest graph proved exact 692 broad / 2 media / 694 portable cases with no overlap. The task-owned report wrapper accepted the complete merged synthetic report and rejected missing-lane, duplicate, unexpected, cross-owned, failed, and skipped cases. Timing controls accepted either BE32 lane becoming critical.
- Updated [testing guidance](../../../docs/testing.md) to describe the actual selectors and route. Its final size is 61,429/61,440 bytes.
- The independent source review found one missing binding in the existing workflow control. The control now requires both exact combined selector expressions; the ordinary check passes, and disposable broad/media selector mutations each fail. The independent re-review is clean at commit `a6c50426`.
- The real PR identity Act dryrun and a temporary forced-output dryrun both exited 0. The latter parsed all 23 required job instances, with every runner label mapped to a Linux act image for routing only. No hosted CI run, source push, or measurement was started.
- Preserved the shared control handoff at `/private/tmp/schwaystation-phase17-tune10.2Qek7X/run-46387041731` with its ten files. `quality.json` and TODO-052 have no worktree changes; TUNE-10 remains open.

## Commands and Outcomes

| Command | Exit | Outcome |
| --- | ---: | --- |
| `task_tmp=$(mktemp -d /private/tmp/schwaystation-phase17-media-local.XXXXXX) && trap 'rm -rf "$task_tmp"' EXIT HUP INT TERM && sh -n scripts/ci-critical-path.sh && cmake "-DROOT=$PWD" "-DBIN=$task_tmp/quality" -P tests/cmake/quality_controls.cmake && cmake "-DROOT=$PWD" -DCASE=disc_registration -P tests/cmake/workflows.cmake && cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake && git diff --check origin/main` | 0 | Task 1 timing and workflow controls passed; code budget is 4,694/4,694 lines. |
| <code>cmake -DROOT=$PWD -DCASE=disc_registration -P tests/cmake/workflows.cmake</code> plus disposable exact-selector mutations | 0; mutations 1 each | The current broad/media bindings pass; partial broad and media selectors are rejected. |
| `cmake -DROOT=$PWD -P tests/cmake/budgets.cmake && cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake && git diff --exit-code b0acf015ab14dce612af0dbed8ff90167c6b22bf -- quality.json && git diff --check origin/main` | 0 | Documentation and quality bounds pass; `quality.json` remains byte-identical to the frozen monolith. |
| Actual PR #50 and forced-output Act commands | 0 | Exact invocations, PR head/base, 23-job routing result, and hosted-only limits are recorded in [17-21-MEDIA-REVIEW.md](17-21-MEDIA-REVIEW.md). |

The actual PR is [#50](https://github.com/szTheory/schwaystation/pull/50). The dryruns establish local workflow parsing and routing only. Ubuntu image/tool identity, PowerPC/QEMU behavior, artifact transfer, platform hosts, RetroArch, real permissions/rehearsal, and authoritative timing remain hosted-only evidence for Plan 17-22.

## Task Commits

1. **Task 1: Wire the complete broad/media route and prove its existing controls** — `2ff0972b` (`ci(17-21): prepare broad media BE32 route`).
2. **Task 2: Freeze and independently review the candidate before hosted work** — `9c2b92b9` (`docs(17-21): describe broad media BE32 route`), `a6c50426` (`test(17-21): bind exact BE32 selectors`), `dc654024` (`docs(17-21): record clean selector re-review`), and `e09afad2` (`docs(17-21): capture local route evidence`).

## Decisions Made

- The new two-lane topology is a hypothesis, not a measured improvement. Prior evidence remains the 4,170-second monolithic control and rejected 2,128-second three-lane result; their fingerprints and bounds are in [17-21-MEDIA-REVIEW.md](17-21-MEDIA-REVIEW.md).
- Do not change `quality.json`, close TODO-052, or claim TUNE-10 complete. Plan 17-22 owns the exact hosted comparison and conditional selection/reversion.

## Deviations from Plan

**1. [Rule 2 - missing critical workflow control] Bound the exact selector expressions.**

- **Found during:** Task 2 independent review.
- **Issue:** The existing workflow control checked for `-E` and `-R` but allowed selector drift that could violate the reviewed 692/2 ownership while preserving union coverage.
- **Fix:** Require the exact combined broad and media expressions in `tests/cmake/workflows.cmake`.
- **Verification:** The workflow control passed; disposable tests changed each selector to a partial match and both were rejected. The independent targeted re-review passed.
- **Commit:** `a6c50426`.

## Issues Encountered

An additional comparison of TODO-052 against the older frozen control tree exited 1 because the current committed TODO already contains Phase 17-20 evidence. A comparison against current HEAD exited 0; the file has no plan worktree change. No TODO content was modified by this plan.

## User Setup Required

None. No owner action is needed for this preparation.

## Next Phase Readiness

The reviewed two-lane candidate and all local evidence are ready for Plan 17-22. That plan must confirm exact PR head/base, workload inputs, image/tools, 694 JUnit identities, hashes, all required jobs, and an authoritative critical path inside the unchanged 2,249–3,293-second range before selecting the candidate. Otherwise it restores the monolithic topology. Stop here; Plan 17-22 has not started.

## Self-Check: PASSED

The summary and review artifact exist, all five measured plan commits are ancestors of the current HEAD, and `git diff --check HEAD` passes.

---
*Phase: 17-a-measured-and-trustworthy-playability-baseline*
*Plan: 21*
*Completed: 2026-11-30*
