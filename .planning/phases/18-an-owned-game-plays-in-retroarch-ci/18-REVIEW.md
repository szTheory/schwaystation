---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-02T02:03:55Z
depth: standard
files_reviewed: 12
files_reviewed_list:
  - cmake/FixtureMediaToolchain.cmake
  - tests/fixtures/media_generator.py
  - tests/fixtures/media_toolchain_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/cmake/quality_controls.cmake
  - tests/retroarch/action.yml
  - tests/retroarch/run_retroarch.cmake
  - tests/retroarch/verify.py
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-05-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-06-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-07-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CAPTURE-EVIDENCE.md
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: clean
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-02T02:03:55Z

**Depth:** standard

**Files Reviewed:** 12

**Status:** clean

## Summary

The reduced FFmpeg component set follows the recurring consumers: the fixture generator reads authored WAV/PCM and PPM inputs, while the capture checks need Matroska demux, FFV1 and PCM decoding, the `select` and `scale` filters, BMP/image2 output, raw s16le output, and file I/O. The runtime configuration check tokenizes quoted `-version` options with `shlex`, so comma-separated component lists compare against `EXPECTED_LGPL_OPTIONS` as complete options; its regression test covers a quoted demuxer list and a missing required option. The latest profile correction enables the raw PCM muxer using FFmpeg's configure component name `pcm_s16le` (the runtime metadata showed `CONFIG_PCM_S16LE_MUXER=0` for the format name `s16le`) and omits a PCM encoder because the recurring extraction uses stream copy. It also enables `scale` for the bgr0-to-BMP conversion path. CMake, identity expectations and component controls agree on these options. The RetroArch action matcher and quality-control mutation follow the A/V-only mode. The PCM validator accepts an exact runner match, or one additional leading/trailing stereo frame only when the remaining bytes match the runner reference exactly. Both reads are capped before comparison, with oversize controls in the self-test. Plans 05–07 keep the startup/sample mapping fixed and avoid offset search.

All reviewed files meet quality standards. No source defect found. The earlier reduced-profile build exposed unregistered s16le output and missing bgr0-to-BMP conversion; this correction uses the actual muxer component name and adds the required scale filter without an unused encoder. The later local profile rebuild and synthetic extraction smoke passed. The actual hosted RetroArch capture remains to be verified.

## Narrative Findings (AI reviewer)

No findings.

## Follow-up review: bounded failure diagnostics

The focused follow-up reviewed the Windows FFmpeg inventory diagnostics and the RetroArch PCM failure
diagnostics. It found no actionable issue. The Windows message runs only on the existing inventory-failure
path and reports candidate filenames and counts. PCM acceptance remains byte-exact for the reference or the
single allowed leading/trailing stereo frame; mismatch output includes bounded lengths, hashes and differing
frame positions, with no sample values. The review ran no tests. The subsequent focused local parser/PCM self-test,
media-toolchain controls, CMake configure and two-test CTest selector passed; the next hosted run is still needed.

---

_Reviewed: 2026-12-02T02:03:55Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_
