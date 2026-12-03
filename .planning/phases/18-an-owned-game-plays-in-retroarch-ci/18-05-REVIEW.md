---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-03T19:34:22Z
depth: standard
files_reviewed: 7
files_reviewed_list:
  - .github/workflows/ci.yml
  - .github/workflows/nightly.yml
  - quality.json
  - scripts/ci-critical-path.sh
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/hygiene/tests.cmake
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: clean
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-03T19:34:22Z
**Depth:** standard
**Files Reviewed:** 7
**Status:** clean

## Summary

Reviewed the seven scoped files for the Phase 18 Plan 05 Windows path-portability change and the follow-up test-only Windows `FIND` collision. The current source consumes a sorted CMake-generated test path manifest; the shared selector retains `.github/workflows/ci.yml` and fails if it disappears. The `find` shim is placed first using the platform path separator, and the embedded-CR fixture stays within one manifest record before URI encoding. The updated workload fingerprint is `76b24c47d99c1839011f67f152e7ae24698e959c55b0c809b6dd338158bfa1bf`; CI, Nightly, hygiene, workflow assertions and the requirement use the 4,809-line ceiling. No findings remain. The reviewer did not run tests.

## Narrative Findings (AI reviewer)

No findings.

## Historical review record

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

## Focused review addendum: Hosted failure diagnostics and Windows environment restore (2026-12-02)

**Scope:** `.github/workflows/ci.yml`, `scripts/compat-doc.sh`, `scripts/compat-controls.sh`,
`tests/cmake/workflows.cmake`, and `tests/retroarch/verify.py`, relative to source head `447b53e5`.

**Result: 1 blocker, 1 warning.** The Windows command now explicitly invokes `%WINDIR%\System32\cmd.exe`, so PATH shadowing is addressed in all three setup steps. Docs freshness normalizes trailing CR characters and preserves a bounded byte-difference diagnostic; the CRLF control covers that behavior. These source changes still need Windows CI to confirm PowerShell and MSYS behavior. The prior macOS capture failure remains unaddressed by this patch: it enriches the identical-frame error but preserves the same failing distinctness predicate and frame selection.

### CR-01: Hosted game capture still fails the motion requirement

**Severity:** BLOCKER
**File:** `tests/retroarch/verify.py:89-94`
**Issue:** CI run [46847351608](https://github.com/szTheory/schwaystation/actions/runs/46847351608) demonstrated that the selected capture frames are identical. This patch only reports pixel statistics for that same equality case; it still raises `ValueError` and cannot make the hosted capture pass. Plan 05 requires distinct game-session frames before it can complete.
**Fix:** Resolve the actual video/output cause or select frame indices only after measuring them in the active game interval. Keep the distinctness assertion, then rerun the pinned RetroArch capture.

### WR-01: Workflow regression guard does not require the qualified command

**Severity:** WARNING
**File:** `tests/cmake/workflows.cmake:63`
**Issue:** The new guard rejects the exact string `cmd /c`, but the PATH-shadowing fault also occurs with a bare `cmd.exe /c`. That spelling would evade the guard even though it can resolve to the MSYS executable.
**Fix:** Assert that each of the three `vcvarsall` calls uses the qualified `%WINDIR%\System32\cmd.exe` path, or otherwise reject both bare spellings.

Reviewer: independent focused source review. No tests were run; Windows PATH/PowerShell and pinned RetroArch behavior remain hosted-only evidence.

## Focused review addendum: Playable-disc capture fix and workflow guard (2026-12-02)

**Scope:** `tests/fixtures/src/playable.asm`, `tests/fixtures/manifest.txt`, `tests/cmake/workflows.cmake`,
`.github/workflows/ci.yml`, `scripts/compat-doc.sh`, `scripts/compat-controls.sh`, and
`tests/retroarch/verify.py`, relative to source head `447b53e5`.

**Result: 1 blocker, no warnings.** The marker erasure saves the old marker before incrementing `s7`, clears its 5x5 rectangle before drawing the new marker, and does not touch the frame counter, snapshots, or controller polling. Neither `draw_rect` nor `sio_exchange` uses `t6`, so the saved coordinate survives those calls. The source SHA-256 matches its manifest row. The workflow guard now rejects both bare `cmd /c` and `cmd.exe /c`; the docs comparison and CRLF control remain source-consistent. Windows runtime behavior and the pinned RetroArch capture still require hosted confirmation.

The earlier capture blocker is superseded by the more specific GP1 encoding finding below: the new guest change does not currently issue the intended display-range command.

### CR-02: GP1 word uses command 0Ch and the wrong X2 field

**Severity:** BLOCKER
**File:** `tests/fixtures/src/playable.asm:49`
**Issue:** `0x0C600260` has command byte `0Ch`, X2=`600h`, and X1=`260h`; it is not GP1(06h) with X2=`C60h`. The intended encoding is `0x06C60260`: command byte `06h`, X2=`C60h`, X1=`260h`. With the display-width formula in `PSX-GPU-AND-GTE.md` §4.5, the intended range yields `((0xA00 / 10) + 2) & ~3 = 256` pixels. The current word cannot establish the intended display mode and leaves the actual capture fix unproven.
**Fix:** Restore the correctly packed GP1 word `0x06C60260` (or construct it explicitly from the command, X2, and X1 fields) and confirm the resulting capture on the pinned RetroArch host.

Reviewer: independent focused source review. No tests were run; hash equality was checked with `shasum -a 256`, and the hardware fields were verified against the cited project reference.

## Focused final re-review addendum: corrected GP1 word and marker erase (2026-12-02)

**Scope:** The final delta in `tests/fixtures/src/playable.asm`, `tests/fixtures/manifest.txt`,
`tests/cmake/workflows.cmake`, `.github/workflows/ci.yml`, `scripts/compat-doc.sh`,
`scripts/compat-controls.sh`, and `tests/retroarch/verify.py`, relative to source head `447b53e5`.

**Source review result: no remaining findings.** The prior CR-02 GP1 encoding blocker is corrected: `0x06C60260`
has command byte `06h`, X2=`C60h`, and X1=`260h`. The horizontal span is `0xA00`; at divider 10 the cited
width formula gives `((256) + 2) & ~3 = 256` pixels. The fixture saves the marker's prior X before advancing
it and draws a black 5x5 rectangle there before drawing the green marker at its new X. This leaves the frame
counter, snapshot values, and controller polling sequence intact; `draw_rect` and `sio_exchange` do not clobber
`t6`. `shasum -a 256 tests/fixtures/src/playable.asm` returned
`ddc8d7078ec5bf4a324ba3fa0272f30a58aa5a7e04103a0f158f08f26f304f98`, matching the manifest row.

The workflow guard now catches both bare `cmd /c` and `cmd.exe /c`, while all three setup commands invoke the
quoted `%WINDIR%\System32\cmd.exe` path directly. The docs freshness check strips only trailing carriage
returns before comparing generated and checked-in content; the control exercises CRLF input, restores its
temporary file to LF, and retains stale-content detection. Identical-frame failures still fail as required, and
now include the frame hash, color count, nonblack pixel count, and dimensions for diagnosis.

The prior identical-frame hosted run predates this corrected fixture, so it does not establish the result on
this head. Hosted-only evidence remains: the pinned macOS RetroArch job must show distinct indexed game frames,
finalized A/V capture, and the required PCM comparison; Windows CI must confirm the PowerShell/MSYS environment
restore and CRLF behavior. No tests or source edits were made during this re-review.

## Focused review addendum: byte-level compatibility-doc normalization (2026-12-02)

**Scope:** The new `scripts/compat-doc.sh` comparison and diagnostic lines, after Windows CI run
[46865107040](https://github.com/szTheory/schwaystation/actions/runs/46865107040) failed
`policy.compat_doc_fresh` on both Windows architectures.

**Result: 1 warning.** POSIX `tr -d '\015'` can remove carriage returns bytewise and is independent of AWK's
text-line handling, so it should normalize CRLF input. However, it removes every CR byte, including CR characters
inside a line. A stale checked-in document with an embedded CR can therefore compare equal after normalization,
although its content differs from the generated document. The check is meant to tolerate line-ending differences
while still rejecting stale content.

### WR-02: Preserve embedded carriage returns during freshness comparison

**Severity:** WARNING
**File:** `scripts/compat-doc.sh:76`
**Issue:** `tr -d '\015'` strips CR anywhere in either file rather than only the CR in a CRLF pair. This weakens
the freshness predicate and can hide an unrelated content difference.
**Fix:** Normalize only `CRLF` to `LF`, or reject CR bytes that are not immediately followed by LF before using
the normalized comparison. Keep a byte-preserving mismatch diagnostic. The exact Windows command/path behavior
is unproven until the corrected `policy.compat_doc_fresh` runs on Windows CI.

No tests were run and no source edits were made during this review.

## Final focused re-review addendum: line-ending validation (2026-12-02)

**Scope:** The final `scripts/compat-doc.sh` comparison and the `docs` control mutation in
`scripts/compat-controls.sh`, after CI run 46865107040.

**Result: Prior WR-02 resolved; 1 diagnostic warning remains.** The `od -An -v -t x1` byte stream checks
that every CR is immediately followed by LF before `tr -d '\015'` normalization. The new control retains the
positive CRLF case and inserts a lone CR before ordinary text for the negative case. This preserves embedded
CR differences and fixes the over-normalization concern. The command form is POSIX-compatible with the project
shells; `od` is already used by the repository on its supported hosts. The counted repository-check sources
remain exactly at the 4,714-line budget (`wc -l scripts/*.sh tests/cmake/*.cmake .githooks/*`). No tests were
run during this review.

### WR-03: Keep byte differences in embedded-CR diagnostics

**Severity:** WARNING
**File:** `scripts/compat-doc.sh:76-77`
**Issue:** When the new CR validator rejects an embedded CR, `||` short-circuits before either normalized
temporary file is created. The error path then runs `cmp -l` on those missing files with stderr suppressed, so
`first_byte_differences` is empty for the exact embedded-CR failure covered by the new control.
**Fix:** In the validation-failure path, compare the original files or report the offending byte offset from
the validator; only compare normalized files after they have been created.

No source edits were made during this re-review.

## Focused addendum: checksum stdin portability (2026-12-02)

**Scope:** Fingerprint generation in `scripts/ci-critical-path.sh` after the Windows preflight showed that GNU
`sha256sum` escaped the temporary filename with a leading backslash.

**Result: approved; no findings.** Both `sha256sum < "$stream"` and `shasum -a 256 < "$stream"` hash standard
input and emit the digest as field one without filename escaping. POSIX redirection works in Git Bash, macOS
and Linux, preserves the existing `awk` parsing and pipeline behavior, and adds no counted source lines. The
existing `policy.quality_metrics` check requires a lowercase hexadecimal fingerprint. No tests were run during
review.

## Focused addendum: Windows timestamp newline normalization (2026-12-02)

**Scope:** Validation of the active `CI required` start time in `scripts/ci-critical-path.sh` after the Windows
preflight reported `invalid current gate start time` for a valid timestamp fixture.

**Result: approved; no findings.** The new POSIX parameter expansion removes exactly one terminal CR produced
by Windows newline translation, while the existing anchored UTC regex continues to reject embedded CRs,
multiple trailing CRs and other malformed values. `printf '\r'` and the parameter expansion are valid in macOS
`/bin/sh` and Git Bash. The change replaces one counted line and does not change the repository-check budget. No
tests were run during review.

## Focused addendum: Windows timing-test diagnostic and preflight (2026-12-02)

**Scope:** The failure-only captured-output message in `tests/cmake/quality_controls.cmake` and the
Windows-only `policy.quality_metrics` preflight in `.github/workflows/ci.yml`, checked by
`tests/cmake/workflows.cmake`.

**Result: approved; no findings.** The diagnostic reports the subprocess output only when fingerprint
extraction fails. The preflight runs on both Windows matrix entries after CMake configuration and legacy
fixture preparation, before the long workflow test suite; it invokes the existing registered test and leaves
that test in the full suite. Prior failures of this test took 16.31 seconds on x64 and 33.37 seconds on ARM64,
so the expected green-run duplicate work is about 50 aggregate runner-seconds. No tests were run during review.

## Focused addendum: timing scratch directory recovery (2026-12-02)

**Scope:** `scripts/ci-critical-path.sh` scratch-directory creation and the 4,721-line budget wiring, after
Windows x64 passed `policy.compat_doc_fresh` on head `53fe1ae5` and a later hosted run exposed a missing
`/tmp/schway-ci-path.<pid>` directory.

**Result: no findings.** `mktemp -d` atomically creates a unique directory under `RUNNER_TEMP`, falling back
to `TMPDIR` and then `/tmp`; the quoted path handles spaces, and the existing quoted `rm -rf "$tmp"` trap only
removes the path created for this invocation. POSIX parameter expansion and `mktemp -d ...XXXXXX` match the
workflow's Bash/Git Bash environment and an existing `RUNNER_TEMP` convention in `scripts/compat-ratchet.sh`.
The inventory measures 4,721 lines, and CI, Nightly, hygiene, both workflow assertions, and REQUIREMENTS all
use that limit. No tests were run.

## Final focused addendum: Git CRLF comparator and budget (2026-12-02)

**Scope:** The replacement comparator in `scripts/compat-doc.sh`, the CRLF/embedded-CR/terminal-bare-CR
controls in `scripts/compat-controls.sh`, and the 4,717-line budget wiring in `.planning/REQUIREMENTS.md`,
`.github/workflows/{ci,nightly}.yml`, `tests/cmake/workflows.cmake`, and `tests/hygiene/tests.cmake`.

**Result: 1 blocker; no comparator or control findings.** `git diff --no-index --quiet` uses status 0 for equal
files and status 1 for differences; the script preserves that status and fails closed for both differences and
comparator errors. `--text`, `--no-ext-diff`, `--no-textconv`, and disabled autocrlf keep the result byte-based
apart from the requested CR-at-EOL rule. Git's xdiff implementation ignores CR only for CRLF-terminated records
and explicitly preserves CR on an incomplete final record. Thus the positive CRLF control and both negative
controls exercise the requested distinctions. The independent inventory count is 4,722 newline-terminated
lines (`wc -l scripts/*.sh tests/cmake/*.cmake .githooks/*`), matching `line_budget.cmake`'s newline count; all
active references currently limit it to 4,717. No tests were run.

### CR-03: Repository-check budget is five lines below the measured inventory

**Severity:** BLOCKER
**File:** `.github/workflows/ci.yml:78`, `.github/workflows/nightly.yml:183`, `tests/hygiene/tests.cmake:9`,
`tests/cmake/workflows.cmake:68,81`, `.planning/REQUIREMENTS.md:36`
**Issue:** The source inventory contains 4,722 lines, but both workflow preflights and the registered hygiene
gate enforce 4,717. The gate therefore fails on the current tree, and its workflow regression assertions and
requirement rationale repeat the same undersized threshold.
**Fix:** Set the active limit and the workflow-selector expectations to the measured 4,722 lines, and update the
requirement's exact-total rationale. Keep the same file patterns and measurement method.

No source edits or tests were made during this review.

**Resolution (2026-12-02):** CR-03 is resolved in the current tree. CI, Nightly, the hygiene budget gate,
both workflow-selector assertions, and REQUIREMENTS now consistently use the measured 4,722-line inventory.
No tests were run for this confirmation.

## Final review addendum: shell read-line normalization

**Scope:** The reviewed successor after both Windows architectures on head `cb8595f8` failed the positive CRLF
control; current `scripts/compat-doc.sh`, `scripts/compat-controls.sh`, and the 4,730-line budget wiring.

**Result: no findings.** The `read -r` loop emits only LF-terminated records, strips one CR only at the end of a
complete record, and rejects any other CR. A final unterminated record is not emitted, so comparison rejects a
bare terminal CR. Controls cover CRLF acceptance, embedded CR rejection and terminal bare-CR rejection. The
exact 4,730-line ceiling is wired to CI, Nightly, hygiene and workflow controls, and the change is recorded in
REQUIREMENTS. The reviewer ran no tests; local checks followed this review.

## Current focused review

No findings. The POSIX `read -r` normalizer removes only a trailing CR from complete lines; embedded CR causes failure, and an unterminated final record is omitted so `cmp` rejects it. The terminal bare-CR control covers that case. The measured increase from 4,714 to 4,730 repository-check lines is justified by the Windows CRLF failure and is wired into CI, Nightly, hygiene, and workflow tests. Tracked NUL bytes are rejected by the existing hygiene scan.

## Final focused re-review addendum: stale-doc diagnostic fallback (2026-12-02)

**Scope:** The final stale-doc diagnostic fallback in `scripts/compat-doc.sh` and the complete current
compatibility-doc comparison/control delta.

**Result: WR-03 resolved; no remaining source findings.** On a failed check, the diagnostic now uses normalized
temporary files when both were created and otherwise compares the original generated and current documents.
The embedded-CR validation failure therefore reaches `cmp -l` with existing inputs, while a content mismatch
after successful normalization is compared without line-ending noise. The CR-only-before-LF scan prevents the
fallback from weakening the freshness predicate; the positive CRLF control and embedded-CR negative control
exercise the respective intended cases. The counted repository-check files remain at 4,714 lines. No tests were
run during this re-review.

No source edits were made during this re-review.

## Focused addendum: Windows active-job timestamp validation (2026-12-02)

**Scope:** The active `CI required` start-time validation in `scripts/ci-critical-path.sh:69` and its nearby
`quality_controls.cmake` coverage.

**Result: No findings; WR-04 is withdrawn after checking the hosted control path.** The POSIX `case` pattern
matches the complete fixed-width UTC timestamp, and the parameter expansion strips exactly one terminal CR.
The byte dump is evaluated only in the failure arm and uses `printf '%s'` before `od`, so timestamp contents
are not interpreted as a format string. `gate_case(required_match ...)` builds an active `CI required` job and
executes the assembled production gate and timing shell using the workflow's Git Bash shell; the Windows
quality-metric preflight runs this test on both Windows matrix jobs. Hosted run 46919348652 showed ARM64 passing
and x64 failing at the previous `printf | grep` check after the CR trim, confirming this control reaches the
same Windows newline-conversion path. Replacing that validator with the shell `case` is therefore covered by
the existing integration control; a synthetic CR in the JSON value would test malformed API data and is not
needed to exercise the observed regression.

No tests were run and no source edits were made during this focused review.

## Current focused addendum: Windows timing portability (2026-12-03)

**Scope:** `scripts/ci-critical-path.sh`, CI and Nightly budget wiring, hygiene/workflow assertions,
`quality.json`, Phase 18 requirements and Plan 05 bookkeeping.

**Result: No findings.** The numeric `awk` maxima preserve the validated integer calculation. The script sorts
paths in one JSON array and decodes it in one jq process. A single newline probe distinguishes jq's Windows
CRLF output from POSIX LF output, so both file-open passes remove only a transport CR and preserve literal path
control characters. The early Windows preflight remains before media setup, and the complete workflow suite remains later. The measured
repository-check total is 4,725 lines, with every active ceiling synchronized. No tests were run during review.

The local timing producer subsequently measured fingerprint
`49b33ecae299645434b8408883a14840d3c5a8b4daf13e8ff4a85e09cff790eb` from the tracked workload projection with
current tracked edits; only `quality.json`'s hash was updated, and the 2,249–3,293 second bounds are unchanged.

## Earlier focused re-review: CRLF transport (superseded by follow-up below)

**Scope:** The final `scripts/ci-critical-path.sh` URI decoder, the CRLF and PATH controls in
`tests/cmake/quality_controls.cmake`, CI/Nightly budget wiring, and the current `quality.json` fingerprint.

**Result: No findings.** The PATH override is one quoted `cmake -E env` argument, so the Windows semicolon
separator stays inside the value. The CRLF shim removes a terminal CR already emitted by native jq before it
adds the simulated CRLF record ending. The production decoder removes that transport CR before URI decoding
and runs under `LC_ALL=C`, preserving percent-decoded UTF-8 bytes. POSIX exercises a non-ASCII filename with
an embedded literal CR; Windows uses valid filesystem names and asserts the CRLF transport leaves the ordinary
workload fingerprint unchanged. The source, test and workflow changes are reflected in the refreshed workload
fingerprint `4036d7a99f7f7a869e57828ee1187dee4cea2efe0c75a3d339a46c399de28c27`. CI, Nightly, hygiene,
workflow assertions and the requirement agree on the 4,784-line ceiling. No tests were run by this reviewer.

## Final follow-up review: Windows test path manifest (2026-12-03)

**Scope:** `scripts/ci-critical-path.sh` test-mode input enumeration and `tests/cmake/quality_controls.cmake`
manifest generation, host path separator, and failing `find` shim.

**Result: No findings.** The manifest includes dot-prefixed `.github` paths; production and test inputs still
pass through the same workload selector and missing-workflow assertion. The embedded CR remains inside one
manifest record and is URI encoded before line transport. The failing shim is first in PATH using a quoted
platform-appropriate separator, so Windows command resolution cannot silently bypass the regression check.
CMake's recursive glob includes dot-prefixed entries. The reviewer ran no tests.

## Focused addendum: deterministic playable CUE output (2026-12-03)

**Scope:** `cmake/CanonicalizePlayableCue.cmake`, playable-fixture build wiring, fixture control registration,
and its inventory row.

### Standards

No documented-standard violation remains. The first review flagged repeated expected CUE text as a small
duplication; it was consolidated into one shared CMake value and confirmed resolved.

### Spec

No blocking code finding. The normalizer changes only line endings, rejects bare carriage returns and rejects
track-layout drift. The fixture test also checks that the actual generated output is already canonical. The
changed-head Windows ARM64 and required CI result is still pending.

Reviewer: independent read-only review, gpt-6-luna xhigh. The reviewer did not run tests.

## Focused addendum: raw-byte playable CUE canonicalization (2026-12-03)

**Scope:** `cmake/CanonicalizePlayableCue.cmake`, including the hosted Windows ARM64 CUE mismatch follow-up.

**Result: No findings.** The producer now reads exact bytes as hex, accepts only the expected LF/CRLF CUE
layout (including mixed CRLF/LF normalization), rejects bare CR and layout drift, and writes through
`file(CONFIGURE ... NEWLINE_STYLE UNIX)` so Windows text-mode newline translation cannot preserve CRLF.
The fixture control compares the generated CUE's raw bytes, verifies its CRLF input really is CRLF, and
checks both LF and CRLF cases finish as the exact LF bytes. The producer's output and control use the same
`PROJECT_BINARY_DIR/fixtures/playable/playable.cue` path, so the previous text-mode false pass is covered.
The reviewer did not run tests.

Reviewer: the agent (gsd-code-reviewer), gpt-6-luna xhigh.

## Post-review hosted confirmation (2026-12-03)

The reviewed raw-byte correction passed on PR #52 head `01a396b66878b02fa67270d4059bb02c203de00a` in
[CI run 47213079068](https://github.com/szTheory/schwaystation/actions/runs/47213079068). Windows ARM64 completed
its build/test/package job and `hash-equality` reported eight identical files; `CI required`, the pinned
RetroArch A/V host job, release rehearsal and cleanup also passed. This confirms the earlier pending review note;
the reviewer did not run tests.
