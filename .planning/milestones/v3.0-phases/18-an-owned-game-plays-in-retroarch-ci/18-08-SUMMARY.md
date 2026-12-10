---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "08"
subsystem: testing
tags:
  - retroarch
  - playable
  - deterministic-output
  - cmake
requires:
  - phase: 18-07
    provides:
      - Two isolated normal-disc RetroArch runs with canonical controller input and runner parity checks
provides:
  - Exact hosted proof that the authored game boots and responds to input in RetroArch
  - Exact repeated audio/video and named runner parity for the measured host output
  - Reproduction guidance and a complete evidence record for PLAY-01 and PLAY-02
affects:
  - Phase 18 verification and release
actuals:
  tokens: 43220
  tasks: 2
  commits: 24
tech-stack:
  added: []
  patterns:
    - Keep capture-label and zero-based video-index offsets in separate named domains
    - Require exact native PCM bytes and selected RGB frame equality against same-input runner references
key-files:
  created:
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-08-SUMMARY.md
  modified:
    - .github/workflows/ci.yml
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-08-PLAN.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW-DISC-IDENTITY.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
    - cmake/FixtureMediaToolchain.cmake
    - cmake/PlayableFixture.cmake
    - docs/testing.md
    - docs/playability-testing.md
    - docs/embedding.md
    - libretro/libretro.c
    - quality.json
    - scripts/classify-changes.sh
    - src/state.c
    - src/state.h
    - src/state_diagnostic.h
    - tests/cmake/ci_route_controls.cmake
    - tests/cmake/quality_controls.cmake
    - tests/core/inventory.txt
    - tests/core/test_state.c
    - tests/core/tests.cmake
    - tests/fixtures/media_generator.py
    - tests/fixtures/media_toolchain_controls.cmake
    - tests/libretro/host.c
    - tests/retroarch/action.yml
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/config_controls.cmake
    - tests/retroarch/verify.py
    - tests/fixtures/playable.xml
    - tests/fixtures/manifest.txt
    - tests/cmake/workflows.cmake
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-PLAYABILITY-EVIDENCE.md
    - .planning/STATE.md
key-decisions:
  - Keep capture labels one-based and Matroska indexes zero-based, mapping selected indexes 600 and 1200 to runner frames 602 and 1202.
  - Preserve exact PCM and selected-frame comparisons after the hosted run confirmed the corrected mapping.
  - Keep all required CI lanes and both BE32 shards; measured runtime did not show a coverage-preserving job removal that would shorten the critical path.
requirements-completed:
  - PLAY-01
  - PLAY-02
coverage:
  - id: P8-PLAY-01
    description: "The authored game boots through OpenBIOS in hosted RetroArch, scripted input changes gameplay, video moves, and audible PCM is present."
    requirement: PLAY-01
    verification:
      kind: e2e
      ref: "https://github.com/szTheory/schwaystation/actions/runs/47364699451/job/145151513502"
      status: pass
    human_judgment: false
  - id: P8-PLAY-02
    description: "Repeated game runs produce identical selected video and exact PCM, and selected video/audio references match the runner using the same inputs."
    requirement: PLAY-02
    verification:
      kind: e2e
      ref: "https://github.com/szTheory/schwaystation/actions/runs/47364699451"
      status: pass
    human_judgment: false
  - id: P8-DOC
    description: "Maintainer guidance describes the measured playability and parity semantics without extending claims to retail compatibility."
    verification:
      kind: other
      ref: ".planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md"
      status: pass
    human_judgment: false
duration: Not measured across resumed sessions; hosted CI took 43m47s and Nightly took 15m45s, concurrently
completed: 2026-12-04
status: complete
---

# Phase 18 Plan 08 Summary

**The owned homebrew game now boots and responds in hosted RetroArch with exact repeated audio/video and runner parity.**

## Performance

- **Runtime/model:** Codex / GPT-6; exact root model ID unavailable.
- **Active duration:** Not reliably measured across resumed sessions and the computer restart.
- **Hosted wait:** Required PR CI took 43m47s; Nightly took 15m45s and overlapped the CI run.
- **Tasks:** 2.
- **Implementation commits:** 24 since the preceding Plan 07 summary; the final code head is `e1f561c03b7ccce62674d7f0bc7023a3fa754df8`.
- **Actual tokens:** 43,220, calculated as the changed diff bytes divided by four across this plan's listed files from the Plan 07 completion commit through the selected code head.

## Accomplishments

- Corrected the selected video reference mapping: zero-based container indexes 600 and 1200 map to runner frames 602 and 1202. The capture-label mapping remains a separately named offset.
- Proved both 1,500-frame normal-disc sessions passed the RetroArch game-result verifier. Both produced 1,105,347 nonzero stereo PCM pairs with matching hashes; exact runner PCM and selected video comparisons passed.
- Confirmed the existing replay, shifted-input rejection, save/resume, replay video, tone capture and runner-image predicates passed in the same host job.
- Recorded the exact-head required platform results and CI timing review. No assertions, platforms or quality bounds were removed.

## Verification Evidence

| Command or run | Result |
| --- | --- |
| `cmake --workflow --preset ci` on `e1f561c0` | Exit 0; 756/756 tests, three packages, 8/8 release checks; quality-metric producer passed against its unchanged bound. |
| `cmake --workflow --preset ci` through the manifest-required 240-second regression gate after the documentation correction | Exit 0; 756/756 tests passed in 83.58 seconds, all three packages were produced, and 8/8 release checks passed. |
| PR CI [47364699451](https://github.com/szTheory/schwaystation/actions/runs/47364699451) | Success on exact head `e1f561c0`; all required build, package, WASI, ASan, BE32, perf, no-FP, OpenBIOS, GPU, hygiene, rehearsal, hash-equality and roll-up jobs passed. |
| RetroArch host job [145151513502](https://github.com/szTheory/schwaystation/actions/runs/47364699451/job/145151513502) | Success; both game sessions, exact audio/video and runner references, and prior host predicates passed. |
| Nightly [47364699336](https://github.com/szTheory/schwaystation/actions/runs/47364699336) | Success; full vectors, benchmark lanes and bounded fuzz passed. |
| `git diff --check origin/main` and repository preflights | Exit 0; sorted inventories, selector/routing controls, fixture/budget checks and workflow syntax passed before the long run. |

## CI Efficiency Review

The runs started substantive jobs promptly and independent lanes ran concurrently. BE32 media was the PR critical path at 42m58s; broad took 35m39s. Both are required distinct shards. The Nightly bounded fuzz job took 15m34s and remained the long pole there. The measured increase from the previous successful BE32 run merits tracking, but the data did not identify a safe reduction that preserves coverage or shortens the critical path. Removing the Windows ARM standalone quality preflight would save runner time but not this run's wall time because BE32 media was slower. No workflow edit was justified by this run. GitHub reported zero billable milliseconds; that is not a monetary cost estimate.

## Review and Deviations

Independent review resolved the split-offset findings and confirmed no mapping consumers were missed. The exact hosted run then proved the corrected selected frames. Earlier review findings and their dispositions remain recorded in [18-REVIEW.md](18-REVIEW.md). The implementation required multiple evidence-driven corrections across resumed sessions; no behavioral assertion or quality bound was weakened.

The execute:post review found one stale sentence that still described PCM and Cross-edge checks as pending. The guide now links the exact successful PR and RetroArch host runs. `cmake -DROOT=. -P tests/cmake/budgets.cmake` and `git diff --check origin/main` both passed after this documentation-only fix. The manifest-required regression gate then reran `cmake --workflow --preset ci` and passed 756/756 tests, all three packages, and 8/8 release checks in 83.58 seconds. No source or workflow changed, so the exact-head hosted CI remains applicable.

No owner hardware action is required for Phase 18. Phase verification is the next step; Phase 19 remains gated on Phase 18 verification and release.

---
*Phase: 18-an-owned-game-plays-in-retroarch-ci*
*Plan: 08*
*Completed: 2026-12-04*
