---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-03T17:27:59Z
depth: standard
files_reviewed: 12
files_reviewed_list:
  - cmake/Psxavenc.cmake
  - cmake/PsxavencMsvc.cmake
  - tests/fixtures/psxavenc_msvc_controls.cmake
  - tests/fixtures/tests.cmake
  - tests/fixtures/inventory.txt
  - tests/cmake/workflows.cmake
  - tests/retroarch/run_retroarch.cmake
  - tests/retroarch/test.cfg.in
  - tests/retroarch/config_controls.cmake
  - docs/testing.md
  - scripts/ci-critical-path.sh
  - .github/workflows/ci.yml
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: clean
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-02T04:07:44Z

**Depth:** standard

**Files Reviewed:** 10

**Status:** clean

## Summary

The MSVC compatibility helper now validates the declared field order and full row-major table sequence before removing labels. Its negative control swaps the first row's labels and verifies rejection. The RetroArch config control tracks the `game-av-capture` conditional through its closing `endif()` and requires the exact digital-device assignment inside it, along with the empty default and unique template placeholder. No issues found in this diff. Hosted MSVC compilation and pinned RetroArch capture remain required runtime evidence.

## Narrative Findings (AI reviewer)

No findings.

---

_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Focused review addendum: Windows timing fix (2026-12-03)

**Scope:** `scripts/ci-critical-path.sh`, `.github/workflows/ci.yml`, and the workflow-order assertion in `tests/cmake/workflows.cmake`. The plan wording was checked for alignment with the measured failure-feedback improvement.

**Result: One blocker.** The native Windows `sort -nr` failure is addressed by the `awk` maxima, and the preflight move is supported by the measured setup durations. However, the timing script still invokes `LC_ALL=C sort` for path and manifest canonicalization. Run 47156911024 proved that `sort` in the Windows x64 CTest environment resolved to the native Windows command (`-nrThe system cannot find the file specified.`). After the new maxima run, those remaining calls can use that same native command, which does not honor POSIX `LC_ALL=C` ordering. The workload projection contains case- and punctuation-sensitive paths, and its byte order feeds the fingerprint; a different ordering can make the unchanged Windows `required_match` control report an unbaselined workload and fail again.

### CR-01: Preserve POSIX byte ordering for workload fingerprint inputs

**File:** `scripts/ci-critical-path.sh:126`
**Issue:** The path-list and manifest normalization still use `LC_ALL=C sort` at lines 126, 132 and 161. The actual Windows x64 failure established that this test environment resolves `sort` to the Windows executable. The new `awk` change removes only the earlier `-nr` failures; it does not establish that these later sort calls use POSIX byte ordering. A Windows-specific ordering changes the workload fingerprint that is compared to the Linux baseline, so the Windows preflight can remain red.
**Fix:** Ensure every fingerprint sort resolves to a POSIX `sort` with C byte ordering on Windows as well as Linux, or replace these calls with an equally deterministic cross-platform canonicalizer. Keep the `required_match` control exercising the production timing script on Windows.

---

_Focused review: 2026-12-03T17:16:54Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Focused re-review addendum: current Plan 05 patch (2026-12-03)

**Scope:** Current diff only in `scripts/ci-critical-path.sh`, `.github/workflows/ci.yml`, `tests/cmake/workflows.cmake`, and `18-05-PLAN.md`.

**Result: No findings in this diff.** The `awk` maxima preserve numeric maximum behavior for the already-validated nonnegative integer durations. Both Windows architectures configure and run the preflight under their native MSVC environment before the media-tool build; the later `cmake --workflow --preset` still runs the complete suite. The static workflow regex requires that order, and the plan wording matches the measured setup.

_Focused re-review: 2026-12-03T17:18:33Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## CR-01 resolution: deterministic fingerprint sorting (2026-12-03)

The timing script now uses `awk` for numeric maxima and `jq` string sorting for path and manifest records; no
shell `sort` command remains in the fingerprint path. `jq` ordering is locale-independent and matches C byte
ordering for valid UTF-8 records, while CR normalization keeps Windows output aligned. The production
`required_match` control remains in the Windows preflight, so the hosted test still checks the exact fingerprint.
Primary-agent focused review found the issue resolved in the current diff. Local CTest and current-head hosted
Windows results remain pending verification.
