---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "02"
subsystem: testing
tags:
  - ps1
  - armips
  - cmake
  - openbios
  - mkpsxiso
requires:
  - phase: 18-01
    provides:
      - CMake fixture registration and sorted inventory path
provides:
  - Authored input-driven guest and canonical frame-indexed schedule
  - Generated one-data-track disc and measured normal-OpenBIOS runner reference
affects:
  - 18-05
  - 18-06
  - 18-07
actuals:
  tokens: 8307
  tasks: 2
  commits: 3
commits: 3
plan_head_before: 842ef978397d755312c34ced30172475cb34ea84
plan_head_after: 615d144086b389915d647fac96cdce71d318f1f6
tech-stack:
  added: []
  patterns:
    - Build-only fixture generation using the existing pinned armips and mkpsxiso path
    - Test-hook PCM capture with digest, native pair-count and sample-value checks
key-files:
  created:
    - cmake/PlayableFixture.cmake
    - tests/fixtures/src/playable.asm
    - tests/fixtures/playable.inputs
    - tests/fixtures/playable.xml
    - .planning/seeds/SEED-261201-ply.md
  modified:
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - tests/fixtures/manifest.txt
key-decisions:
  - Use one frame-indexed schedule for direct EXE and normal-disc runner checks, shifted after measuring OpenBIOS startup.
  - Use a same-BIOS no-disc audio control and record the exact captured stereo-pair count.
  - Keep duplicated schedule expectation calculations as a maintenance seed; leave boot-specific checks separate.
patterns-established:
  - Guest mailbox records describe input edges, score, position, marker snapshots and final sound pitch without a guest pass bit.
  - Generated executable, ISO, cue sheet, PCM and named references stay under build storage.
requirements-completed: []
coverage:
  - id: D1
    description: "Plan 18-02 runner slice: the authored guest responds to Cross edges, distinguishes hold from release, moves an independent marker and emits nonzero PCM."
    requirement: PLAY-01
    verification:
      kind: integration
      ref: "ctest --test-dir build/phase18-02 -R '^fixtures[.]playable[.]' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: D2
    description: "Plan 18-02 runner slice: the same executable boots from the generated disc and repeated normal-boot frame/audio references match."
    requirement: PLAY-02
    verification:
      kind: integration
      ref: "ctest --test-dir build/phase18-02 -R '^fixtures[.]playable[.]' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
duration: Not measured
completed: 2026-12-01
status: complete
---

# Phase 18 Plan 02: Owned Playable Guest and Disc Summary

**A self-authored 900-frame PS1 game now runs directly and from a generated OpenBIOS disc with measured input, video, and PCM references.**

## Performance

- **Runtime/model:** Codex / GPT-6 Luna.
- **Duration:** Not measured; a plan-start timestamp was not retained.
- **Completed:** 2026-12-01.
- **Tasks:** 2.
- **Implementation and review-seed files:** 8.

## Accomplishments

- Added a MIPS guest with six documented `playable_*` labels, active-low Cross edge counting, player direction/position, a moving marker, an authored looping SPU voice and a bounded mailbox result.
- Registered direct, controls, normal-disc and repeat selectors under the existing fixtures inventory. The one canonical `.inputs` schedule drives both direct and BIOS-disc runs.
- Generated a single MODE2/2352 data-track image containing only `SYSTEM.CNF` and `PLAY.EXE`. The built image is 61,152 bytes; the CTest checks the track count, fixed LF boot recipe, executable digest and 512 KiB cap.
- Measured normal OpenBIOS startup at 463 frames, game entry at host frame 464, and game completion at 900 frames / host frame 1364. The finite disc bound is 1500 frames; scheduled Cross edges at 520, 640 and 700 occur after entry.
- Captured and checked native PCM through `schwaystation-run-test`. The accepted normal-disc run contains 1,004,344 stereo pairs (4,017,376 bytes); the same-BIOS no-disc control has the same count and a different digest.
- Recorded frame SHA-256 `b73d5a09eb9f61fc67cf516914b8c37e6f3576e455290ffeae3a3c0bc1c3dc63` and audio SHA-256 `8a1fb858e8da291fd1c0256dcff4e025d0e268bff9f281145197f2ca3c764c25`. The repeat selector produced the same mailbox, frame and audio output.

## Task Commits

1. **Task 1: Run an authored input-driven game with motion and sound** — `df26dcb2`.
2. **Task 2: Boot the same game from a generated disc under normal OpenBIOS** — `446eff48`.
3. **Review fixes: verify captured PCM, export guest labels and tighten the startup guard** — `615d1440`.

## Test Evidence

| Command | Result |
| --- | --- |
| `cmake --preset ci -B build/phase18-02` | Exit 0 |
| `cmake --build build/phase18-02 --target schwaystation-run-test schwaystation-playable-fixture schwaystation-fixtures schwaystation-run` | Exit 0 |
| `ctest --test-dir build/phase18-02 -R '^fixtures[.]playable[.]' --output-on-failure --no-tests=error` | Exit 0; 4/4 passed in 46.66 seconds |
| Sorted inventory, manifest SHA-256 checks, test-file line cap and scoped `git diff --check` | Exit 0; test-file inventory remains at 1,168 lines |

The test-hook PCM capture verifies its digest against `--hash-audio`, checks the byte count is divisible into stereo pairs, and inspects sample values. Direct/control tests compare against an all-zero cold control. The disc test uses the same BIOS without a disc: a cold no-BIOS run produced 1,005,601 pairs, while both normal-BIOS captures produced 1,004,344, so the matched BIOS control avoids assuming those startup paths have the same sample phase.

## Review

- Standards review found a missing fault-prevention comment above the CTest registration loop; the loop now documents the fault it prevents.
- Spec review found that digest-only assertions did not inspect native samples or report their count. The helper now captures PCM, checks nonzero guest samples, validates the digest and records the stereo-pair count in the build-tree reference.
- Review also identified duplicate Cross-edge/player-state expectation calculations in direct and disc checks. This nonblocking test-maintenance finding is recorded in [SEED-261201-ply](../../seeds/SEED-261201-ply.md); no refactor was added here.
- The normal-boot guard now compares game-entry frame with the first scheduled Cross frame, including the one-frame setup offset.

## Deviations and Issues

- **TDD sequencing:** Task 1 implementation preceded its first direct/control test while the helper shell was introduced early to keep `tests/fixtures/tests.cmake` below its 1,200-line cap. No red result was captured for Task 1, and none is claimed. Task 2 had genuine red evidence: the disc/repeat selectors exited 8 while the cue was absent; both passed after the generated-disc target was added.
- The initial 900-host-frame BIOS probe reached the guest's VBlank loop but did not allow time for the guest to finish. A 1,200-frame probe completed 600 game frames at host frame 1064, measuring 463 startup frames. The schedule moved from 300/420/480 to 520/640/700; the guest and finite total bound were adjusted to 900 and 1500 frames.
- PLAY-01 and PLAY-02 remain pending at phase level. This plan provides the game/disc runner reference; the later Phase 18 plans still need to prove the hosted RetroArch session and cross-host parity.

## User Setup Required

None.

## Next Phase Readiness

Plans 18-05 through 18-07 can use the build-tree disc, canonical schedule, host-entry offset, named frame/audio hashes and native stereo-pair count. The phase-level hosted RetroArch proof remains outstanding.

## Known Stubs

None.

## Self-Check

PASSED — summary and seed files exist; all three plan commits are ancestors of HEAD; scoped diff checks pass.

---
*Plan: 18-02*
*Completed: 2026-12-01*
