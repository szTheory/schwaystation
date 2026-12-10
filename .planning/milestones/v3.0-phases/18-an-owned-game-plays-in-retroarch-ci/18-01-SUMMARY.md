---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "01"
subsystem: testing
tags: [cmake, ctest, retroarch, runner, bmp, bsv]
requires:
  - phase: Existing checked fixture handoffs
    provides: Normal OpenBIOS and generated disc_boot content for the runner tracer
provides:
  - Bounded normal-OpenBIOS disc tracer in the exact fixtures inventory
  - Counted RetroArch parser self-test and preserved host assertion contract
affects: [18-02, 18-03, 18-04, 18-05, 18-06, 18-07, 18-08]
actuals:
  tokens: 7216
  tasks: 2
  commits: 3
commits: 3
plan_head_before: 1674776a812d056902aeb799e77726e0c7d18eff
plan_head_after: 1ec034c7b8d9181422f830c6c6a14d1f4c76c76a
tech-stack:
  added: []
  patterns:
    - Shared comparison-control helper for pixel and dimension negative controls
    - Data-driven RetroArch mode setup and bounded parser self-test
key-files:
  created:
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-HOST-CONTRACT.md
  modified:
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - tests/retroarch/run_retroarch.cmake
    - tests/retroarch/verify.py
key-decisions:
  - Keep PLAY-01 and PLAY-02 incomplete because this plan proves only the existing disc tracer and preserves the host oracle.
patterns-established:
  - The normal-ROM disc tracer checks the existing guest mailbox and repeats the completed frame for PNG plus frame/audio hashes.
  - The parser self-test uses task-prefixed temporary storage with automatic cleanup.
requirements-completed: []
coverage:
  - id: normal_openbios_disc_tracer
    description: "The existing disc guest reaches its mailbox through the normal OpenBIOS path with frame/audio hashes and a valid PNG."
    requirement: PLAY-01
    verification:
      - kind: integration
        ref: "CTest fixtures.disc.normal_boot"
        status: pass
    human_judgment: true
    rationale: "This proves the existing disc tracer only; the dedicated game, controller response, motion and sound remain for later Phase 18 plans."
  - id: retroarch_host_oracle_preserved
    description: "The counted host harness and existing screenshot, card, pad, tone and disc assertions are inventoried for later game capture work."
    requirement: PLAY-02
    verification:
      - kind: unit
        ref: "CTest fixtures.retroarch.parsers"
        status: pass
      - kind: other
        ref: "cmake -DROOT=. '-DPATTERNS=tests/retroarch/*' -DLIMIT=300 -P tests/cmake/line_budget.cmake"
        status: pass
    human_judgment: true
    rationale: "No dedicated game replay or actual-host/runner audio/video parity is claimed by this preparatory plan."
duration: 68min
completed: 2026-12-01
status: complete
---

# Phase 18 Plan 01: An Owned Game Plays in RetroArch CI Summary

**A normal-OpenBIOS disc tracer and the preserved RetroArch host contract now gate the fixtures inventory.**

> Historical budget note: this plan was executed while a 300-line ceiling was in force. That fixed ceiling was
> later removed under Phase 18 D-05 and DEC.70 because no threshold was tied to a recurring fault. The recorded
> check below is historical evidence only; current work has no fixed RetroArch harness line limit.

## Performance

- **Duration:** 68 minutes
- **Started:** 2026-12-01T03:58:08Z
- **Completed:** 2026-12-01T05:06:05Z
- **Runtime/model:** Codex GSD executor, GPT-6 Luna
- **Tasks:** 2
- **Files modified:** 5

## Accomplishments

- Registered `fixtures.disc.normal_boot`, which validates the checked normal OpenBIOS image, full disc boot, existing guest mailbox, bounded frame and audio hashes, and PNG output.
- Registered `fixtures.retroarch.parsers` and kept the complete `tests/retroarch/*` set at exactly 300 lines.
- Recorded the existing no-content screenshot controls, two-card persistence and counters, pad record/replay mapping, tone video, empty system directory, fast-disc screenshot, BMP controls and strict BSV parser in [18-HOST-CONTRACT.md](./18-HOST-CONTRACT.md).
- Kept PLAY-01 and PLAY-02 incomplete; the new game-session proof remains for later Phase 18 plans.

## Verification

- `cmake --preset ci` and `cmake --build --preset ci` — both exit 0.
- `ctest --test-dir build/ci -R '^fixtures[.](disc[.]normal_boot|retroarch[.]parsers)$' --output-on-failure --no-tests=error` — exit 0; both tests passed. Local run; no hosted URL applies.
- `cmake -DROOT=. '-DPATTERNS=tests/retroarch/*' -DLIMIT=300 -P tests/cmake/line_budget.cmake` — exit 0 at 300 lines. Local run; no hosted URL applies.
- `LC_ALL=C sort -c tests/fixtures/inventory.txt` and CMake's configure-time exact-inventory check — exit 0. Local run; no hosted URL applies.
- `git diff --check origin/main` — exit 0. Local run; no hosted URL applies.
- `python3 tests/retroarch/verify.py self-test` — exit 0. A temporary fixture probe also passed 24-bit and 32-bit BMP equality, pixel mutation, dimension mutation and distinct-frame checks. Temporary files and the import cache were removed.

## Task Commits

1. **Task 1: Trace normal OpenBIOS disc boot through the existing runner and exact test inventory** — `a91c068d` (`test(18-01): register normal OpenBIOS disc tracer`)
2. **Task 2: Preserve the current host assertions while creating room for integrated capture** — `bd8ace9e` (`test(18-01): preserve RetroArch host assertions`)
3. **Correction: Keep build output arguments intact for paths with spaces and use named image metadata** — `1ec034c7` (`fix(18-01): quote tracer output path`)

## Files Created/Modified

- `tests/fixtures/tests.cmake` — normal-boot tracer and parser self-test registrations.
- `tests/fixtures/inventory.txt` — exact sorted test names.
- `tests/retroarch/verify.py` — shared BMP control handling and bounded malformed-BSV header self-test.
- `tests/retroarch/run_retroarch.cmake` — shared mode content and screenshot-path setup.
- [18-HOST-CONTRACT.md](./18-HOST-CONTRACT.md) — current RetroArch assertion inventory and planned handoff names.

## Decisions Made

PLAY-01 and PLAY-02 stay incomplete until later plans prove the dedicated homebrew session and deterministic actual-host/runner audio/video parity.

## Code Review

- **Standards:** No documented-standard violations. The initial tuple-index readability concern in `distinct()` was resolved by naming dimensions and pixel buffers without adding a counted line.
- **Spec:** No missing or incorrect requirements and no scope creep. The `-DOUT` quoting correction is in scope.
- Both reviews were read-only and ran no tests.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Quote the normal-boot output directory argument**
- **Found during:** Final review
- **Issue:** An unquoted build path could split the `-DOUT` argument when the checkout path contains spaces.
- **Fix:** Quoted the argument; retained named BMP metadata values in the `distinct()` comparison.
- **Files modified:** `tests/fixtures/tests.cmake`, `tests/retroarch/verify.py`
- **Commit:** `1ec034c7`

### TDD evidence

No honest failing parser-behavior state was recorded. The BMP and BSV predicates already existed; this task added a self-test over malformed BSV headers and consolidated existing controls. Task 1's normal disc behavior also already passed before its registration, as confirmed during execution. No failure was manufactured. The post-change parser self-test and normal-disc tracer both passed.

**Total deviations:** 2 (one Rule 1 correction and one documented TDD evidence deviation).
**Impact on plan:** No assertion, line-budget limit, file scope or requirement status changed.

## Issues Encountered

A first disposable BMP probe used a 62-byte image, below the parser's existing 70-byte minimum. The probe fixture was corrected to a valid 70-byte BMP; the 24-bit and 32-bit checks then passed. No product change was needed.

## User Setup Required

None. No owner action is needed for this plan.

## Next Phase Readiness

Plan 18-02 can use the exact inventory and host preservation contract. No game-session or actual-host/runner parity claim has been made.

---
*Phase: 18-an-owned-game-plays-in-retroarch-ci*
*Completed: 2026-12-01*

## Self-Check: PASSED

- Summary and host contract exist.
- Task commits `a91c068d`, `bd8ace9e` and correction commit `1ec034c7` are ancestors of HEAD.
- All five task files are committed; only the pre-existing owner config edit and untracked executor prompt remain outside the plan.
