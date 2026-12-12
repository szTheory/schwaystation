---
phase: 20-deterministic-save-state-format-and-visitor
plan: 05
subsystem: state
tags: [save-state, documentation, quality-ratchet, decision-record]

requires:
  - phase: 19
    provides: the six-pass state walk, body CRC-32 and public visitor
  - phase: 20
    plan: 04
    provides: the cards-included mode, cross-mode refusal and measured ordinary state size
provides:
  - embedding, runner, cheat and saves guides matching the shipped 24-byte header contract
  - documented visitor contract, options API and cards-mode policy
  - dated DEC.62 and DEC.67 amendments for the explicit cards mode
  - a green full local `cmake --workflow --preset ci` on the final head
affects: [21]

actuals:
  tokens: 5147
  tasks: 3
  commits: 4
plan_head_before: 8eb579e65b47be3b34fc3765e0223d828012d12b
plan_head_after: b4736c57d797399e7485de2b3028d782af63131d

tech-stack:
  added: []
  patterns:
    - "Measure the state producer locally, record the exact value and defer the registry write to the hosted override"
    - "Readers see the header layout, visitor contract and cards policy in the guide that owns each claim"

key-files:
  created: []
  modified:
    - docs/embedding.md
    - docs/runner.md
    - docs/cheats.md
    - docs/saves.md
    - .planning/preparation/DECISIONS.md
    - .planning/preparation/PSX-PERIPHERALS-AND-SAVES.md
    - libretro/libretro.c
    - tests/api/v12.c

key-decisions:
  - "The local state.stable_bytes producer measured 3,757,758 with exit 0; quality.json is left for the orchestrator's hosted run because the hosted preflight overrides a local value"
  - "The embedding guide names body CRC-32 20-23 and states that a corrupted format or behaviour word reports version or behaviour, not CRC"
  - "The visitor walk is documented as header-first with header.crc emitted as zero and the host recomputing it from the body"
  - "DEC.62 and DEC.67 keep ordinary states free of card bytes and generations while naming the explicit SCHWAY_STATE_INCLUDE_CARDS mode"

requirements-completed: []

coverage:
  - id: D1
    description: "The local stable-state producer printed state_bytes=3757758 and exited 0; the quality.json state.bytes bound and its hosted run URL await the orchestrator's hosted preflight, since the hosted value overrides a local one."
    requirement: STATE-06
    verification:
      - kind: other
        ref: "build/ci/tests/schwaystation-test-state state.stable_bytes -> state_bytes=3757758, exit 0"
        status: pending
    human_judgment: false
  - id: D2
    description: "The embedding guide documents the 24-byte header offsets, body-only CRC, API 12, format 22, behaviour 21, the header-first visitor contract with zero header.crc, the options struct and four _with entries, and the cards mode."
    requirement: STATE-02
    verification:
      - kind: other
        ref: "ctest --test-dir build/ci -R '^(docs\\.api_names|docs\\.budgets)$' and the header/visitor greps"
        status: pass
    human_judgment: false
  - id: D3
    description: "The runner and cheat guides say 24-byte header, and the saves guide documents format 22, the cards mode, the cross-mode refusal, the rollback hazard and the generation bump."
    requirement: STATE-04
    verification:
      - kind: other
        ref: "grep 24-byte header in docs/runner.md and docs/cheats.md; grep format 22 and SCHWAY_STATE_INCLUDE_CARDS in docs/saves.md"
        status: pass
    human_judgment: false
  - id: D4
    description: "DEC.62 and DEC.67 carry a dated STATE-04 amendment and the preparation note names the explicit cards mode as released evidence."
    requirement: STATE-04
    verification:
      - kind: other
        ref: "grep 2026-12-11, STATE-04 and SCHWAY_STATE_INCLUDE_CARDS in .planning/preparation/DECISIONS.md; grep 'explicit cards mode' in the preparation note"
        status: pass
    human_judgment: false
  - id: D5
    description: "The full local cmake --workflow --preset ci exited 0 on the final head (775 tests and 8 release tests passed)."
    requirement: STATE-06
    verification:
      - kind: integration
        ref: "cmake --workflow --preset ci -> CI_WORKFLOW_RC=0"
        status: pass
    human_judgment: false

duration: 15min
completed: 2026-12-12
status: complete
---

# Phase 20 Plan 05: Measured Ratchets, Guides and Decision Records Summary

**The guides now describe the shipped 24-byte format-22 contract, the decision records name the explicit cards mode, the local state producer measured 3,757,758 bytes, and the full local CI is green; the two `quality.json` bound reasons await the hosted run.**

## Performance

- **Duration:** 15 min
- **Completed:** 2026-12-12
- **Tasks:** 3 executed (the `quality.json` writes are deferred to the orchestrator)
- **Files modified:** 8

## Accomplishments

- Ran the local producer `build/ci/tests/schwaystation-test-state state.stable_bytes`: it printed `state_bytes=3757758` and exited 0. The registry check against the stale 3,757,754 bound fails as expected; the scope split leaves `quality.json` to the orchestrator's hosted override.
- Confirmed the body hashes are unchanged by the header growth: `fixtures.gpu_motion.state.150` and `.180` pass with their pinned digests.
- Rewrote `docs/embedding.md`: header offsets (magic 0-7, format 8-11, behaviour revision 12-15, total 16-19, body CRC-32 20-23), the body-only CRC and its version/behaviour reporting, the header-first visitor contract (zero `header.crc`, recompute from the body, body-only runner hash), the options struct and four `_with` entries, and the cards mode with its generation bump and cross-mode refusal.
- Corrected `docs/runner.md` and `docs/cheats.md` to the 24-byte header, and documented format 22, cards mode, cross-mode refusal, the rollback hazard and the generation bump in `docs/saves.md`.
- Amended DEC.62 and DEC.67 with dated STATE-04 amendments and updated the preparation note to name the explicit cards mode as released evidence.
- Fixed two stale call sites the phase gate exposed: the libretro unserialize path now passes the new flags argument, and the API v12 test expects the cards format's ordinary-plus-262,152 size.
- Ran the full local `cmake --workflow --preset ci`: exit status 0, 775 tests and 8 release tests passed.

## Task Commits

1. **Task 1: local producer measurement** - no commit (the `quality.json` write is deferred by the scope split; measured `state_bytes=3757758`, exit 0)
2. **Task 2: guides** - `6e9a628e` (docs)
3. **Task 3: decision amendments** - `59281f7d` (docs)
4. **Task 3 auto-fix: libretro diagnostic flags** - `bcf3543b` (fix)
5. **Task 3 auto-fix: API v12 cards round trip** - `b4736c57` (fix)

## Files Created/Modified

- `docs/embedding.md` - 24-byte layout, CRC scope, visitor contract, options and cards mode, API 12
- `docs/runner.md` - `--hash-state` header size 24
- `docs/cheats.md` - runner state hash header size 24
- `docs/saves.md` - format 22, cards mode, cross-mode refusal, rollback hazard, generation bump
- `.planning/preparation/DECISIONS.md` - dated DEC.62 and DEC.67 amendments
- `.planning/preparation/PSX-PERIPHERALS-AND-SAVES.md` - explicit cards mode as released evidence
- `libretro/libretro.c` - pass `0u` flags to the diagnostic state load
- `tests/api/v12.c` - default-options round trip plus the cards-format round trip

## Decisions Made

- The local measurement is recorded as evidence, not written into `quality.json`; the orchestrator writes both bound reasons from the hosted preflight and WASI producer, and the hosted values win on mismatch.
- The embedding guide spells the header offsets and CRC scope separately from the format history so a host can seal or verify a state from the prose alone.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Libretro called the diagnostic state load without the flags argument**
- **Found during:** Task 3 full local CI
- **Issue:** Plan 20-03 added a `flags` parameter to `schway__state_load_diagnostic`; `libretro/libretro.c` still passed four arguments, so the libretro targets failed to compile and the phase gate could not pass.
- **Fix:** Pass `0u` for the ordinary libretro state envelope.
- **Files modified:** `libretro/libretro.c`
- **Commit:** `bcf3543b`

**2. [Rule 1 - Bug] API v12 test expected a cards save to equal the ordinary size**
- **Found during:** Task 3 full local CI
- **Issue:** `tests/api/v12.c` asserted `schway_state_size_with(inst, &cards) == state_size`, which was true before plan 20-04 made `SCHWAY_STATE_INCLUDE_CARDS` a larger format; `abi.api_v12` failed.
- **Fix:** Round-trip default options against the released bytes, and round-trip the cards format with a buffer of ordinary size plus 262,152 bytes.
- **Files modified:** `tests/api/v12.c`
- **Commit:** `b4736c57`

## Deferred to the orchestrator's hosted run

The scope split defers all `quality.json` edits, because the hosted producers are authoritative on the same head:

- `state.bytes`: the local producer measured 3,757,758 (exit 0, `state.stable_bytes`); the orchestrator reads the hosted Linux x64 `Stable state size preflight`, sets floor and ceiling to the hosted value, and writes a dated reason with the literal `state.stable_bytes` and the run URL.
- `size.wasm`: the orchestrator reads the hosted WASI producer's exact measurement, sets floor and ceiling, and writes a dated reason with the literal `size.wasm` and the run URL.

`STATE-06` therefore stays pending until those two reasons exist and the phase gate is re-run. No second `state.bytes` key was added and the 4,194,304-byte ceiling is unchanged.

## Known Stubs

None.

## Threat Flags

None.

---

*Phase: 20-deterministic-save-state-format-and-visitor*
*Completed: 2026-12-12*

## Self-Check: PASSED
