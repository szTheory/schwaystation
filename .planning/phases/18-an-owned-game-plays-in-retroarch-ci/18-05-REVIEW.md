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

The reviewer rechecked the initial post-CI fixes in `cmake/FixtureMediaToolchain.cmake`,
`tests/fixtures/media_toolchain_controls.cmake`, `libretro/libretro.c`, `tests/libretro/host.c`,
`docs/libretro.md`, and `tests/retroarch/run_retroarch.cmake`. The explicit `openbios.bin` choice and
per-capture options match the staged checked BIOS and preserve full-boot behavior; the test assertion matches
the advertised BIOS options. The reviewer also approved passing GNU Make's selected `SHELL` on the command line,
but the subsequent hosted run disproved that Windows fix: its FFmpeg AWK dependency recipe still lost a
backslash. That shell change is superseded. Hosted BIOS capture and Windows verification remain required.

Reviewer: focused `gsd-code-reviewer` agent, gpt-6-luna xhigh.

## Focused review addendum: Windows FFmpeg dependency scanner fix (2026-12-01)

**Scope:** `cmake/FixtureMediaToolchain.cmake`, `tests/fixtures/media_toolchain_controls.cmake`, and the
Plan 05/evidence updates for the Windows FFmpeg build failure in CI run 46766351766.

**Result: No findings.** FFmpeg 8.0.3's `ffbuild/common.mak` invokes the `CCDEP`/`CXXDEP`/`HOSTCCDEP`
command as a separate first recipe line, followed by the normal compiler invocation. GNU Make command-line
assignments therefore suppress those optional scanner commands without suppressing compilation or linking.
The helper removes the FFmpeg source, install prefix, and build directory before every cache-miss build and
re-extracts the pinned archive; when the cache is valid, it skips building. Disabling incremental depfiles is
safe under those cache semantics. The remaining generated `ASDEP` serves `%.S` rules; the configured Windows
x86_64 assembly path uses NASM `.asm` files, with its separate `X86ASMDEP` variable, so it does not leave this
MSVC include-scanner path active. The regression control checks all three assignments and both Make calls.

The evidence accurately records the malformed AWK command from the failed hosted run, distinguishes canceled
lanes from independent results, and labels the new fix as under review with local controls and hosted Windows
verification still pending. No tests were run as part of this review.

## Focused review addendum: MSVC float fallback and legacy BIOS list (2026-12-02)

**Scope:** `cmake/FixtureMediaToolchain.cmake`, `tests/fixtures/media_toolchain_controls.cmake`, and
`libretro/libretro.c`.

**Result: No findings.** The preflight is guarded by the Windows-host path, compiles and runs with bounded
timeouts, and removes its temporary source/object/executable on completion. The fallback edit targets only
the standalone `CPPFLAGS` include token and runs after the preflight and before FFmpeg compilation. Regression
controls cover adjacent flags, similarly named paths, other variables, and the no-fallback case. The legacy
BIOS list now matches the existing core-options-v2 list.

Reviewer: independent focused source review. No tests were run during review.

## Focused review addendum: MSVC precision mode, capture contract, and WASI allowance (2026-12-02)

**Scope:** `cmake/FixtureMediaToolchain.cmake`, `tests/fixtures/media_toolchain_controls.cmake`,
`tests/retroarch/run_retroarch.cmake`, `.github/workflows/ci.yml`, `.planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md`,
and the Plan 05 capture evidence.

**Result: No findings.** Windows now selects `/fp:precise`, matching the intended Unix policy and avoiding the
documented `/fp:strict` C2099 constant-folding failure. The regression control asserts that selected mode,
and the generated configuration identity includes the flag. The RetroArch video width and size bound both
match the observed 320x240 stream; audio failure output is limited to file size and its 12-byte header. The
WASI 12-minute timeout follows the measured setup and prior full-suite time, leaving about 2m30 without
changing the CTest command or inventory guard. Its workflow control ran before this focused re-review; no
tests were run by the reviewer.

Reviewer: independent focused `gsd-code-reviewer` agent.

## Focused review addendum: Windows ARM64 FFmpeg host-link target (2026-12-02)

**Scope:** `cmake/FixtureMediaToolchain.cmake`, `tests/fixtures/media_generator.py`, and
`tests/fixtures/media_toolchain_controls.cmake`, after CI run 46832553084 exposed a Windows ARM64
`bin2c.exe` host-link mismatch.

**Result: No findings.** FFmpeg's `HOSTCC`/`HOSTLD` settings use separate host flags, so the explicit x64
target now reaches the host compiler and linker while the runner's x64-target CRT environment is active. The
early Clang probe now compiles and links before FFmpeg configure/build, and the identity validator requires the
host compiler and linker settings to remain recorded in `target-flags`. The unsupported clang-only target
linker switch was removed because FFmpeg routes target links through its MSVC linker wrapper; a source control
rejects that switch without affecting the macOS linker option. Focused media-generator and toolchain controls
passed before this review; Windows ARM64 hosted validation is still required.

Reviewer: independent focused agent review. No edits or tests were made by the reviewer.

## Focused review addendum: Complete Windows link preflight (2026-12-02)

**Scope:** `cmake/FixtureMediaToolchain.cmake` and `tests/fixtures/media_toolchain_controls.cmake`, after
CI run 46836629928 showed missing executable link requirements in the early Windows target probe.

**Result: No findings.** The probe now defines `main` and passes `/SUBSYSTEM:CONSOLE` after `/link`, which
lets clang-cl forward the subsystem requirement to either Microsoft LINK or ARM64 `lld-link`. The CMake
control checks both additions. The focused control passed; the reviewer did not edit files or run tests.

Reviewer: independent focused agent review.
