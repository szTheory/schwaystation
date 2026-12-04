---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-04T08:59:16Z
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

**Reviewed:** 2026-12-04T08:59:16Z
**Depth:** standard
**Files Reviewed:** 13
**Status:** clean

## Summary

The targeted re-review confirms both prior findings are resolved. The WASI job now builds and copies the external CHD helper before configuring the CHD-enabled preset, while media and fixture creation remain later. The frame-bound comment now describes the deferred cross-field check, and the following comment explains the loaded-state overrun exception alongside the no-content rule.

The added PCM size diagnostic checks the existing `max_bytes` bound first, then compares only the reference-sized capture prefix and suffix when an overlong capture is still sample-frame aligned. It reports the excess sample-frame count and whether either edge matches exactly; if neither matches, it reports bounded difference counts and first/last differing frame indexes. Every unsupported length still raises before a window can be returned, so the acceptance rule remains exact byte equality or the existing single-extra-sample-frame case. It reports no PCM values. No findings in the reviewed changes. Tests were not run as instructed.

The Phase 18 input-audio follow-up found that the RetroArch capture played the canonical Cross schedule, while the runner PCM reference was generated without `--inputs`; the guest changes pitch at the first Cross edge. The runner reference command now uses the same input file. Its static control scopes the input and audio-hash assertions to the PCM-producing runner command. Independent review found no blocking issue; it noted only the expected maintenance cost of updating the guard if that command's arguments are rearranged. A local runner comparison with the schedule produced the same audio hash from the packaged runner and the reference-producing test runner. The pinned RetroArch app could not be launched through LaunchServices locally, so the hosted host integration remains required.

The Nightly-routing follow-up classifies only RetroArch host-test tooling and its route-control test as irrelevant to the Nightly vectors, benchmarks and fuzzers; heavy PR CI remains enabled. The regression case also includes the classifier file itself and the route-control file, so the current correction avoids retriggering the 16m24s Nightly workload. Mixed changes containing Nightly-consumed paths still select the full route. Independent review found the skip safe and the route regression valid. It noted that the `tests/retroarch/*` pattern includes future files in that host-test directory; that matches the directory's current scope. `sh -n` and the focused route controls passed.

## Narrative Findings (AI reviewer)

All reviewed files meet quality standards. No blocking findings remain.

---

_Reviewed: 2026-12-04T08:59:16Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_
