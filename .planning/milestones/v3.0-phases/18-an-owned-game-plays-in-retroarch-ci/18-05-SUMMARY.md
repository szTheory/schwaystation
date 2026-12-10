---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "05"
subsystem: ci
tags:
  - retroarch
  - cross-platform
  - audio-video
requires:
  - phase: 18-04
    provides:
      - Per-consumer fixture media and exact-run OpenBIOS cache
provides:
  - Proven pinned RetroArch A/V capture from a normal OpenBIOS playable-disc session
  - Byte-exact LF normalization for the generated playable CUE across Windows, WASI, BE32 and native builds
  - A stable raw-byte control that distinguishes line-ending parity from layout drift
affects:
  - 18-06
  - 18-07
actuals:
  tasks: 2
  commits: 37
plan_head_before: 8a198f159f41048651f32c6469d7892d7d83f31c
plan_head_after: 01a396b66878b02fa67270d4059bb02c203de00a
tech-stack:
  added: []
  patterns:
    - Read generated CUE files as raw hexadecimal bytes when their hashes are compared across operating systems
    - Write canonical fixture text with explicit Unix newlines and assert the actual output bytes
key-files:
  created: []
  modified:
    - cmake/CanonicalizePlayableCue.cmake
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/verify.py
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CAPTURE-EVIDENCE.md
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-05-REVIEW.md
key-decisions:
  - Preserve all cross-platform, BE32, WASI, RetroArch, release rehearsal and cleanup gates
  - Do not refresh the CI workload fingerprint or widen timing bounds from this different, non-final Phase 18 route
requirements-completed: []
coverage:
  - id: P05-01
    description: "Pinned RetroArch captured finalized normal-disc A/V with exact runner-matching nonzero PCM."
    requirement: PLAY-01
    verification:
      kind: e2e
      ref: "https://github.com/szTheory/schwaystation/actions/runs/47213079068/job/144635558472"
      status: pass
    human_judgment: false
  - id: P05-02
    description: "All eight generated hash files match, including the raw playable CUE from Windows ARM64."
    requirement: PLAY-02
    verification:
      kind: integration
      ref: "https://github.com/szTheory/schwaystation/actions/runs/47213079068/job/144666044247"
      status: pass
    human_judgment: false
  - id: P05-03
    description: "LF and CRLF inputs normalize to exact LF bytes; bare CR and track-layout drift are rejected."
    requirement: PLAY-01
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^fixtures[.]playable[.]cue_controls$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
status: complete
completed: 2026-12-03
duration: Not measured
---

# Phase 18 Plan 05: Pinned RetroArch A/V and byte-exact playable CUE

**The pinned RetroArch A/V route passed on the changed head, and all CI hash producers now emit the same raw playable CUE bytes.**

## Accomplishments

- Fixed the remaining Windows ARM64 mismatch. CMake's text-mode read normalized CRLF before the test compared
  contents, although cross-platform hash comparison measures raw bytes. The canonicalizer now reads raw hex,
  accepts only the expected LF/CRLF layout (including mixed line endings), rejects bare CR and unexpected track
  layout, and writes with explicit Unix newlines. The actual generated file and LF/CRLF controls are checked as
  exact bytes.
- Independently reviewed the correction with no remaining findings. Local focused CTest passed, and the full
  local CI workflow passed 753/753 tests, produced all three packages, and passed 8/8 release checks. Local
  hygiene passed all 22 checks.
- Changed-head CI run 47213079068 passed every required job. Windows ARM64 hash parity, all eight hash files,
  the 1,500-frame pinned RetroArch capture, release rehearsal and cleanup passed.
- The host recording contained 1,500 distinct FFV1/bgr0 320x240 frames and nonzero PCM s16le stereo at 44,100
  Hz (1,104,609 samples / 4,418,436 bytes), exactly count-aligned with the runner reference at SHA-256
  `6b908dd371bf43adff3d0476e97392f103670d730dcdb4c9c64b8f7c703e0d49`.

## Verification and CI efficiency

| Check | Result |
| --- | --- |
| `cmake --preset ci` | Exit 0 |
| `cmake --build --preset ci --target schwaystation-playable-fixture` | Exit 0 |
| `ctest --test-dir build/ci -R '^fixtures[.]playable[.]cue_controls$' --output-on-failure --no-tests=error` | Exit 0; 1/1 |
| `cmake --workflow --preset ci` | Exit 0; 753/753 tests, three packages, 8/8 release checks |
| `cmake --workflow --preset hygiene` | Exit 0; 22/22 |
| `act pull_request --workflows .github/workflows/ci.yml --dryrun --platform ubuntu-26.04=ubuntu:26.04 --action-cache-path /private/tmp/schwaystation-phase18-actdryrun` | Exit 0; generic workflow graph parsed; no containers created |
| `git diff --check` | Exit 0 |
| Hosted CI [47213079068](https://github.com/szTheory/schwaystation/actions/runs/47213079068) | Exit 0 on `01a396b`; every required job passed |
| Hosted Nightly [47213079836](https://github.com/szTheory/schwaystation/actions/runs/47213079836) | Exit 0; vectors, four benchmark jobs and fuzz passed |

Required CI took 50m48s; its measured critical path was 3,026 seconds, dominated by BE32 broad at 49m54s.
BE32 media took 39m19s. The workload fingerprint differed from `quality.json`, so its comparison was deferred;
the measured value is inside the existing 2,249–3,293 second interval, but no speedup or baseline refresh is
claimed. The GitHub timing endpoint returned zero billable milliseconds, not a cost estimate. The full Nightly
route was selected by its classifier and took 22m35s, with the fuzz job at 22m09s. No safe reduction in required
jobs, platforms, cases or assertions was justified. The Act dry-run only validated generic routing because it
had no PR file payload. Task-owned scratch and Act/GitHub log caches were removed; no Docker resources or local
test processes remain.

## Deviations and next steps

The raw-byte normalizer was a focused correction outside the original `files_modified` list, triggered by the
hosted Windows ARM64 hash evidence. It stayed within the playable fixture scope. The plan had repeated local
and hosted correction rounds as Windows and cross-platform evidence exposed concrete defects; no arbitrary
attempt limit or changed quality bound was introduced.

Plan 18-05 is complete; Phase 18 remains in progress. Plan 18-06 is next and will build the canonical schedule
to BSV mapping and measure the normal-disc input/video/audio timeline. Its acceptance-blocking hosted timeline
probe is coordinated with Plan 18-07 as written in the plan. No owner action is needed.

---
*Plan: 18-05*
*Completed: 2026-12-03*
