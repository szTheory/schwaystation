---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "17"
subsystem: ci-measurement
tags: [github-actions, be32, junit, quality, xa-media]
requires: []
provides:
  - Exact 22-job monolithic PR result, complete JUnit/media/hash evidence, and the evidence-backed deterministic-XA follow-up.
affects: [phase-17-quality-verification, todo-052, xa-fixtures]
actuals:
  tokens: 7102
  tasks: 3
  commits: 6
tech-stack:
  added: []
  patterns:
    - Exact Actions attempt and artifact provenance for controlled topology measurements.
key-files:
  created:
    - 17-17-SUMMARY.md
  modified:
    - 17-MEASUREMENT.md
    - 17-BASELINES.md
    - 17-DELIVERY-EVIDENCE.md
key-decisions:
  - Keep the reviewed monolithic workflow until deterministic generated media allows a valid topology comparison.
  - Leave quality.json and TODO-052 unchanged because the control is both out of range and not comparable to the split candidate.
patterns-established:
  - Record generated artifact equality separately from same-run hash integrity and test-name coverage.
status: complete
requirements-completed: []
coverage:
  - id: tune10-control-evidence
    description: The exact monolithic control route, test coverage, runner/tool identity, timing result, and XA media mismatch are recorded; TUNE-10 remains open.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: "17-MEASUREMENT.md; https://github.com/szTheory/schwaystation/actions/runs/46364138477"
      status: pass
    human_judgment: false
runtime: Codex / OpenGSD 1.23.0; orchestrator model ID unavailable.
active_work: approximately 40 minutes
hosted_wait: approximately 70 minutes
---

# Phase 17 Plan 17: monolithic control and XA mismatch

The reviewed monolithic control completed all 22 jobs in draft PR #50's automatic release-input route. The exact producer measured 4,170 seconds with fingerprint `d8ffdc12692794d128e4904b496a65d75962cc1e37fbfe8b577d5f66a0a45e71`. The numeric comparator rejected this result above the unchanged 3,293-second ceiling.

The reviewed control source is commit [d8af5a807433a0c43033f65868002bea7b5d854f](https://github.com/szTheory/schwaystation/commit/d8af5a807433a0c43033f65868002bea7b5d854f).

The control and split candidate used the same 694 tests, source inputs, frame-120 compatibility check, Ubuntu image release 20261122.9.1, GNU 15.2.0, PowerPC GCC package 15.2.0-16ubuntu1cross1, qemu-user 1:10.2.1+ds-1ubuntu3.3, libav 7:8.0.1-3ubuntu2, and pinned `psxavenc` commit. The JUnit checker passed, and the sorted exact testcase sets matched at 694 unique names. OpenBIOS bytes, CD-DA, and STR media matched. Generated XA sectors differed in 12 bytes each, confined to the Form 2 padding/EDC region; generated disc fixture hashes consequently differed. The observed 1,249-second path difference is not accepted as a topology effect.

Keep the reviewed monolithic workflow in place. `quality.json` remains unchanged, TODO-052 remains pending, and TUNE-10 is not complete. The next evidence-based plan is to normalize the full XA padding and recompute EDC after coding/EOF normalization, extend the existing media-normalization test, then obtain a fresh matched split/control pair. No owner action is needed for that work.

## Verification

| Command or check | Exit | Result |
| --- | ---: | --- |
| Exact run/job API and log audit | 0 | All 22 expected jobs succeeded on the exact head, attempt, and full release-input route; exact merge checkout and one timing result confirmed. |
| Unchanged JUnit checker | 0 | All 694 portable tests ran exactly once. |
| Sorted candidate/control JUnit tuple comparison | 0 | Exact equality for 694 unique names. |
| Artifact ZIP digest checks against Actions API | 0 | Current and candidate OpenBIOS/media artifacts, current JUnit, and current BE32 hashes matched recorded digests. |
| Same-run hash and cross-run fixture comparison | 0 | Eight current hash files are byte-identical within the run; only media-derived disc fixture rows differ across runs. |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=4170 -P tests/cmake/quality.cmake` | 1 | Expected rejection above the retained ceiling. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | Registry schema and existing bounds pass unchanged. |
| Repository-check line budget | 0 | 4,692 lines under the 4,694 absolute cap. |
| Exact candidate-to-control product/test/fixture input diff | 0 | Product, test, preset, pin, and generator sources match. |
| `git diff --check origin/main` | 0 | No whitespace errors. |

The independent source review of the four control files was clean with zero findings. The plan checker reported PASS with zero blockers or warnings. Full job, artifact, hash, timing, and media evidence is recorded in `17-MEASUREMENT.md`; no binary artifacts or raw logs are committed.

## Handoff

Plan 17-17 is complete as an evidence-gathering step, while its requirement remains open. The next useful action is Plan 17-18: deterministic XA padding and EDC normalization with a regression in the existing fixture test, followed by a fresh matched topology measurement. Phase 17 verification and shipping remain after that gap is closed.
