---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "04"
subsystem: ci
tags:
  - github-actions
  - media-fixtures
  - retroarch
requires:
  - phase: 18-03
    provides:
      - Authenticated 73-row media and fixture baseline with a verified A/B reproduction receipt
  - phase: 18-09
    provides:
      - Pinned x86_64 fixture media toolchain for every hosted architecture
provides:
  - Per-consumer fixture media generation with frozen hash and source-count checks
  - Exact-run OpenBIOS cache route and local RetroArch guest production
  - JUnit skip handling limited to the named parity test on non-parity lanes
affects:
  - 18-05
actuals:
  tasks: 2
  commits: 1
commits: 1
plan_head_before: 032c243284705afcf404426016bbf8b57b4f18bb
plan_head_after: 8a198f159f41048651f32c6469d7892d7d83f31c
tech-stack:
  added: []
  patterns:
    - Restore only an exact run/attempt/source cache and verify cached ROMs before use
    - Canonicalize task output paths before invoking build tools that can remove stale trees
    - Allow only an exact named skip while keeping the required parity lane unskippable
key-files:
  created:
    - tools/build-fixture-media.sh
  modified:
    - .github/workflows/ci.yml
    - .github/workflows/nightly.yml
    - tests/cmake/check_junit.cmake
    - tests/cmake/workflows.cmake
    - tests/fixtures/media_generator.py
    - tests/fixtures/tests.cmake
    - tests/fixtures/inventory.txt
    - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md
key-decisions:
  - Save only the two checked OpenBIOS ROMs under a cross-OS exact-run cache; do not use restore prefixes or extra permissions.
  - Keep the media build helper in tools/ and reject output paths that resolve outside the repository build directory.
  - Permit only the exact media-parity test to skip on non-parity lanes; the ubuntu-26.04 lane receives no JUnit skip allowance.
requirements-completed: []
coverage:
  - id: P04-01
    description: "Every media consumer generates job-local bytes and validates the same four frozen media hashes and authored source counts."
    requirement: PLAY-01
    verification:
      kind: integration
      ref: "tools/build-fixture-media.sh build/phase18-media-tools build/ci/disc-media"
      status: partial
    human_judgment: false
  - id: P04-02
    description: "The historical A/B receipt remains reproducible, and CTest inventory handling preserves the required single-runner parity check with explicit non-parity skips."
    requirement: PLAY-02
    verification:
      kind: integration
      ref: "python3 tests/fixtures/media_generator.py tools/gen_disc.py --verify-receipt --encoder build/phase18-media-tools/bin/psxavenc --baseline tests/built/media-expected.txt --work-root build/phase18-media-parity --receipt build/phase18-media-parity/parity.json"
      status: partial
    human_judgment: false
status: complete
completed: 2026-12-01
---

# Phase 18 Plan 04: Per-Consumer CI Inputs

**CI now produces fixture media and RetroArch guests from pinned source in each consumer's build storage, with an exact-run OpenBIOS cache.**

## Accomplishments

- Replaced OpenBIOS and generated-media artifacts with an exact run/attempt/source cache containing only the two digest-checked ROMs. All consumers restore it with cross-OS archive support and recheck both digests in their CMake build tree.
- Added `tools/build-fixture-media.sh` to build the pinned x86_64 FFmpeg/psxavenc tool, generate media locally and verify the encoder identity, four frozen hashes and authored source counts. Its path guard resolves both output roots and rejects symlink or traversal escapes from `build/`.
- Registered `fixtures.disc.media_reproducible` on all six build matrix lanes. The ubuntu-26.04 lane cannot skip; other matrix legs, BE32 and WASI permit only this exact test name in the JUnit inventory checker.
- Removed guest and capture payload artifact routes. RetroArch now builds its own guests and owned discs, and runner references point to those local outputs.
- Updated CI/CD guidance in `.planning/AUTONOMOUS.md`; the standing section now explicitly applies across CI and release steps even when an individual plan omits it.
- Declared and wired Phase 18's 4,703-line repository-check ceiling: the measured 4,694-line starting inventory plus nine net lines in the existing JUnit checker.

## Verification Evidence

| Command | Result |
| --- | --- |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` | Exit 0; 10/10 checks |
| Fresh `--reproduce` command and `--verify-receipt` command in `18-MEDIA-FLOW.md` | Exit 0; A=B=baseline for 73 rows; source fingerprint `f81430f662a12590bec01a41e97d96e9f15487c886af5b5b14dea226360cecc1` |
| `tools/build-fixture-media.sh build/phase18-media-tools build/ci/disc-media` | Exit 0 in under one second; cached pinned encoder, four frozen hashes and XA/CD-DA/STR counts matched |
| `cmake --preset ci` with local media and `cmake --build --preset ci --target schwaystation-fixtures schwaystation-disc-fixtures schwaystation-playable-fixture` | Exit 0 |
| Focused fixture/disc CTest selector in `18-MEDIA-FLOW.md` | Exit 0; 10 passed, one assigned parity skip, 49.24 seconds |
| `cmake --workflow --preset hygiene` | Exit 0; all 24 tests passed in 53.07 seconds |
| Final `policy.gate_budget` and `policy.media_registration` checks | Exit 0; 2/2 |
| Action pins, workflow timeouts, route registration, sorted inventory, exact JUnit skip fixture, traversal guard and line budget | Exit 0; repository-check inventory exactly 4,703/4,703 lines |
| `act pull_request --dryrun` with task-scoped cache and matrix platform mappings | Exit 0; confirms route expansion only |
| `git diff --check origin/main` | Exit 0 |

The new parity receipt records baseline fingerprint `e1e2c98db39a3484e7ac9f5c36f2c9631bb3c3bc6c5a22f8142f49b36d6f7139` and encoder fingerprint `9582aa6c68baf5ec9cbfe2ba995c6b7536c9bf163e5170b47da3babd8790f913`. The earlier pre-edit A/B attempt is no longer needed; the current receipt and A/B output remain in build storage for Plan 05.

## Hosted-Only Evidence

No hosted run was started for this routing slice, as Plan 05 is the first changed-head run. That run must show one `fixtures.disc.media_reproducible` pass on `ubuntu-26.04` and five skips on the other media producers while also measuring the RetroArch capture path. `act --dryrun` does not establish cache service behavior, historical artifact permission, hosted Windows/ARM execution, or byte equality.

## Deviations and Review

Static review caught and fixed three workflow blockers: cross-OS cache restores, runner references to the removed guest-artifact path, and JUnit's default rejection of the intended skips. Follow-up review also required a canonical output-path containment guard and a regression that proves the parity lane cannot receive the skip allowance. The shared JUnit checker is the only counted file whose net line count grew; CI, nightly, hygiene, route checks and REQUIREMENTS all use the measured 4,703-line ceiling. The helper was placed under `tools/` so it adds no counted repository-check file.

## Next Plan Readiness

Plan 18-05 can proceed. Reuse the already passing cheap preflights and task-scoped `act` cache; do not rerun duplicate configure/parser/budget checks unless its fallback or workflow changes. Its first changed-head hosted run provides the still-pending six-lane media result together with the pinned macOS RetroArch capture evidence.

---
*Plan: 18-04*
*Completed: 2026-12-01*
