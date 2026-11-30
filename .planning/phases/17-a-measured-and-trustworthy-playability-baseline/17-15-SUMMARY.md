---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "15"
subsystem: testing
tags:
  - BE32
  - CTest
  - JUnit
  - CI-timing
dependency-graph:
  requires:
    - 17-14
  provides:
    - Locally validated three-shard BE32 candidate
    - Required report transport and 24-job timing route
  affects:
    - TUNE-10
    - TODO-052
tech-stack:
  added: []
  patterns:
    - Exact portable selector matrix with private workspaces
    - Lossless data-only JUnit wrapper through the unchanged checker
key-files:
  created:
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-15-SUMMARY.md
  modified:
    - .github/workflows/ci.yml
    - scripts/ci-critical-path.sh
    - tests/cmake/quality_controls.cmake
    - tests/cmake/workflows.cmake
    - docs/testing.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BE32-REVIEW.md
    - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-REVIEW.md
decisions:
  - Keep the candidate unshipped until hosted preservation and comparable critical-path evidence exist.
  - Preserve the existing checker, quality registry, presets, inventories, test assertions, timeout bounds and eight-file hash comparison.
  - Keep TUNE-10 and TODO-052 open; local routing and timing probes do not prove a hosted speedup.
metrics:
  duration: 36m
  completed: 2026-11-30
  status: complete
  commits: 2
  plan_head_before: 04f92ad71a392ab7f81ebe375c8032fdb9dce4fd
  plan_head_after: 08bf3ba5d88ba20c3055cac7d2673d7db4ca518e
actuals:
  tokens: 9875
  tasks: 2
  commits: 2
requirements-completed: []
coverage:
  - id: be32-shard-routing
    description: The candidate binds the exact 692/1/1 selectors to required private reports, broad-only hashes and the unchanged checker route.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: tests/cmake/workflows.cmake and Act pull_request dry-run
      status: pass
    human_judgment: false
  - id: lossless-junit-transport
    description: The extracted merge block preserves every source suite; the unchanged checker accepts the union and rejects duplicate-host and missing-movie reports.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: Disposable recursive XML equality probe and tests/cmake/check_junit.cmake
      status: pass
    human_judgment: false
  - id: measured-route-and-budget
    description: Existing quality and timing controls pass with all 24 job identities; the unchanged line producer measures 4690/4694.
    requirement: TUNE-10
    verification:
      kind: unit
      ref: Full quality_controls.cmake, workflow controls, timing probes and line_budget.cmake
      status: pass
    human_judgment: false
  - id: source-review
    description: The frozen source commit received a clean standard-depth review with zero findings.
    requirement: TUNE-10
    verification:
      kind: other
      ref: .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-REVIEW.md
      status: pass
    human_judgment: false
---

# Phase 17 Plan 15: BE32 shard candidate handoff

Wired a locally validated 692/1/1 BE32 candidate through required reports, the unchanged inventory checker and the existing measured CI path.

## Execution

- Duration: 36 minutes; first scratch snapshot at 2026-11-30T03:08:36Z, summary finalized on 2026-11-30.
- Runtime/model: Codex typed GSD executor; configured model `gpt-6-luna`; runtime instance ID and model-session token counter were not exposed.
- Task commits: `a91e94e4101264e8b5895bcf9ab11ba5a2124ab1` (Task 1) and `08bf3ba5d88ba20c3055cac7d2673d7db4ca518e` (Task 2). The summary and source-review report are in the final metadata commit.
- `actuals.tokens` is 9,875, measured as 39,500 changed-diff bytes divided by four; it is the GSD diff-estimate scale, not model runtime usage.
- The orchestrator owns STATE.md and ROADMAP.md updates; this executor did not edit them.

## Results

- The workflow runs required `be32 (broad)`, `be32 (audio)` and `be32 (movie)` matrix jobs in private hosted workspaces. Exact selectors preserve the verified 692/1/1 partition of 694 portable tests. Each uploads `be32-junit-{broad,audio,movie}` with `if-no-files-found: error`; broad alone uploads the required `hashes-be32` artifact.
- `hash-equality` downloads each exact report into its owner directory, removes only XML declaration lines in the marked data-only block, wraps the unchanged suite documents, invokes the unchanged checker once for the complete portable inventory, then retains the exact eight-file byte comparison. `CI required` still depends on the BE32 matrix and hash comparison.
- The timing producer requires the exact 24 job identities and adds `hash-equality` after the maximum of all three shard durations. All previous timing, route, fingerprint, pagination, malformed-input and workflow cases remain in the controls.
- The unchanged count is N=4,690 under the 4,694 cap, a zero-line delta from Plan 17-14 and H=4. `quality.json`, CMake presets, registrations, inventories, test cases, assertions, per-test timeouts and fixture pins are unchanged.
- The full XML probe executed the exact extracted merge block and passed recursive equality for each of the three 694-name owner partitions, including attributes, text, ordered children and nested tails while ignoring only the outer suite tail. Metadata-only corruption failed equality. The unchanged checker accepted the complete report and rejected duplicate-host and missing-movie mutations. The legacy checker still permits unknown extras, so the proof is limited to this trusted exact graph, selector and artifact route.
- Synthetic timing probes showed each shard independently becomes the maximum (25 seconds in the fixture), and exercised both the shard/hash and rehearsal/cleanup dominating true-route paths. Missing, failed, skipped and renamed shard identities were rejected; failed or skipped rehearsal and cleanup were rejected when release inputs were true. These synthetic values validate producer arithmetic only; they are not runtime or cost measurements.
- The existing workflow control rejected both a wrong broad selector and a wrong matrix artifact name. Standard-depth source review of `a91e94e` reported zero findings.
- Act pull-request dry-run exited 0 using the repository's documented Ubuntu runner mapping. It does not establish PowerPC GCC/QEMU, actual CTest execution, GitHub artifact transport/permissions, rehearsal/cleanup behavior or hosted timing. No push, hosted run, quality-bound change or speedup/billing claim occurred. TUNE-10 and TODO-052 remain open.

## Commands and Outcomes

| Check | Result |
| --- | --- |
| Scratch `quality_controls.cmake` with absolute `ROOT` and task-owned `BIN` | Exit 0; all existing quality/timing controls passed with the 24-job fixture. |
| Scratch `workflows.cmake -DCASE=disc_registration` | Exit 0; exact selector, report, artifact, checker and hash wiring passed. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | Exit 0; N=4,690, H=4. |
| `sh -n scripts/ci-critical-path.sh` and `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | Both exit 0. |
| Disposable merger/equality/checker probe | Exit 0; exact block ran, positive union passed, duplicate-host/missing-movie rejected, metadata corruption detected. |
| Disposable 24-job timing probe | Exit 0; all three longest-shard cases, both true-route dominating paths, every missing/failed/skipped/wrong-name shard and failed/skipped true-route rehearsal/cleanup cases passed. |
| Disposable wrong-selector and wrong-artifact mutations through the existing workflow control | Exit 0; each mutation was rejected. |
| Integrated `quality_controls.cmake` with `WT_ROOT=$(git rev-parse --show-toplevel)` | Exit 0 after correcting one earlier relative-ROOT invocation; the exact copied patch passed. |
| Integrated workflow control, line budget, quality registry, shell grammar, protected-file comparison and `git diff --check` | All exit 0; N remained 4,690 and no protected file changed. |
| `cmake -DROOT="$WT_ROOT" -P tests/cmake/budgets.cmake` | Exit 0; `docs/testing.md` measured 61,439 bytes under the 61,440-byte limit. An earlier draft exceeded the limit and was shortened before commit. |
| `sh scripts/hygiene.sh` | Exit 0 after replacing a personal worktree path in the review artifact. The first docs commit was stopped by the hook; no bypass was used. |
| Act `pull_request` dry-run with the sanitized draft PR 50 event and documented `ubuntu-26.04=catthehacker/ubuntu:act-latest` mapping | Exit 0; workflow routing only. |

The full task diff measured 39,500 bytes/4 = 9,875 GSD estimate tokens across the changed source, guide, BE32 review and source-review artifacts. No new stubs or threat surfaces were introduced.

## Task Commits

1. **Task 1: Wire exact BE32 shards, reports, hashes and timing** — `a91e94e4101264e8b5895bcf9ab11ba5a2124ab1` (`feat`).
2. **Task 2: Record candidate routing and local evidence** — `08bf3ba5d88ba20c3055cac7d2673d7db4ca518e` (`docs`).

## Deviations from Plan

None. Preflight command/setup issues were corrected before commit. The source candidate was frozen after all controls and Act routing passed; no source change followed the clean review.

## User Setup Required

None. The orchestrator continues with guarded manifest integration; no hosted run or push was requested in this plan.

## Self-Check: PASSED

The summary and `17-REVIEW.md` exist, both task commits are ancestors of the worktree HEAD, the plan ledger measures two task commits, and the hook-enabled docs commit passed hygiene. State/roadmap updates remain with the orchestrator.
