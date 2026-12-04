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

## Focused review addendum: Plan 18-06 (2026-12-03)

**Scope:** Current Plan 18-06 diff only in `tests/retroarch/verify.py`, `tests/retroarch/run_retroarch.cmake`, `tests/retroarch/config_controls.cmake`, `tests/fixtures/tests.cmake`, and `tests/fixtures/inventory.txt`.

**Result: Three warnings.** BSV v2 frame records, event sets, back-references, checkpoint bounds, and the legacy final-Cross-only mutation are checked. The schedule transformation preserves non-input bytes and the CMake game-mode run performs normalization before replay and capture. The gaps below leave incomplete movies, unverified host-frame alignment, and stale screenshot evidence able to pass.

### WR-P06-01: Require the BSV movie to cover the full requested run

**Severity:** WARNING
**File:** `tests/retroarch/verify.py:219-232`
**Issue:** `expected_movie_snapshots()` only requires that every schedule row fit within `frame_count`. It accepts a BSV that ends immediately after the last scheduled event, even though `MODE=game` requests `FRAMES` frames and the replay is later captured for that full duration. Since the schedule is neutral after its final event, the short BSV normalizes successfully and can silently leave the rest of the capture outside the canonical input stream.
**Fix:** Pass the expected frontend frame count into `schedule-bsv` and `normalize-bsv` and require the BSV frame count to match the measured offset contract (for example, `frame_count + FRAME_OFFSET == FRAMES`). Add a control for a movie truncated after the final scheduled event.

### WR-P06-02: Verify the schedule offset against RetroArch's actual frame output

**Severity:** WARNING
**File:** `tests/retroarch/run_retroarch.cmake:144-170`
**Issue:** The canonical BSV is generated and normalized with the same caller-supplied `FRAME_OFFSET`. The one-frame control is only normalized in Python; it is not played through RetroArch. Therefore a wrong offset can pass the canonical comparison and the shifted control together. The later capture checks only that fixed frames 600 and 1200 differ (`run_retroarch.cmake:312-325`), so it does not establish that a scheduled button edge reaches the game on the mapped frame.
**Fix:** Validate the offset against actual host/guest frame evidence for a scheduled edge, such as adjacent captures plus a guest frame marker, and run the shifted control through the host path or compare it against that evidence. Keep the offset anchored to an observed frame mapping rather than using it only as a shared normalization parameter.

### WR-P06-03: Remove the neutral screenshot before checking it

**Severity:** WARNING
**File:** `tests/retroarch/run_retroarch.cmake:128-141`
**Issue:** The neutral screenshot is written to `${SHOT}.neutral.png` and checked after the seed run, but only `${SHOT}.game.png` and the recording are removed before the run (`run_retroarch.cmake:106-110`). Because the screenshot is outside the freshly cleared `RA_DIR`, an older file can satisfy the existence check if the current seed run fails to produce its screenshot.
**Fix:** Remove `${SHOT}.neutral.png` before invoking RetroArch, then keep the existing post-run existence check.

_Focused review: 2026-12-03T23:35:04Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

### Plan 18-06 finding disposition

- **WR-P06-01:** addressed by exact expected-frame arguments to both mapping commands and a short-movie negative control.
- **WR-P06-03:** addressed by removing the neutral screenshot before its producing run.
- **WR-P06-02:** the host path now compares runner and captured frames immediately before and at the scheduled Cross edge, then runs a one-frame-shifted replay and requires its pre-edge frame to differ. The structural control is implemented; the finding stays pending until the pinned hosted capture establishes the actual mapping.

## Focused review addendum: Plan 18-07 (2026-12-03)

**Scope:** Plan 18-07 changes in `tests/retroarch/action.yml`,
`tests/retroarch/run_retroarch.cmake`, `tests/retroarch/verify.py`,
`tests/cmake/workflows.cmake`, `tests/fixtures/tests.cmake` and
`tests/fixtures/inventory.txt`.

**Result: No findings.** An initial concern that `normal_disc_boot=pass` was
unconditional was withdrawn after reviewing the complete accepted-run path.
Each session uses the generated disc, copies OpenBIOS, and configures full boot.
Before its pass summary is written, it must match RetroArch frames around the
first Cross edge exactly against runner frames produced with the same disc,
BIOS and canonical inputs; it must also reject the one-frame-shifted replay.
The runner's normal-disc fixture separately checks the BIOS digest, guest
mailbox and authored `PLAY` entry record. The remaining frame/sample mapping
still requires the pinned hosted RetroArch run; it is not inferred from these
local controls.

## Final source review: Plan 18-08 (2026-12-03)

**Scope:** The selected Phase 18 implementation, including
`tests/fixtures/src/playable.asm`, `cmake/PlayableFixture.cmake`, the RetroArch
parser/mapping/results path, the composite host action, the pinned workflow
routes, and the predicates inventoried in `18-HOST-CONTRACT.md`.

**Result: No findings.** The guest mailbox checks scheduled Cross edges, score,
position, pitch and frame progress. The host path preserves the existing
no-content, cards, record/replay, tone, fast-disc, parser, pixel and dimension
checks, and validates normal-disc frames against the full-boot runner. The
OpenBIOS restore key is scoped to repository, run, attempt, source commit and
pinned build inputs; consumers require that exact cache hit and have no
fallback key. Generated captures remain in job-local build storage, with no
host media upload. The pinned hosted frame/sample mapping remains an execution
measurement, not an unresolved source-review finding.

The first final-workflow attempt exposed a stale mutation in the CI timing
control: it still changed a removed `MODE=game-av-capture` string and therefore
expected a new fingerprint after a no-op edit. The mutation now changes the
live `FRAME_OFFSET` in both accepted game commands; the focused quality test
passes and still verifies semantic host-action changes. This is a harness
repair, not a new playability requirement.

### Plan 18-08 integration follow-up review (2026-12-03)

**Scope:** The selected-frame conversion in `tests/retroarch/action.yml` and
`tests/retroarch/run_retroarch.cmake`, pinned FFmpeg decoder capability checks,
their CMake/workflow regressions, the bounded GitHub API retry, and cleanup of
native-resolution BMP intermediates.

**Result: Findings resolved.** The first hosted failure was caused by passing
PNG to a minimal FFmpeg build without a PNG decoder. The follow-up review then
found that the authored runner image was 256x240 while the recorder contract is
320x240. The runner reference now uses the pinned FFmpeg BMP decoder and point
scaler to match RetroArch 1.22.2's recorder scaling path; the shifted-control
image strips color metadata before comparison. The exact-run media helper also
checks that FFmpeg advertises the decoder it needs. A final cleanup review found
that a partial `sips` output could remain on failure; the CMake failure branch
now removes it and the composite action uses a task-scoped exit trap. The
conversion, sizing and cleanup paths have focused regression checks. The
independent reviewer reported no remaining findings. The scaled pixel equality
and actual host-to-runner frame mapping still require the selected hosted run.
The scaling decision is supported by the pinned
[RetroArch v1.22.2 recorder source](https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_ffmpeg.c#L1253-L1272).

### Plan 18-08 libretro disc-identity repair (2026-12-03)

**Scope:** `libretro/libretro.c` disc descriptor identity derivation and the
`libretro.content.boot` state round-trip fixtures in `tests/libretro/host.c`.

**Finding and disposition:** The first repair draft treated any non-empty boot
name as a serial. The probe uses `PSX.EXE` as a fallback when it cannot extract
a recognized disc serial, so this could assign identical identities to
unrelated serial-less discs. The adapter now leaves identity unavailable unless
the probe returned a recognized serial. The host regression proves that a
recognized-serial ISO saves, loads and re-saves byte-identically, while a
PSX.EXE-only ISO cannot be serialized. Temporary fixture paths are removed on
normal and failure paths.

**Result: No remaining findings.** The independent reviewer checked the final
diff, ISO/SYSTEM.CNF paths, identity guard and cleanup. The focused
`libretro.content.boot` test passes.
