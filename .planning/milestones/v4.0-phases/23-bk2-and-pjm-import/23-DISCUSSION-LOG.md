# Phase 23: BK2 and PJM import - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-16
**Phase:** 23-BK2 and PJM import
**Areas discussed:** Import shape, Re-timing, Input mapping, Refusals, Sync oracle

---

## Import shape

| Option | Description | Selected |
|--------|-------------|----------|
| Input source | `--import-bk2`/`--import-pjm` behave like `--inputs`; the ordinary frame loop runs the schedule, and `--record-movie` persists it | ✓ |
| Separate execute path | An import command that loads and runs in one step, outside the `--inputs` path | |
| Emit-only | Import writes a `schway-movie 1` file and never runs; syncing needs a second command | |

**User's choice:** [auto] Input source (recommended default).
**Notes:** A separate executor would duplicate the frame loop, its lag accounting and its hash plumbing, and Phase 22 already proved that path. Emit-only would make the sync check a two-step test for no gain. Treating import as an input source makes `--record-movie` the persistence mechanism for free, and makes the sync proof the same shape as the Phase 22 replay proof.

---

## Re-timing

| Option | Description | Selected |
|--------|-------------|----------|
| 1:1 by index | Input record N applies before frame N latches, matching `--inputs` | ✓ |
| Timestamp re-timing | Convert source timestamps onto our frame boundaries arithmetically | |
| Rate conversion | Resample from the source's nominal rate to our measured vblank rate | |

**User's choice:** [auto] 1:1 by index (recommended default).
**Notes:** Both source formats log one record per vblank, which is the same boundary `--inputs` already uses. Timestamp arithmetic would invent a precision the sources do not carry and would make the mapping depend on a clock the core never reads (AGENTS.md rule 4).

| Option | Description | Selected |
|--------|-------------|----------|
| Do not import lag | Our recorder produces our own lag markers; the source's lag log is ignored | ✓ |
| Import the lag log | Translate the source's lag frames into our `lag N` markers | |

**User's choice:** [auto] Do not import lag (recommended default).
**Notes:** Lag is a property of the recording emulator. Importing it would assert a parity between emulators that does not exist, and would contradict the lag markers our own recorder emits for the same run.

---

## Input mapping

| Option | Description | Selected |
|--------|-------------|----------|
| Explicit table, refuse unknowns | Map the documented mnemonic set; refuse any unrecognised mnemonic, controller type or axis by naming it | ✓ |
| Best-effort mapping | Approximate unknown inputs to the nearest known button | |
| Ignore unknowns silently | Drop tokens the importer does not recognise | |

**User's choice:** [auto] Explicit table, refuse unknowns (recommended default).
**Notes:** A silently dropped or approximated button produces a run that looks correct and is not — the worst failure mode for a TAS tool. Our glyph set already coincides with BizHawk's PSX mnemonics, so the table is thin and explicit rather than heuristic.

---

## Refusals

| Option | Description | Selected |
|--------|-------------|----------|
| Named refusals, exit 9 | Savestate-start and unsupported controller types refuse with a message naming the reason or the code | ✓ |
| Generic parse error | Both surface as a malformed-file error | |

**User's choice:** [auto] Named refusals, exit 9 (recommended default).
**Notes:** MOVIE-04 requires the savestate refusal to name its reason. Exit status 9 already means "the movie was rejected" since Phase 22.

---

## Sync oracle

| Option | Description | Selected |
|--------|-------------|----------|
| First-party fixture | Generate BK2 and PJM encoding a known schedule over `tests/fixtures/playable.*`; require the same hashes as the native `--inputs` run | ✓ |
| Retail TAS sync | Import a TASVideos movie and compare against a known-good run | |

**User's choice:** [auto] First-party fixture (recommended default).
**Notes:** A retail sync needs the owner's matching disc and BIOS and cannot be a gate. The `playable` fixture is already a complete first-party game used by the hosted RetroArch lane, so the gate is fully automated and needs no retail bytes.

---

## Claude's Discretion

- The BK2 zip container reader's shape (end-of-central-directory, central directory, local headers, stored and deflated entries). The only constraint is that it reuses the vendored `host/miniz/miniz_tinfl.c` and adds no dependency.
- The exact mnemonic table, the analog source range and the PJM controller type set are research's to pin from primary sources.

## Deferred Ideas

- Writing BK2 or PJM, or round-tripping — a different capability.
- Importing a savestate-start movie — refused, because another emulator's savestate is not our state format.
- Multi-track PBP (todo 059) — disc-format work, unrelated.
- CI work (todos 053, 056, 057) — its own ship after the milestone.
- PAL display and intro audio (todo 055) — P1 but outside v4.0.
