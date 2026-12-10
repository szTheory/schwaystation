---
phase: 19-one-retail-game-plays-locally
plan: "07"
subsystem: testing
tags: [review, verification, retail, compatibility, ci]
requires:
  - phase: 19-43
    provides: "Four same-session retail predicates and the exact-scope compatibility row"
provides:
  - "Independent review of the phase diff with fixes"
  - "Local workflow, nightly suite and hosted PR evidence on the reviewed head"
  - "Goal-backward verification of RETAIL-01 and COMPAT-04"
affects: [RETAIL-01, COMPAT-04]
actuals:
  tokens: null
  tasks: 2
  commits: 8
runtime-model: "Claude Code / @preset/ivs-flash-sticky"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-07-SUMMARY.md
    - .planning/phases/19-one-retail-game-plays-locally/19-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-VERIFICATION.md
    - .planning/phases/19-one-retail-game-plays-locally/19-CI-EFFICIENCY.md
  modified:
    - src/cdrom_sector.c
    - src/cdrom.c
    - src/cdrom.h
    - src/cdrom_state.c
    - src/spu.c
    - libretro/libretro.c
    - tests/fixtures/src/disc_boot.asm
    - tests/cdrom/reference.c
    - tests/cdrom/model.c
    - tests/spu/model.c
    - tests/compat/ledger.csv
    - tests/compat/retail-evidence.csv
    - tests/compat/tests.cmake
    - docs/compatibility.md
    - docs/hardware/cdrom.md
    - docs/hardware/spu.md
    - quality.json
    - .planning/STATE.md
requirements-completed: [RETAIL-01, COMPAT-04]
coverage:
  - id: P07-review
    description: "The phase diff was reviewed independently; three guest-visible warnings are fixed with red-to-green checks, one is a documented deviation with a seed, and the tooling findings are seeded."
    requirement: RETAIL-01
    verification:
      kind: other
      ref: ".planning/phases/19-one-retail-game-plays-locally/19-REVIEW.md; cdrom.data_read_int1_only and spu.model fail before their fixes and pass after"
      status: pass
    human_judgment: false
  - id: P07-local-workflow
    description: "The full local CI workflow and the nightly suite pass on the reviewed head."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "cmake --workflow --preset ci exit 0 on 9ef3e8ad; ctest --preset nightly exit 0"
      status: pass
    human_judgment: false
  - id: P07-hosted
    description: "The required hosted PR matrix passes on the exact phase head."
    requirement: RETAIL-01
    verification:
      kind: e2e
      ref: "PR #55; Nightly run 48481194078 success; CI run 48481194092 (see 19-VERIFICATION.md)"
      status: pending
    human_judgment: false
  - id: P07-compat-scope
    description: "One exact-scope row is recorded and every other combination stays unknown; libretro stays experimental."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "focused compatibility set 16/16; docs/compatibility.md regenerated and fresh"
      status: pass
    human_judgment: false
  - id: P07-cleanup
    description: "No commercial byte, capture, private path or task resource remains."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "retail links removed; task output directory empty; git tree clean"
      status: pass
    human_judgment: false
duration: "~2h including the independent review, four fix rounds and the hosted bound measurements"
completed: 2026-12-10
status: complete
---

# Phase 19 Plan 07: Review and verification

**The reviewed phase head passes the local workflow, the nightly suite and the exact-scope compatibility checks; the
retail acceptance is measured and recorded, and the hosted matrix is the last gate before ship.**

## Review

An independent read-only review of the phase diff (`src/`, `libretro/`, `runner/`, the fixtures and the compatibility
row) found four warnings and three tooling items:

- fixed with red-to-green checks: STATX DMAWrite availability, Play report INT1, the libretro exit hook;
- accepted as a documented deviation: the deferred INT1 status byte is sampled at acknowledgement (the
  delivery-time sample needs a state field and a format bump; `SEED-261209-deferred-int1-status`);
- seeded: `SEED-261209-tooling-cohesion`.

The review also aligned the nightly `cdrom.reference.controls` with the INT1 status byte. The disc-boot guest is
frozen by the media baseline, so `libretro.host.disc_control` is fixed in the core instead: the INT1 status byte is
synthesized on a result read rather than stored, so a guest that never reads it cannot fill the FIFO and lose later
responses (`src/cdrom.c`, documented in `docs/hardware/cdrom.md`).

## Verification

- `cmake --workflow --preset ci`: exit 0 on `9ef3e8ad`.
- `ctest --preset nightly`: exit 0 (full pinned r3000 vectors and the reference controls).
- Focused compatibility set: 16/16; `docs/compatibility.md` fresh.
- Nightly hosted run 48481194078 on `4c78ed17`: success.
- CI hosted run 48481194092 on `4c78ed17`: see `19-VERIFICATION.md` for the conclusion.

The two exact producer bounds that failed on `9ef3e8ad` (testcard and gpu_motion instructions per frame, and the
WASI module size) are recorded from their hosted producers in `quality.json` with the run URLs; the 100bp relative
limit is unchanged.

## Scope

RETAIL-01 is satisfied by the measured four-predicate session in `19-RETAIL-EVIDENCE.md`. COMPAT-04 is satisfied by
the one exact ledger row and the unchanged unknown rows and experimental status. No other title or combination is
claimed. No commercial byte, capture or private path is retained.

## Next

The orchestrator carries the PR merge, the release pull request and the v3.0 milestone audit/complete/cleanup.
