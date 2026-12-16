---
phase: 21-hosts-save-rewind-and-continue
plan: 02
subsystem: libretro
tags: [libretro, save-state, deterministic, cmake, ctest, docs, budgets]
requires:
  - phase: 20-deterministic-save-state-format-and-visitor
    provides: a frozen state format and behaviour revision the claim can rely on
  - phase: 21-hosts-save-rewind-and-continue
    provides: registered libretro.state.deterministic and libretro.state.no_alloc tests and inventories
provides:
  - .info savestate = "true" and savestate_features = "deterministic", gated by exact-value checks
  - info_claims.cmake savestate boolean and exact-value checks, and the three-test mapping branch
  - info_claims_self_test.cmake controls for false, serialized, missing key, ungrounded row, and the base pass
  - docs/libretro.md claim, envelope composition and netplay caveat
  - docs/testing.md savestate claim row and a closing sentence naming only load_subsystem as false
affects: [21-05, 21-06, 22]
actuals:
  tokens: 1796
  tasks: 1
  commits: 1
  plan_head_before: 7e830c79da58ad02c180edef2cb576552051d660
  plan_head_after: 412e7458e6da7fb5fda29f0b1e18815ee234e9a8
tech-stack:
  added: []
  patterns:
    - Publish a metadata capability only after the exact-value checker and its negative controls require it
    - A claim maps to registered behaviour tests, never just an inventory row
    - Keep a guide claim, its budget, and the generated .info literals in agreement
key-files:
  created: []
  modified:
    - libretro/schwaystation_libretro.info.in
    - tests/cmake/info_claims.cmake
    - tests/cmake/info_claims_self_test.cmake
    - docs/libretro.md
    - docs/testing.md
key-decisions:
  - "The exact literals are staged only after info_claims.cmake requires true/deterministic and maps savestate to libretro.cheats.state, libretro.state.deterministic and libretro.state.no_alloc."
  - "The self-test gains five controls (false, serialized, missing key, ungrounded row, and the base pass) without disturbing the synthetic libretro_saves controls."
  - "The repository-check ceiling paragraph and the -DLIMIT=5500 synchronization were already present at HEAD (revision 4911f0c5), so this plan only verified them; the producer measured 5,469 lines."
  - "The docs/testing.md closing sentence now names only load_subsystem as false, offsetting the new savestate row within the page budget."
requirements-completed: [SERIAL-02]
coverage:
  - id: A1
    description: "The generated .info carries savestate = \"true\" and savestate_features = \"deterministic\"; info_claims requires both exact values and maps savestate to the three registered state tests, and the self-test rejects false, serialized, a missing key and an ungrounded row while passing the base file"
    requirement: SERIAL-02
    verification:
      - kind: integration
        ref: "ctest --test-dir build/ci -R '^libretro\\.info\\.claims(\\.self_test)?$'; grep -n 'savestate_features deterministic' tests/cmake/info_claims.cmake"
        status: pass
    human_judgment: false
  - id: A2
    description: "docs/libretro.md states the claim, the deterministic envelope composition and the netplay caveat; docs/testing.md lists the savestate claim row and its closing sentence names only load_subsystem as false"
    requirement: SERIAL-02
    verification:
      - kind: other
        ref: "grep -n 'savestate_features = \"deterministic\"' docs/libretro.md; grep -n '^| savestate |' docs/testing.md; ctest -R '^docs\\.(api_names|budgets)$'"
        status: pass
    human_judgment: false
  - id: A3
    description: "The repository-check inventory stays under Phase 21's 5,500-line ceiling and the limit matches both workflow invocations and both workflows.cmake patterns"
    requirement: SERIAL-02
    verification:
      - kind: other
        ref: "cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=5500 -P tests/cmake/line_budget.cmake (5469 lines, exit 0); grep -- -DLIMIT=5500 in ci.yml, nightly.yml and workflows.cmake"
        status: pass
    human_judgment: false
duration: 10min
completed: 2026-12-14
status: complete
---

# Phase 21 Plan 02: Deterministic save-state claim Summary

**The exact `savestate = "true"` / `savestate_features = "deterministic"` claim is published only behind the checker and the three tests it names, documented with its envelope composition and netplay caveat, within the declared 5,500-line repository-check ceiling.**

## Performance

- **Duration:** 10 min
- **Completed:** 2026-12-14
- **Tasks:** 1
- **Files modified:** 5

## Accomplishments

- Set `savestate = "true"` and added `savestate_features = "deterministic"` in `libretro/schwaystation_libretro.info.in`.
- Extended `tests/cmake/info_claims.cmake` with the `savestate` boolean and exact-value checks, removed `savestate` from the unsupported loop (only `load_subsystem` remains), and added the `savestate` mapping to `libretro.cheats.state`, `libretro.state.deterministic` and `libretro.state.no_alloc`.
- Extended `tests/cmake/info_claims_self_test.cmake` with controls rejecting `savestate=false`, `savestate_features=serialized`, a missing `savestate_features` key and an ungrounded `libretro.state.deterministic` row, plus a base-file pass; the existing synthetic `libretro_saves` controls are unchanged.
- Replaced the final sentence in `docs/libretro.md` with the claim, envelope composition (core body plus the 32-byte host header and 16,656-byte canonical cheat table) and the netplay caveat.
- Added the `savestate` row to the `docs/testing.md` claim table, replaced "Its 19 self-tests" with "Its self-tests", and rewrote the closing sentence to name only `load_subsystem`. The page grew 124 bytes, well inside the 576-byte headroom.

## Task Commits

Each task was committed atomically:

1. **Task 1: Exact .info claim staged behind the checker** - `412e7458` (feat)

## Files Created/Modified

- `libretro/schwaystation_libretro.info.in` - the exact `savestate` and `savestate_features` claim
- `tests/cmake/info_claims.cmake` - boolean, exact-value, unsupported-list and mapping changes
- `tests/cmake/info_claims_self_test.cmake` - five new controls and the removed `savestate` unsupported control
- `docs/libretro.md` - claim, envelope composition and netplay caveat
- `docs/testing.md` - `savestate` claim row and corrected closing sentence

## Decisions Made

- The claim is published only after the checker requires the exact literals and the self-test proves every malformed or ungrounded variant is refused.
- The `savestate_features` refusal control uses a CMake bracket argument so the literal `savestate_features = "serialized"` appears in the file for the acceptance grep while remaining escape-free.

## Deviations from Plan

- **Pre-applied bookkeeping (no edit needed).** The plan's action to add the 5,500-line ceiling paragraph to `.planning/REQUIREMENTS.md` and change `-DLIMIT=5460` to `-DLIMIT=5500` in both workflows and both `workflows.cmake` patterns was already present at HEAD (the plan itself notes revision `4911f0c5` pre-applied the limit). This plan verified the state instead of re-writing it, and the line-budget producer measured 5,469 lines, under the ceiling.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- SERIAL-02's deterministic claim is now published behind its gate; 21-05 adds the one `workflows.cmake` repository-check pattern that the ceiling already accommodates.
- No blockers.

---

*Phase: 21-hosts-save-rewind-and-continue*
*Completed: 2026-12-14*

## Self-Check: PASSED

- All 5 modified files and this SUMMARY exist on disk.
- Commit 412e7458 is an ancestor of HEAD.
