---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-01T21:41:34Z
depth: standard
files_reviewed: 8
files_reviewed_list:
  - .github/workflows/ci.yml
  - cmake/FixtureMediaToolchain.cmake
  - scripts/ci-critical-path.sh
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/fixtures/media_generator.py
  - tests/fixtures/media_toolchain_controls.cmake
  - tests/retroarch/action.yml
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: passed
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-01T21:41:34Z
**Depth:** standard
**Files Reviewed:** 8
**Status:** passed after focused re-review

## Summary

Reviewed the uncommitted Phase 18 Plan 05 CI, fixture-media and RetroArch action changes. The RetroArch suite consumes the macOS-arm64 build's local packages and commit marker, retains its existing acceptance checks, and runs under the five-minute step timeout. The required aggregate and critical-path calculation account for the suite through the build matrix job. Focused re-review confirmed independent workflow and action fingerprint cases, metadata-only action edits preserving the fingerprint, the composite-root workflow matcher, and accurate synthetic job counts. Active 4,714-line budget references agree. The exact local workload producer refreshed the fingerprint while leaving the measured critical-path bounds unchanged for the hosted comparison.

## Resolved Findings

### WR-01: Keep CI workflow fingerprint regression coverage

**Severity:** WARNING
**File:** `tests/cmake/quality_controls.cmake:313`
**Issue:** The existing fixture that changed `.github/workflows/ci.yml` and asserted an unbaselined fingerprint was replaced with a fixture that changes `tests/retroarch/action.yml`. The production projection still includes the CI workflow, but the test no longer detects a future regression that omits it, allowing workflow changes to go unmeasured without a test failure.
**Resolution:** Restored the CI workflow mutation case and kept the composite action mutation case as an independent assertion.

### WR-02: Ignore composite-action metadata in the workload fingerprint

**Severity:** WARNING
**File:** `scripts/ci-critical-path.sh:159-170`
**Issue:** The CI workflow receives normalization that removes comments, step names and timeouts, but `tests/retroarch/action.yml` uses the generic normalization path that retains comments and names. A comment or step-label edit therefore changes the fingerprint. On a mismatch the script exits successfully before comparing the measured critical path with its ceiling, so metadata-only edits skip that quality check for the run.
**Resolution:** Added composite-action normalization for full-line comments, `name`, and `description`; a metadata-only mutation test confirms the measured fingerprint still matches.

---

_Initial review: 2026-12-01T21:41:34Z_
_Focused re-reviews: 2026-12-01_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Corrective changes reviewed (2026-12-01)

The reviewer rechecked the post-CI fixes in `cmake/FixtureMediaToolchain.cmake`,
`tests/fixtures/media_toolchain_controls.cmake`, `libretro/libretro.c`, `tests/libretro/host.c`,
`docs/libretro.md`, and `tests/retroarch/run_retroarch.cmake`. Passing GNU Make's selected `SHELL` on the
command line fixes the failed Windows configure route; the explicit `openbios.bin` choice and per-capture
options match the staged checked BIOS and preserve full-boot behavior. The test assertion update matches the
advertised BIOS options. **No findings.** This review does not establish the hosted Windows build or actual
RetroArch capture; both remain required on the corrected head.

Reviewer: focused `gsd-code-reviewer` agent, gpt-6-luna xhigh.
