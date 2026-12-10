---
phase: 17-a-measured-and-trustworthy-playability-baseline
reviewed: 2026-11-30T16:52:39Z
depth: standard
files_reviewed: 14
files_reviewed_list:
  - .github/workflows/ci.yml
  - docs/compatibility.md
  - docs/testing.md
  - quality.json
  - scripts/ci-critical-path.sh
  - tests/cmake/quality.cmake
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/compat/ledger.csv
  - tests/compat/tests.cmake
  - tests/fixtures/media_generator.py
  - tests/fixtures/tests.cmake
  - tests/hygiene/tests.cmake
  - tools/gen_disc.py
findings:
  critical: 0
  warning: 1
  info: 0
  total: 1
  necessity: 0
status: issues_found
---

# Phase 17: Code Review Report

**Reviewed:** 2026-11-30T16:52:39Z
**Depth:** standard
**Files Reviewed:** 14
**Status:** issues_found

## Summary

Reviewed the phase's workflow, measurement, compatibility, media-generation and test changes. One warning affects the XA media coverage preflight: it can accept truncated audio as complete. The other reviewed changes showed no confirmed defects.

## Warnings

### WR-01: XA coverage counts raw bytes as decoded audio frames

**File:** `tools/gen_disc.py:17,77-80`
**Issue:** `XA_OUTPUT_FRAMES_PER_SECTOR` is set to 2,352, the raw CD sector byte count, and `validate_media_coverage()` uses it as the number of decoded 37.8 kHz stereo frames per XA sector. A 4-bit stereo XA sector carries 18 portions with four 28-sample blocks each, or 2,016 sample frames. This project records the matching 1/8 interleave at double speed in `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md:137,165`. With the generator's 7,000-frame source, three XA sectors are reported as 7,056 frames and accepted, although they cover only 6,048 decoded frames. A truncated generator result can therefore pass the new coverage gate.
**Fix:** Set the per-sector frame count to 2,016, document its derivation, and add a failing coverage control showing that three sectors do not cover the 7,000-frame source while four do.

---

_Reviewed: 2026-11-30T16:52:39Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Focused Review Update (2026-12-06)

Reviewed the trace, scheduler, CPU delay-slot, COP2 and exception-matrix fault fixtures and bus/CPU exception documentation after reproducing `core.trace.last_is_fault` on a fresh build. Fault fixtures now read `1F900000h` through KUSEG or KSEG1, which the physical map leaves unassigned; the trace assertion expects `SCHWAY_DEVICE_UNMAPPED`. The former `1F000000h` access is an empty expansion data read and correctly returns all ones. The bus documentation now distinguishes those data reads from instruction-fetch faults, and the exception matrix's DBE case now uses an unassigned address. Full-suite failures exposed the same stale address assumption; no separate emulator defect was found. All six directly affected selectors pass focused checks; the complete workflow remains the final verification gate.

## Focused Review Update (2026-12-06)

The changed `tests/cmake/quality_controls.cmake` fixture and its registered test and CI roll-up wiring were reviewed at standard depth. No new defects were found. This focused update does not change the historical WR-01 finding above, which remains deferred as recorded in `17-REVIEW-DISPOSITION.md`.

## Focused Review Update (2026-12-06)

Reviewed the `libretro.host.disc_audio` harness, `capture_completed_content_trace`, and the affected test comment against the existing bounded-frame and PCM-parity contracts. BIOS startup can produce incomplete calls that withhold frontend callbacks while retaining queued audio; the revised disc test requires callback suppression, drains through mailbox completion, and compares the full captured PCM stream. PBP/CUE and legacy trace comparisons collect 1,200 completed fields with a bounded call ceiling and preserve the full video/audio digest comparison. Regional per-field cadence remains gating in the reset-free `libretro.host` selector. Buffer handling is bounded, incomplete/complete calls are accounted for, and no production delivery policy changed. Standards and spec review found no new findings; the historical WR-01 remains unchanged.
