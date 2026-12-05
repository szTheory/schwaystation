---
phase: 19-one-retail-game-plays-locally
plan: "01"
subsystem: testing
tags:
  - dev0
  - psx-spx
  - github-actions
  - cmake
requires: []
provides:
  - Public DEV0 and GitHub Actions source evidence with explicit unresolved limits
  - Passing owned normal-boot tracer and verified Phase 19 test inventories
affects:
  - Phase 19 Plan 19-02
  - Phase 19 Plan 19-04
actuals:
  tokens: 2956
  tasks: 2
  commits: 2
commits: 2
plan_head_before: ceeeb58dce6d97001e8b2e06e644374f14d95558
plan_head_after: b4b4928020033ab8d0182a86334b11b578e3cb58
tech-stack:
  added: []
  patterns:
    - Record actual checkout tree identity instead of inferring it from Actions run head_sha
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-SOURCE-EVIDENCE.md
  modified: []
key-decisions:
  - Preserve DEV0 bus behavior because available public sources do not define an absent-device read/write/fetch contract.
  - Keep Main CI as the fallback whenever the checkout tree, artifact, current attempt, or required job results cannot be verified.
patterns-established:
  - Distinguish an assigned expansion window from a genuinely unmapped address gap.
  - A tested-checkout receipt records the actual checked-out commit and tree; run.head_sha alone is insufficient.
requirements-completed: []
coverage:
  - id: D1
    description: Existing owned OpenBIOS normal-boot runner path passes; this does not establish retail-title playability.
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^fixtures[.]disc[.]normal_boot$' --output-on-failure --no-tests=error"
        status: pass
    human_judgment: false
  - id: D2
    description: Existing CMake registrations, inventories, and repository-check budget are verified; Actions receipt constraints are recorded.
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "cmake --preset hygiene; ci.classify; policy.gate_budget; tests/cmake/line_budget.cmake (4,809/4,809)"
        status: pass
    human_judgment: false
  - id: D3
    description: The exact behavior of reads, writes, and instruction fetches with absent DEV0 remains unproven and blocks Plan 19-02 behavior changes.
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: .planning/phases/19-one-retail-game-plays-locally/19-SOURCE-EVIDENCE.md#dev0-memory-contract
        status: unknown
    human_judgment: false
  - id: D4
    description: Artifact metadata is run-scoped and does not expose run_attempt; the receipt attempt claim must match live run metadata or Main CI stays full.
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: .planning/phases/19-one-retail-game-plays-locally/19-SOURCE-EVIDENCE.md#github-actions-checkout-and-receipt-contract
        status: unknown
    human_judgment: false
metrics:
  duration: 19min
  completed: 2026-12-04
status: complete
---

# Phase 19 Plan 01: Source evidence and boot tracer summary

**The owned OpenBIOS runner boot passes and CMake inventories are established; public sources do not define absent-DEV0 behavior or server-side artifact-attempt identity.**

## Performance

- **Runtime/model:** Codex / `gpt-6-luna`, selected by the GSD execution context.
- **Duration:** 19 minutes, using the GSD dispatch timestamp and completion time.
- **Started:** 2026-12-05T02:35:35Z.
- **Completed:** 2026-12-05T02:54:15Z.
- **Tasks:** 2/2.
- **Plan deliverable files modified:** 1.

## Accomplishments

- Ran the normal CI configure/build and the exact `fixtures.disc.normal_boot` CTest. It passed twice through the checked OpenBIOS handoff and generated fixture, including the tracer feedback rerun. No retail assets were used.
- Confirmed existing registration and sorted inventory ownership for `tests/bus`, `tests/cpu`, `tests/libretro`, `tests/compat`, `tests/policy`, and `tests/hygiene`.
- Measured repository-check code at 4,809 lines, exactly the existing 4,809-line ceiling. Recorded official GitHub checkout/run/attempt/artifact semantics and a minimal fail-closed receipt contract for Plan 19-04.
- Kept emulator behavior unchanged because public references do not determine what a disconnected DEV0 device does.

## Task Commits

1. **Task 1: Prove the existing owned boot path and resolve its first-fault hardware contract** — `226bf456` (`docs`).
2. **Task 2: Establish existing inventories and verify the Actions proof boundary** — `b4b49280` (`docs`).

## Files Created/Modified

- `.planning/phases/19-one-retail-game-plays-locally/19-SOURCE-EVIDENCE.md` — source conclusions, unresolved facts, normal-boot evidence, inventory ownership, budget, and Actions receipt limits.

## Decisions Made

- Keep Plan 19-02 blocked from DEV0 behavior edits until public evidence establishes the absent-device contract. Address `1F000084h` remains only a hypothesis; no value or title-specific behavior was added.
- Plan 19-04 can use a bounded run/attempt receipt plus the explicit current-attempt jobs API, but must keep Main CI full if receipt provenance or any required job result is ambiguous.
- Carry forward the 4,809-line budget without speculative allowance.

## Verification Evidence

- Normal-boot tracer command, first run: exit 0; `fixtures.disc.normal_boot` passed 1/1 in 2.56 seconds.
- Tracer feedback rerun after Task 1 commit: same command, exit 0; passed 1/1 in 2.35 seconds.
- Hygiene verification: `cmake --preset hygiene` exit 0; `ci.classify` 1/1 pass; `policy.gate_budget` 1/1 pass; `tests/cmake/budgets.cmake` exit 0.
- Workflow preflight: pinned-action check, timeout-comment check, and disc-registration check each exited 0. Selected inventories were sorted; both CI and hygiene configure-time inventory equality checks passed.
- Repository-check line budget: exit 0 at 4,809/4,809.
- `git diff --check origin/main` exited 2 because the existing Phase 19 plan files have trailing blank lines at EOF. This finding predates this plan's changes, is outside its declared files, and was left untouched. The plan's staged evidence-file whitespace checks passed.
- All checks were local; no hosted run URL exists for this discovery plan. No test log was retained. The two generated normal-boot PNGs were removed after verification.

## Issues Encountered

- The public psx-spx Memory Map/Memory Control/CPU references distinguish DEV0 from unused gaps and explain configurable address windows and general port timings, but do not establish absent-DEV0 values by width/lane, disconnected writes/fetches, or absent-device cycle cost. This is a real blocker for Plan 19-02. [DEC.26](../../preparation/DECISIONS.md) and [docs/hardware/bus.md](../../../docs/hardware/bus.md) currently apply unused-gap behavior to the expansion window without evidence specific to a disconnected DEV0 device.
- GitHub documents PR merge-ref checkout and run-attempt-specific job lookup. Artifact records expose run ID, expiry, and digest but no attempt field; if a receipt's current-attempt name/payload cannot be validated against the live run, the Main route must remain full.
- The prescribed diff check reported unrelated, already-present plan whitespace. No out-of-scope files were changed.

## Next Phase Readiness

Plan 19-01 is complete. Plan 19-02 is blocked on authoritative evidence for the absent-DEV0 behavior; do not guess a returned value or edit the bus until that source fact is established. Independent Actions proof work can proceed with fail-closed full-CI fallback. The phase orchestrator acts next; no user action is needed for this plan.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-04*

## Self-Check: PASSED

- Source evidence and summary files exist.
- Task commits `226bf456` and `b4b49280` are ancestors of the plan head recorded above.
- Frontmatter includes the requirements-completed field, block-style coverage entries, measured task commits, and plan heads.
- Task-generated normal-boot PNG was removed.
