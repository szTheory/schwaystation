---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "07"
subsystem: testing
tags:
  - retroarch
  - playable
  - deterministic-output
  - cmake
requires:
  - phase: 18-06
    provides:
      - Canonical BSV schedule mapping and normal-disc host capture path
provides:
  - Two isolated bounded normal-disc RetroArch game runs with canonical inputs
  - Named repeat and runner parity checks for selected RGB frames and native PCM
  - Gating mutation controls for frame, sample, input and result drift
affects:
  - 18-08
actuals:
  tokens: not measured
  tasks: 2
  commits: 1
tech-stack:
  added: []
  patterns:
    - Fixed frame and PCM references with exact byte equality and no window search
    - Job-local result summaries retain only named hashes and predicate counts
key-files:
  created:
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-07-SUMMARY.md
  modified:
    - tests/retroarch/action.yml
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/verify.py
    - tests/cmake/workflows.cmake
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-07-PLAN.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
    - .planning/STATE.md
key-decisions:
  - Keep both required gameplay captures in the existing host job and separate their RetroArch state and output directories.
  - Treat frame offset 1 and sample prefix 0 as candidates until the pinned host run measures and confirms them.
  - Keep the CI workflow unchanged because its local composite action owns the RetroArch job steps.
requirements-completed: []
coverage:
  - id: P7-INPUT
    description: "Canonical runner inputs map to complete RetroArch snapshots; wrong edges, offsets, short movies and malformed records are rejected."
    requirement: PLAY-01
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.](parsers|capture_config)|fixtures[.]playable[.].*)$' --output-on-failure --no-tests=error --parallel 2"
      status: pass
    human_judgment: false
  - id: P7-OUTPUT
    description: "Named result controls reject mismatched repeated frames, input edges, sample counts, fixed PCM prefixes, runner output and silence."
    requirement: PLAY-02
    verification:
      kind: unit
      ref: "python3 -I tests/retroarch/verify.py game-results-self-test tests/fixtures/playable.inputs"
      status: pass
    human_judgment: false
  - id: P7-HOST-BOOT
    description: "Two isolated normal-disc RetroArch sessions exercise the candidate startup mapping and require an input-shift control to change output."
    requirement: PLAY-01
    verification:
      kind: e2e
      ref: "Selected-head pinned RetroArch job in Plan 18-08; no run yet"
      status: unknown
    human_judgment: false
  - id: P7-HOST-PARITY
    description: "Repeated named video and exact native PCM results match each other and the runner at the measured host mapping."
    requirement: PLAY-02
    verification:
      kind: e2e
      ref: "Selected-head pinned RetroArch job in Plan 18-08; no run yet"
      status: unknown
    human_judgment: false
duration: Not measured
completed: 2026-12-03
status: complete
---

# Phase 18 Plan 07 Summary

**The host job now runs the authored game twice and has exact input, video and audio parity controls ready for measurement.**

## Verification

| Command | Result |
| --- | --- |
| `python3 -I tests/retroarch/verify.py game-results-self-test tests/fixtures/playable.inputs` | Exit 0; positive parity case and negative controls passed |
| `python3 -I tests/retroarch/verify.py self-test` | Exit 0; BSV parser and raw PCM controls passed |
| `cmake --preset ci` | Exit 0; existing CI build tree reconfigured in under one second |
| `ctest --test-dir build/ci -R '^(fixtures[.]retroarch[.](parsers|capture_config)|fixtures[.]playable[.].*)$' --output-on-failure --no-tests=error --parallel 2` | Exit 0; 9/9 passed in 29.35 seconds |
| `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` | Exit 0; RetroArch and inventory routes connected |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4809 -P tests/cmake/line_budget.cmake` | Exit 0; exactly 4,809 lines, within the unchanged ceiling |
| `actionlint -ignore 'label "ubuntu-26[.]04(-arm)?" is unknown' -oneline .github/workflows/ci.yml` | Exit 0; ignored only the installed actionlint version's unsupported GitHub runner labels |
| `act pull_request --dryrun --strict --container-architecture linux/amd64 --platform ubuntu-26.04=ubuntu:26.04 --action-cache-path /private/tmp/schwaystation-phase18-07-actdryrun -W .github/workflows/ci.yml` | Exit 0; generic PR route parsed; synthetic event did not expand the heavy matrix or run the macOS host job |
| `git diff --check origin/main` | Exit 0 |

The action route was moved to the existing local composite action in
`tests/retroarch/action.yml`; `.github/workflows/ci.yml` did not need a change.
The workflow assertion was updated in place, keeping the Phase 18 repository
check budget at its existing 4,809 lines.

## Review and remaining host evidence

Independent Plan 07 review found no remaining source issue. The reviewer
withdrew an initial concern about the boot summary after checking the full
path: each RetroArch run is configured for full OpenBIOS boot from the generated
disc and must match runner frames around the scheduled Cross edge before its
predicate file is written. The exact frame and sample offsets remain unmeasured;
the configured values are candidates, not accepted evidence. PLAY-01 and
PLAY-02 remain incomplete until Plan 08 runs the reviewed head on the pinned
host and validates both sessions.

The `act` cache used a task-specific directory and was removed after the dry
run. `act --dryrun` created no Docker resources. No task-owned process or
capture scratch remains.

## Next

Plan 18-08 documents the measured result contract, performs the final source
review, runs the full local CI workflow, and obtains one required hosted run on
the reviewed head. No owner action is needed for Phase 18.

---
*Phase: 18-an-owned-game-plays-in-retroarch-ci*
*Completed: 2026-12-03*
