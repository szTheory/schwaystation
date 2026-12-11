---
phase: 19-one-retail-game-plays-locally
verified: 2026-12-09T23:55:00Z
status: passed
score: 3/3 success criteria
requirements: [RETAIL-01, COMPAT-04]
head: 7331b24b
---

# Phase 19: Goal-backward verification

**Status: passed.** Point Blank 3 (Europe) reaches interactive gameplay in a bounded private RetroArch session;
input changes gameplay, the picture moves and game audio is present. The measured result is recorded in one exact
compatibility row, every other combination stays unknown, and libretro stays experimental. Review and its fixes
precede this verification.

## Success criteria

| # | Criterion | Evidence | Status |
|---|---|---|---|
| 1 | One owner-selected retail title loads through RetroArch's normal content path on the owner's machine and reaches interactive gameplay; input changes gameplay, the picture moves and audible output is present in that session. | `19-RETAIL-EVIDENCE.md`; `P43\|status=observed\|motion=yes\|input_change=yes\|audio_present=yes\|audio_motion=yes\|audio_change=yes\|audio_peak=22767`; the owner separately watched and played the same frontend as a smoke observation. | pass |
| 2 | The retained result contains only permitted title identity, predicates and date, scoped to the exact profile and media; commercial bytes, captures, private names and paths stay local. | `tests/compat/ledger.csv` row `retail/point-blank-3-europe` (title, PAL, CHD, four predicates, date, `-` hashes); `tests/compat/retail-evidence.csv`; no capture, recording, RAM, save, trace or path retained; the task output directory is empty and the retail links are removed. | pass |
| 3 | Compatibility reporting leaves every untested title or combination unknown and keeps libretro experimental until every required-capability row passes. | `docs/compatibility.md` regenerated with the one row; every other row unchanged; `tests/compat/required-capabilities.csv` and the `.info` claims unchanged; focused compat checks 16/16. | pass |

## Plan truths

- **Review precedes verification.** `19-REVIEW.md` records an independent read-only review of the phase diff. Three
  warnings are fixed with red-to-green checks (STATX availability, Play report INT1, the libretro exit hook); one is
  accepted as a documented deviation with a seed (deferred INT1 delivery-time sampling); three tooling items are a
  seed. The nightly `cdrom.reference.controls` control was aligned with the INT1 status byte, and the frozen
  disc-boot fixture's disk-control test passes because the INT1 status byte is synthesized on read.
- **Required checks stay required.** No CI job, platform, assertion or quality bound was removed. The repo-check
  line budget stays at its unchanged 5,460-line limit.
- **The retail proof stays local.** The observation ran only on the owner's machine with the owner's media; CI and
  the repository carry no commercial bytes.

## Verification commands

| Check | Command | Result |
|---|---|---|
| Local full workflow | `cmake --workflow --preset ci` | exit 0 on `7331b24b` (configure, build, full test suite, package, release tests) |
| Nightly suite | `ctest --preset nightly` | exit 0 (includes the full pinned r3000 vectors and `cdrom.reference.controls`) |
| Focused compatibility | `sh scripts/compat-doc.sh tests/compat/ledger.csv docs/compatibility.md --check` and the focused ctest set | 16/16 pass; docs fresh |
| Diff hygiene | `git diff --check origin/main` | clean |
| Hosted PR matrix | PR #55, final head `b48e675a`: CI run [48636104729](https://github.com/szTheory/schwaystation/actions/runs/48636104729) and Nightly run [48635940393](https://github.com/szTheory/schwaystation/actions/runs/48635940393) | both success; every required job green, including `fixtures.disc.media_reproducible` on ubuntu-26.04 |

## Cleanup

The retail BIOS and disc links are removed, the recordings and movies were deleted after the comparison, and
`build/phase19-retroarch-isolated/p19-43-retail/out/` is empty. The private task directory remains git-ignored for a
future local session. No private path, commercial byte, screenshot, RAM, save or trace was retained.

## Post-verification amendment (2026-12-10)

The macOS Phase 18 RetroArch host integration, part of the required PR matrix, failed after verification: the
neutral seed movie recorded 1503 frames where the scheduler expects 1499. The cause was the reviewed stop-handling
change (`fa7de8da`, `df7c6f31`): it returned before the video and audio callbacks on a budget stop, and RetroArch
counts delivered fields, so each budget stop spent an extra host call and added a recording entry. The core now
delivers the scanout and queued audio for a budget stop and skips delivery only on a fault; the two recovery cases
in `tests/libretro/host.c` assert it. The retail predicates above were measured before this change; the change only
affects calls that stop on BUDGET (a guest GPU reset mid-frame), and the retail session's four predicates do not
depend on how such a call is presented. The full local workflow and the `libretro` label pass on the amended head.

## Ship-only observations handed off

The first eligible Main route after merge and the full Release matrix plus publication are observed at ship, not
before merge. The phase's local and PR evidence is complete; the orchestrator carries the branch/PR/merge/release
work under the project's rule 10.
