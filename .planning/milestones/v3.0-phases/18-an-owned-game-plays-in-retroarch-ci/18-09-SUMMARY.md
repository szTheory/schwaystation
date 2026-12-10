---
phase: 18-an-owned-game-plays-in-retroarch-ci
plan: "09"
type: execute
wave: 3
depends_on:
  - 18-02
files_modified:
  - cmake/FixtureMediaToolchain.cmake
  - cmake/Psxavenc.cmake
  - cmake/FixtureMediaLinuxX86_64.cmake
  - tests/fixtures/media_generator.py
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
autonomous: true
gap_closure: true
requirements:
  - PLAY-01
  - PLAY-02
actuals:
  tasks: 2
  commits: 1
commits: 1
plan_head_before: aede2b2bab0a5a0c834d4dce97aed3c21eb866ef
plan_head_after: cf6f30a1396932c88e1867e4234fb5839d16b0a5
requirements-completed: []
coverage:
  - id: P09-01
    description: "The build-only media producer targets x86_64 on the macOS ARM host and runs through Rosetta."
    requirement: PLAY-01
    verification:
      kind: integration
      ref: "cmake -DOUTPUT=build/phase18-media-tools/target-smoke/bin -DBUILD_ROOT=build/phase18-media-tools/target-smoke/encoder -P cmake/Psxavenc.cmake && lipo -archs build/phase18-media-tools/target-smoke/bin/psxavenc"
      status: pass
    human_judgment: false
  - id: P09-02
    description: "One-frame media retains the frozen hash, and encoder identity mutations reject non-x86 implementations and invalid launch/compiler configurations."
    requirement: PLAY-02
    verification:
      kind: unit
      ref: "python3 tests/fixtures/media_generator.py tools/gen_disc.py && python3 tests/fixtures/media_generator.py tools/gen_disc.py --check-encoder --encoder build/phase18-media-tools/target-smoke/bin/psxavenc"
      status: pass
    human_judgment: false
duration: Not measured
completed: 2026-12-01
status: complete
---

# Phase 18 Plan 09: x86_64 Media Tool Target Summary

**The pinned media tool now uses a verified x86_64 build and launch route on the current macOS ARM host, while the Windows and Linux ARM paths fail closed on missing or mismatched tools.**

## Performance

- **Runtime/model:** Codex / GPT-6; exact root model ID unavailable. Independent review used the `gsd-code-reviewer` agent; its model ID was not exposed.
- **Duration:** Not measured.
- **Completed:** 2026-12-01.
- **Tasks:** 2.

## Accomplishments

- Made FFmpeg and `psxavenc` select x86_64 on all six CI labels. macOS ARM builds both with x86_64 settings for Rosetta. Linux ARM uses the explicit x86_64 compiler/sysroot and QEMU launcher. Windows queries the installed Visual Studio version, checks that CMake supports its generator, and keeps `-A x64` for both VS2022 and VS2026 runners.
- Recorded target compiler, host, flags, launcher and (on Windows) generator/platform identity. Added checks for the Unix inline SSE2 and Windows x86 assembly implementations, the Linux ARM QEMU wrapper, one unambiguous FFmpeg compiler, and the Windows x64 generator platform.
- The local macOS ARM smoke produced a Mach-O `x86_64` encoder under Rosetta. One-frame output passed media coverage checks and `movie.str` matched frozen SHA-256 `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`.
- The first nested configure failed at link time because CMake script mode had an empty processor value and left the target arm64. Using `uname -m` for Unix host detection and selecting x86_64 explicitly on macOS fixed that path.
- Independent review found and drove fixes for a duplicate FFmpeg `--cc` override on Linux ARM, the unavailable VS2022 generator on the VS2026 Windows ARM image, and mutation fixtures that lacked the compiler identity. The final review is clean; see [18-REVIEW.md](18-REVIEW.md).

## Test Evidence

| Command | Result |
| --- | --- |
| `cmake -DOUTPUT=build/phase18-media-tools/target-smoke/bin -DBUILD_ROOT=build/phase18-media-tools/target-smoke/encoder -P cmake/Psxavenc.cmake` | Exit 0 |
| `lipo -archs build/phase18-media-tools/target-smoke/bin/psxavenc` | Exit 0; `x86_64` |
| `python3 tools/gen_disc.py --output-dir build/phase18-media-tools/target-smoke/media --encoder build/phase18-media-tools/target-smoke/bin/psxavenc && python3 tools/gen_disc.py --check-media build/phase18-media-tools/target-smoke/media` | Exit 0; XA=7056, CD-DA=4704, STR=1 frame |
| Frozen `movie.str` SHA-256 comparison | Exit 0; `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48` |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py` | Exit 0; 9/9 checks |
| `python3 tests/fixtures/media_generator.py tools/gen_disc.py --check-encoder --encoder build/phase18-media-tools/target-smoke/bin/psxavenc` | Exit 0; FFmpeg 8.0.3; help probe's expected exit status 1 |
| `git diff --check origin/main` | Exit 0 |

These are local macOS ARM results. Linux ARM QEMU and both Windows runner paths remain hosted-only checks; Plan 04 must show the six media producer labels and their byte checks. The complete 73-row A/B parity receipt remains Plan 03 acceptance, and this summary does not claim it.

## Review and Deviations

- The initial local build failure and the first post-review test run were recorded and corrected. The test run failed because three mutation fixtures omitted the newly required compiler field; after adding the field, all nine checks passed.
- The interrupted predecessor had already added baseline import, media reproduction and receipt verification code to `media_generator.py`. That shared helper change is committed with the x86 identity support because both use the same configuration path. Plan 03 still owns the fresh historical import, independent A/B run and receipt verification. The immutable `tests/built/media-expected.txt` remains outside this plan's commit for Plan 03.
- No hosted job ran in this plan. No owner setup or hardware action is required.

## Task Commit

- **Plan 09 implementation and review:** `cf6f30a1` (`fix(18): target fixture media tools at x86_64`).

## Next Plan Readiness

Plan 18-03 can build the pinned x86_64 producer in its own build directory, import the attributed 73-row text baseline, and produce a fresh A/B parity receipt. Plan 04 remains responsible for hosted cross-platform confirmation and receipt revalidation.

---
*Plan: 18-09*
*Completed: 2026-12-01*
