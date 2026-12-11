---
id: SEED-261201-ply
status: dormant
planted: 2026-12-01
planted_during: v3.0 phase 18 plan 02
trigger_when: before the next plan that changes the playable input oracle across direct and normal-disc runs
scope: Share the schedule-derived gameplay expectation calculation without merging boot-specific checks.
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261201-ply: Keep playable runner expectations aligned

## Why This Matters

`cmake/PlayableFixture.cmake` currently parses Cross edges and derives the player position, direction and pitch
separately in the direct-run and normal-disc cases. The tests pass from the same `.inputs` schedule, but future
gameplay changes could update one expectation path and leave the other behind.

## When to Surface

**Trigger:** before a plan adds or changes playable gameplay assertions in both runner paths. Consider one small
shared schedule/model helper while leaving BIOS, cue-sheet, boot-offset and repeat checks local to the disc path.
Keep this a test-maintenance seed, not a new playability requirement.

## Scope Estimate

Small — limited to the duplicated expectation calculation and its existing selectors.

## Breadcrumbs

- `cmake/PlayableFixture.cmake`
- `tests/fixtures/playable.inputs`
- `.planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-02-PLAN.md`

## Notes

The Plan 18-02 standards review raised this as a non-blocking Duplicated Code judgment call. The direct and
normal-disc selectors passed with the same schedule; no refactor or requirement change was made in this plan.
