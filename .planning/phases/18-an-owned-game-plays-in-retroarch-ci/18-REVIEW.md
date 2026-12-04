---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-04T09:33:26Z
depth: standard
files_reviewed: 13
files_reviewed_list:
  - src/state.c
  - tests/core/test_state.c
  - tests/core/tests.cmake
  - tests/core/inventory.txt
  - .github/workflows/ci.yml
  - tests/cmake/workflows.cmake
  - docs/embedding.md
  - quality.json
  - tests/retroarch/verify.py
  - tests/retroarch/action.yml
  - tests/retroarch/config_controls.cmake
  - scripts/classify-changes.sh
  - tests/cmake/ci_route_controls.cmake
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: clean
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-04T09:33:26Z
**Depth:** standard
**Files Reviewed:** 13
**Status:** clean

## Summary

The targeted re-review confirms both prior findings are resolved. The WASI job now builds and copies the external CHD helper before configuring the CHD-enabled preset, while media and fixture creation remain later. The frame-bound comment now describes the deferred cross-field check, and the following comment explains the loaded-state overrun exception alongside the no-content rule.

The PCM size diagnostics check the existing `max_bytes` bound first. For overlong frame-aligned captures, they report edge matches, bounded difference indexes, and whether deleting the exact excess at some contiguous position reproduces the reference. The insertion check only diagnoses; it never returns or trims a capture, and every unsupported length still fails. The exact PCM acceptance rule remains unchanged. A synthetic inserted-batch control passes only when that deletion exactly reproduces the reference; a mutated suffix is still rejected. No sample values are printed.

The Phase 18 input-audio follow-up found that the RetroArch capture played the canonical Cross schedule, while the runner PCM reference was generated without `--inputs`; the guest changes pitch at the first Cross edge. The runner reference command now uses the same input file. Its static control scopes the input and audio-hash assertions to the PCM-producing runner command. Independent review found no blocking issue; it noted only the expected maintenance cost of updating the guard if that command's arguments are rearranged. A local runner comparison with the schedule produced the same audio hash from the packaged runner and the reference-producing test runner. The pinned RetroArch app could not be launched through LaunchServices locally, so the hosted host integration remains required.

The Nightly-routing correction classifies isolated `tests/retroarch/**` and route-control changes as unrelated to Nightly vectors, benchmarks and fuzzers while keeping them on heavy PR CI. The classifier script itself remains on the full Nightly route. Controls now cover the isolated harness/control set, a source-plus-harness set that must select full Nightly, and classifier changes selecting full Nightly. The whole Phase 18 PR still selects full Nightly because its other changes include Nightly-consumed core and game paths. Independent re-review found no remaining issue with the route boundary or its regression coverage.

The first hosted correction attempt exposed the preflight's exact 4,809-line limit: the candidate counted 4,814 lines and failed before the CI matrix; Nightly fuzz also stopped at that preflight. The incidental helper growth was reduced without widening the limit or dropping any check. The final exact hosted preflight now passes at 4,809 lines. Focused shell syntax and route controls pass.

## PCM mismatch follow-up review (2026-12-04)

The exact-head Mac run still failed after the runner reference was corrected to use scheduled inputs. Independent read-only review of `verify.py` and `run_retroarch.cmake` found no blockers: the new diagnostic can only report an exact insertion when the matching prefix and suffix prove that removing the excess recreates the complete reference, while the existing validator still rejects the capture. Synthetic positive and negative cases cover that distinction. Existing selected-frame, Cross-edge and shifted-control checks now run before PCM validation, so a PCM mismatch does not hide their results. The local CI workflow then passed 756/756 tests, produced all three packages and passed 8/8 release checks; the final exact-head hosted run remains required. The pinned RetroArch host is unavailable locally.

## Frame alignment diagnostic follow-up review (2026-12-04)

Independent review of `tests/retroarch/run_retroarch.cmake` approved the failure-only neighbor comparison and
aggregate-report path. The neighboring runner frames are diagnostic only; exact selected-frame equality remains
required. The path continues through both edge checks, the shifted-input control, and exact PCM validation, and
removes the adjacent image intermediates. No acceptance predicate, audio tolerance, or output artifact contract
was weakened. The matching static contract in `tests/retroarch/config_controls.cmake` was reviewed as well: it
checks post-comparison cleanup, records the original mismatch outside the neighbor loop, requires shifted-control
initialization and checks before PCM, and requires all three failure categories in the final aggregate. Focused
verification passed after fixing the test's relative-to-absolute source offset calculation.

## Narrative Findings (AI reviewer)

All reviewed files meet quality standards. No blocking findings remain.

---

_Reviewed: 2026-12-04T09:33:26Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_
