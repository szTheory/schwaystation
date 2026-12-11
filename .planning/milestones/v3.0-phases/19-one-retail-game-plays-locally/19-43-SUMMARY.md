---
phase: 19-one-retail-game-plays-locally
plan: "43"
subsystem: testing
tags: [retroarch, local-only, retail, acceptance, compatibility]
requires:
  - phase: 19-38
    provides: "Bounded diagnostic disposition before any further retail input use"
  - phase: 19-46
    provides: "The CD-ROM fixes that let retail titles reach their own content"
provides:
  - "Owned-fixture proof of the private RetroArch observation route"
  - "Four same-session retail predicates for Point Blank 3 (Europe)"
  - "Exact-scope compatibility row and a committed evidence join"
affects: [RETAIL-01, COMPAT-04, 19-07]
actuals:
  tokens: null
  tasks: 3
  commits: 3
runtime-model: "Claude Code / @preset/ivs-flash-sticky"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-43-SUMMARY.md
    - .planning/phases/19-one-retail-game-plays-locally/19-RETAIL-EVIDENCE.md
    - tests/compat/retail-evidence.csv
  modified:
    - tests/compat/ledger.csv
    - tests/compat/tests.cmake
    - docs/compatibility.md
    - .planning/STATE.md
requirements-completed: [RETAIL-01, COMPAT-04]
coverage:
  - id: P43-owned-route
    description: "The private RetroArch route records, replays scheduled input, observes motion, picture change and audio, and cleans up, using only the owned fixture and OpenBIOS."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "python3 -B build/phase19-retroarch-isolated/p19-43-retail/session.py --fixture; exit 0; P43|status=fixture_pass|motion=yes|input_change=yes|audio_present=yes|audio_motion=yes|audio_change=yes"
      status: pass
    human_judgment: false
  - id: P43-retail-predicates
    description: "Point Blank 3 (Europe) reaches interactive gameplay in one bounded private RetroArch session; input changes gameplay, the picture moves, and game audio is present on the real coreaudio route."
    requirement: RETAIL-01
    verification:
      kind: automated_ui
      ref: "P19_43_FRAMES=34000 sh build/phase19-retroarch-isolated/p19-43-retail/run-local.sh --run-local; exit 0; P43|status=observed|motion=yes|input_change=yes|audio_present=yes|audio_motion=yes|audio_change=yes|audio_peak=22767"
      status: pass
    human_judgment: false
  - id: P43-exact-scope
    description: "The measured title, profile, media and four predicates are recorded in one ledger row whose evidence joins a committed permitted-facts file; every other combination stays unknown and libretro stays experimental."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "sh scripts/compat-doc.sh tests/compat/ledger.csv docs/compatibility.md --check && ctest --test-dir build/ci -R '^compat[.](ratchet[.](rows|transitions|baseline)|inventory[.](accounting|controls)|capabilities[.](coverage|results|claims))$|^policy[.]compat_doc_fresh$|^libretro[.]info[.]claims' --no-tests=error (16/16)"
      status: pass
    human_judgment: false
  - id: P43-cleanup
    description: "The retail BIOS and disc links, recordings, movies and captures are removed; the task output directory is empty and no commercial byte or private path is retained."
    requirement: RETAIL-01
    verification:
      kind: other
      ref: "build/phase19-retroarch-isolated/p19-43-retail/out/ empty; content/ empty; system/ holds only the owned openbios.bin"
      status: pass
    human_judgment: false
duration: "~2h including harness construction, two aborted launches and one 17m25s observation"
completed: 2026-12-09
status: complete
---

# Phase 19 Plan 43: Retail acceptance in the private RetroArch session

**Point Blank 3 (Europe) reaches interactive gameplay in one bounded private RetroArch session; input changes the
picture, the picture moves, and game audio is present on the real output route. The measured scope is published as
one exact ledger row and every other combination stays unknown.**

## Baseline substitution

Plan 19-06 and the phase context selected Castlevania: Symphony of the Night (Europe). On the current core SotN
stays at a black screen at 20,000 frames; its retained tail is RAM reads only with no device I/O, the flag-wait
class that needed a multi-hour debug for R-Type Delta. The owner confirmed Point Blank 3 (Europe) as the measured
baseline on 2026-12-09; the dated amendment is in `19-CONTEXT.md` and `STATE.md`. The SotN stop remains on record
and is not claimed to be broken beyond that point.

## Observation route

The route is the project-local RetroArch 1.22.2 under the git-ignored
`build/phase19-retroarch-isolated/`, with a private task directory whose config sends every write path (options,
logs, cache, playlists, saves, cards, states, screenshots, remaps) inside it, `config_save_on_exit=false`, history
off, and the real `coreaudio` output driver. The retail BIOS and disc arrive as process-local values from a shell
wrapper that reads the git-ignored env file internally; the core sees only the public BIOS name `scph5502.bin` and
a generic `game.chd` link. No path or commercial byte is printed.

The session is three passes on the same core and media:

1. a no-input seed that records the neutral movie;
2. a scheduled-input replay that drives the menu, language screen and BASIC RULES briefing, starts the stage at
   frame 31,000 and fires Cross at 33,200 and 33,500;
3. a no-fire control replay with identical navigation, used only for the causal comparison.

The shared BSV scheduler caps movies at 1,500 frames for the owned CI fixture, so the harness raises that bound in
its own private process; the committed tool is unchanged.

## Measured result

`P43|status=observed|motion=yes|input_change=yes|audio_present=yes|audio_motion=yes|audio_change=yes|audio_peak=22767`

The playable replay's compared frame is the Dr. Don card stage with timer, hearts and target. The no-fire control
differs at the same frame, so the only difference between the runs is the fire input. The recorded audio is
non-silent, changes within the stage and differs from the control. Details are in `19-RETAIL-EVIDENCE.md`.

The owner also watched the game run and played it live through the same frontend before the controlled session.
That smoke observation is recorded separately and is not counted as one of the four predicates.

## Compatibility projection

`tests/compat/ledger.csv` gains one row for `retail/point-blank-3-europe` (PAL, CHD, four predicates, 2026-12-09).
A retail row cannot be re-run in CI, so the judge reads the committed permitted-facts-only
`tests/compat/retail-evidence.csv` and requires the row and evidence to agree; schema, date, duplicate and
transition checks still apply. The serial, rcheevos MD5 and track SHA-1 were not validated against a pinned public
source and are omitted with the existing `-` convention. `docs/compatibility.md` was regenerated. All untested
titles and combinations remain unknown and libretro remains experimental.

## Deviations and failed attempts

- **First launch (aborted, no predicates):** the owner interacted with the window during the neutral seed, so the
  seed movie contained pressed input. The harness rejected it by design; no predicate or capture was retained.
- **Second launch (aborted, no predicates):** the scheduler rejected the 34,002-frame movie at its 1,500-frame
  bound. Fixed inside the step with a private bound; the committed tool is unchanged.
- **Third launch (observed):** the clean 17m25s session above.
- The plan's 120-second observation bound was exceeded by the retail boot itself: 34,000 PAL frames take about
  5.5 minutes at the measured ~110 frames/second per pass. The bound is recorded as measured, not waived.

## Cleanup

The retail BIOS and disc links were removed, the recordings and movies were deleted after the comparison, and the
task output directory is empty. The owned fixture and OpenBIOS remain. No private path, commercial byte,
screenshot, RAM, save or trace was retained, and no CI or release path was touched.

## Next

Plan 19-07 review and goal-backward verification can consume the four same-session predicates and the validated
exact-scope row. The off-center title observed during the session is a separate dormant seed
(`SEED-261209-display-offset`), not an acceptance blocker.
