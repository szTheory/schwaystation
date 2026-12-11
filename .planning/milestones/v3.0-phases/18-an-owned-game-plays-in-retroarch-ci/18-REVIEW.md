---
phase: 18-an-owned-game-plays-in-retroarch-ci
reviewed: 2026-12-04T16:31:05Z
depth: standard
files_reviewed: 27
files_reviewed_list:
  - .github/workflows/ci.yml
  - cmake/FixtureMediaToolchain.cmake
  - cmake/PlayableFixture.cmake
  - docs/testing.md
  - docs/playability-testing.md
  - docs/embedding.md
  - libretro/libretro.c
  - quality.json
  - scripts/classify-changes.sh
  - src/state.c
  - src/state.h
  - src/state_diagnostic.h
  - tests/cmake/ci_route_controls.cmake
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/core/inventory.txt
  - tests/core/test_state.c
  - tests/core/tests.cmake
  - tests/fixtures/media_generator.py
  - tests/fixtures/media_toolchain_controls.cmake
  - tests/fixtures/playable.xml
  - tests/fixtures/manifest.txt
  - tests/libretro/host.c
  - tests/retroarch/action.yml
  - tests/retroarch/run_retroarch.cmake
  - tests/retroarch/config_controls.cmake
  - tests/retroarch/verify.py
findings:
  critical: 0
  warning: 1
  info: 0
  total: 1
  necessity: 0
status: issues_found
---

# Phase 18: Code Review Report

**Reviewed:** 2026-12-04T16:31:05Z
**Depth:** standard
**Files Reviewed:** 27
**Status:** issues_found

## Current selected-head review (2026-12-04)

Reviewed the current Phase 08 implementation scope at standard depth. The selected source head is
`e1f561c03b7ccce62674d7f0bc7023a3fa754df8`, with no source changes after it. No code, security, or CI
correctness defect was confirmed. One current documentation statement is stale: the exact selected-head
hosted run already established the PCM and Cross-edge predicates that the guide says remain pending.

## Narrative Findings (AI reviewer)

### WR-02: Stale hosted-proof wording in playability guidance

**Severity:** WARNING
**File:** `docs/playability-testing.md:36-37`
**Issue:** The guide says the next successful pinned-host run must prove exact whole-stream PCM equality and
both Cross-edge image matches. PR CI run [47364699451](https://github.com/szTheory/schwaystation/actions/runs/47364699451),
RetroArch job [145151513502](https://github.com/szTheory/schwaystation/actions/runs/47364699451/job/145151513502),
already proved those predicates on the selected head. The wording misstates the evidence and can prompt an
unnecessary hosted rerun.
**Fix:** State that the exact-head run proved these predicates and link the run or its evidence artifact.

The dated review history and dispositions below are preserved as historical records; this finding is the
current standard-depth result.

## Prior review summary (2026-12-04T09:33:26Z)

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

## Prior narrative findings (AI reviewer)

All reviewed files meet quality standards. No blocking findings remain.

---

_Reviewed: 2026-12-04T09:33:26Z_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Selected video-index correction re-review (2026-12-04)

The exact-head Mac run passed both Cross-edge comparisons and exact A/B and runner PCM equality, then failed only
when comparing zero-based Matroska frame index 600 against runner frame 601. The edge path labels captures
one-based, extracts video index `label - 1`, and matches labels 518/519 against runner frames 519/520. The
selected index therefore maps to runner frame `index + 2`, not `index + 1`.

The correction gives those domains separate names: `CAPTURE_FRAME_OFFSET=1` for one-based capture labels and
`VIDEO_INDEX_OFFSET=2` for zero-based Matroska indexes. The action generates runner frames 602/1202 for selected
indexes 600/1200; the per-run and consolidated manifests validate both offsets. Edge, replay-preflight and
shifted-control mappings continue to use the capture-label offset. Static workflow/config controls and Python
result controls assert these distinct mappings. No exact image, PCM, count, or motion predicate was weakened.

Independent re-review found no missed offset consumer or remaining blocker. The repaired selected-frame
mapping still requires exact hosted confirmation before phase verification.

_Reviewer: phase18_offset_audio_candidate_review (independent re-review)_

## Plan 08 split-offset candidate review (2026-12-04)

Reviewed the uncommitted input-offset 2 / video-offset 1 candidate and 1,501-frame runner PCM reference. The mapping split is propagated through BSV scheduling, replay preflight, selected frames, CLI arguments and manifest validation. PCM remains exact-count and exact-byte equality with a zero-sample prefix; the reference alone extends to 1,501 runner calls. The temporary libretro and runner trace hooks and their action steps have been removed.

### WR-01: Exact edge comparison no longer checks the neutral frame before Cross

**Severity:** WARNING
**File:** `tests/retroarch/run_retroarch.cmake:452-456`
**Issue:** With input offset 2, the schedule's Cross at runner frame 520 is recorded at BSV movie frame 518 and applied on RetroArch callback 519. The current `frame_before_cross = first_cross_frame - 1` still starts the image checks at capture label 519, then checks 520. Both captures occur after Cross; the exact positive predicate no longer checks the neutral frame immediately before the edge. The separate shifted-input negative control does not substitute for that positive pre-edge equality and can leave an early-by-one canonical mapping undetected.
**Fix:** Derive the first captured Cross frame from the BSV/input mapping (`first_cross_frame - input_frame_offset + 1` for the current one-based callback labels), then compare the preceding and Cross frames. Keep the shifted replay's stop frame and its neutral runner reference in explicitly named frame domains.

### IN-01: Edge result labels still report input-frame numbers as runner video frames

**Severity:** INFO
**File:** `tests/retroarch/verify.py:443,523`
**Issue:** `edge_runner_frames` is emitted as `first_cross_frame - 1, first_cross_frame` (`519,520`), while the current edge loop compares capture labels 519 and 520 to runner frames 520 and 521 because of video offset 1. The failure message in `run_retroarch.cmake:468` likewise calls the expected runner frame `${frame}` although it invokes the runner at `${expected_runner_frame}`. These labels would misstate or obscure the measured frames in the job summary and failure output.
**Fix:** Compute and report input-schedule edges, captured-video labels, and runner reference frames separately; use `expected_runner_frame` in the runner failure message. Assert `edge_runner_frames=520,521` in the game-result self-test after correcting the positive edge window.

---

_Reviewed: 2026-12-04_
_Reviewer: the agent (gsd-code-reviewer)_
_Depth: standard_

## Plan 08 split-offset candidate re-review (2026-12-04)

**WR-01 disposition: RESOLVED.** The first captured Cross label is now derived from the schedule edge and input offset (`first_cross_frame - INPUT_FRAME_OFFSET + 1`). With the fixture edge at runner frame 520 and input offset 2, the compared capture labels are 518 (neutral pre-edge) and 519 (Cross post-edge); video offset 1 maps them to runner frames 519 and 520. The one-frame-shifted replay stops at pre-edge label 518 and compares against that same-tick neutral runner frame 519.

**IN-01 disposition: RESOLVED.** Both the per-run `game-predicates.txt` and consolidated result manifest report `edge_capture_frames=518,519` and `edge_runner_frames=519,520`; `verify.py` derives and checks those pairs from the BSV schedule and the distinct offsets. Selected game video indices remain zero-based 600 and 1200, with runner global frames 601 and 1201.

The PCM reference still comes from 1,501 runner frames while each host capture is bounded to 1,500 callbacks. With the configured zero-frame prefix, the game-path capture requires `exact-count`, and result validation requires the raw capture length to equal the reference length and the complete byte streams to match. The one-extra-frame diagnostic path does not accept that alignment in game mode. Temporary Phase 18 trace instrumentation is removed from `libretro/libretro.c`, `libretro/CMakeLists.txt`, and `runner/main.c`; the unrelated existing runner `--trace` feature remains. `git diff --check` passes. No blocking findings remain.
