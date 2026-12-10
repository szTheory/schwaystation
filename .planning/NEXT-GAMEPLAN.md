# Next gameplan — get a retail game to gameplay

Synthesized from the v3.0 Phase 19 investigation (2026-12-09). This is the plan for the next body of work,
not a claim of completion.

## What the signal says

Every owner-tested title now boots **through** the BIOS and loads its executable. Verified end to end on
the headless runner: PVD (LBA 16) → path table (18) → root directory (22) → SYSTEM.CNF (23) → EXE (24) →
EXE body, with correct Mode 2 Form 1 data, correct INT1/INT3 sequencing, and the correct GetID answer.

Every title then stalls in **its own init**, in one of two classes:

1. **Interrupt-driven flag waits** — R-Type Delta, Gran Turismo 2 (Arcade), SotN, Silent Hill, PaRappa.
   The game spins on guest RAM flags/counters that its interrupt callback is supposed to set. CD, VBlank and
   DMA interrupts do fire (I_STAT bits 0/2/3), and the BIOS callback dispatcher runs, but the flags are
   **never written**. Examples: R-Type spins on `0x75C54`/`0x75C58`; GT on a counter `< 4`; SotN on a tick.
2. **Exception storm** — Ape Escape (after the SPU DMA4 fix unblocked its flag wait). The guest faults, the
   BIOS handler returns to the faulting PC, and it faults again: a loop through the exception vector and the
   BIOS handler (`0xA0 → 0x5C4 → 0xBFC0D8E0 → 0xBFC0D8E8`).

Already fixed this session (committed, regressed): CD command latch (`480df627`), masked-INT4 handling
(`6279ee72`), SPU DMA4 FIFO availability (`3fb872d2`). The SPU fix demonstrably advanced Ape Escape.

## The two root-cause tracks

**Track A — exception handling / instruction or coprocessor fault (Ape Escape).**
Decode COP0 CAUSE/EPC and the faulting instruction at the exception entry; identify the exception code
(AdEL/AdES/RI/CpU/Bp/overflow/other) and why the BIOS handler returns to the faulting PC. This is likely a
single concrete core defect (an unimplemented instruction, a COP0/COP2 enable or latency error, or a bad
address path). Fix in the owning CPU/COP module with a gated regression.

**Track A result (2026-12-09): the RI is a symptom, not the root cause.** CAUSE `0x428` = ExcCode 10 (RI);
EPC `0x80136010`; the word there is `0x01100001` (SPECIAL fn=1, not a MIPS I instruction) and the fetch
matches RAM/ICache. The core correctly reports `SCHWAY_FAULT_RESERVED_INSTRUCTION`; the game executed a
data word as code (a bad jump/return). The open question is **how the PC reached `0x80136010`** — an upstream
branch/jump/return or state-corruption bug. That is a separate probe, so Track A is deferred behind Track B.

**Track B — interrupt-callback dispatch (the flag waits, shared by most titles).**
The BIOS/game callback dispatcher runs but does not write the game's flags. Determine whether:
- the interrupt is delivered with the wrong source/code to the callback,
- the callback-table entry is not invoked (registration/indirect-call bug),
- the handler runs but is gated on a device event that never fires, or
- the ~0.53 VBlank callback rate starves a VBlank-driven setter (less likely: the flags show zero writes,
  not slow writes).
This is likely one shared bug that unblocks several titles at once.

**Track B result (2026-12-09, second fix).** The drive-status byte fix (`15ed26ee`) let the BIOS directory walk
finish, and both R-Type Delta and SotN then advanced to a *new* shared stall: the BIOS CD driver acknowledged
`HINTSTS` with `07h` while the core had queued INT4 (data end) behind an EOF/EOR sector's INT1. The driver never
clears bit 3, so INT4 stayed at the head of the response queue and every later INT3/INT2 waited behind it. The
reference command table gives ReadN/ReadS `INT3` then `INT1` per sector and lists INT4 only for Play at the end of a
track or disc (SCM.02); the EOF/EOR rule was a misreading. Commit `cb07a8c9` removes it, and both titles now run
entirely in game RAM (no BIOS PCs, no exception loop) and read their data files.

The remaining stall for both titles is a later instance of the same seam: after a two-sector ReadN the game spins on
guest flags (R-Type `0x80075C54`/`0x80075C58`) that its interrupt callback never writes, then re-seeks and retries.
Interrupts fire throughout (I_STAT VBlank/CD/DMA, `mask=0Dh`), so the next probe is what the callback gates on.

Probed further (R-Type, 2026-12-09): the spin at `0x80019300` is the game's **task-queue idle loop**. It runs queued
work items from `0x80075CC4` through `0x800199E4` while `0x80075C58` (pending) is set, and leaves only when
`0x80075C54` (done) becomes nonzero. The one work item submits a job through `0x80023814` with completion callback
`0x80029A50`; that callback **never executes**, so `0x80075C54` is never written. The VBlank hook does run (the BIOS
dispatcher reaches game code at `0x8001CCEC` and the game's handler writes `I_STAT`), and the CD driver acks INT1, so
the job's completion path, not the interrupt dispatch, is the gap. Next probe: identify what `0x80023814` submits
(DMA channel, SPU, or file read) and why its completion never fires — DICR has no channel enabled after cycle ~772M.

**Track B result (2026-12-09, third fix).** The task-queue spin's root cause was the CD-ROM RDDATA cursor. The
retail CD driver reads a 12-byte header then a 2048-byte payload and never reads the 280-byte ECC tail of a raw
2340-byte sector, so when the next sector was delivered the cursor stayed in the old sector and the next header read
returned that tail as garbage; the game's position check failed and it re-seeked the same LBA forever. The
controller's buffer holds one sector, so a delivery while the host is part-way through the current sector replaces
it (a sector the host has not started still queues). Commit `9528280e` implements that and pins it with
`cdrom.sector_buffer_replace`.

Result: R-Type Delta leaves the load loop and draws its controller screen, title screen and main menu; Start/Cross
navigate the menu and the menu animates with audio. Silent Hill draws its SCET logo. After START GAME the screen is
black while the game polls GPUSTAT; the next probe is what that wait is for (a level load, an intro movie, or a
GPU/MDEC readiness gap).

**Milestone result (2026-12-09): gameplay reached.** Point Blank 3 (Europe) reaches its first shooting stage on the
shared core. The headless runner measures all four RETAIL-01 predicates in one session at frames 45000-48000:
gameplay (the "Hit with 1 shot" stage), input-driven change (Cross fire changes the frame hash and audio versus a
no-input twin), picture motion (hashes differ across frames) and changing audio. The same head also reaches R-Type
Delta's title/menu, Metal Gear Solid's title/menu/difficulty/intro, Vagrant Story's "NOW LOADING" and Silent Hill's
SCET logo; those four then stall in one shared libcd two-sector read retry, which is the next technical seam.

Remaining for v3.0: (1) the local RetroArch observer session Plan 19-43 requires, observing the same four
predicates in one attributable frontend session in-memory; (2) the exact-scope COMPAT-04 row; (3) Plan 19-07 review
and verification; (4) phase 19 ship and release; (5) v3.0 audit, completion and cleanup. The pre-existing
`libretro.host.disc_control` failure must also be fixed before CI can be green.

## Phased plan

| Phase | Goal | Gate |
|-------|------|------|
| A1 | Decode and fix Ape Escape's exception storm (Track A). | Ape gets past the exception loop; focused CPU/COP regression red→green. |
| A2 | Fix the interrupt-callback dispatch behind the flag waits (Track B). | At least one of R-Type/GT/Silent Hill/PaRappa advances past its black screen/splash; regression on the dispatcher path. |
| A3 | First retail acceptance: run the four same-session predicates (gameplay, input change, picture motion, audible output) on the first title that reaches gameplay. | RETAIL-01 predicates measured; exact-scope COMPAT-04 row recorded. |
| A4 | Extend the per-title harness and validate the fixes across every owner title. | All tested titles reported with a measured stop point. |

## The efficiency lever: a per-title harness

Turn the ad-hoc probes into one maintained, headless command that reports, per title: frame-timeline
motion, PC region (BIOS/RAM/exception), exception presence, CD command/LBA state, and the stop point. Then
every fix is validated across all titles in one run instead of a manual RetroArch pass. This is a
verification tool, run once per candidate head, not a new repository gate.

## Why this is the efficient order

- Track A is a single concrete core defect and the most likely quick win (Ape is already furthest).
- Track B is one shared mechanism that likely unblocks several titles; fixing it before per-title work
  avoids chasing five separate symptoms.
- The harness makes each fix measurable and prevents regressions across titles.
- Acceptance (A3) waits until a title actually reaches gameplay, so we do not re-run the expensive
  four-predicate session for every intermediate fix.

## Immediate next action

Finish the in-flight Ape exception decode (CAUSE/EPC/faulting instruction), then land the Track A fix and
re-run the harness on all titles. If Track A is not a core defect, start Track B with the callback
dispatcher trace.

## Adopted process changes from the 2026-12-09 cross-project review

Verified by four read-only agents against this repository; details and IDs in LESSONS.md (XFER-123..132).

1. **Human-visible gate per milestone.** The four-predicate retail session stays the only way a playability
   milestone closes; fixtures alone do not close one.
2. **Short current-state page.** Add `.planning/CURRENT.md` (target: under 100 lines: phase, plan, stop, next
   action) and keep STATE.md as the append-only history. Do this at the next phase boundary, not mid-acceptance.
3. **Fix harness faults inside the step.** A broken observer or wrapper is repaired in place with a recorded
   reason; it no longer spawns a prerequisite plan. One-shot claims stay for retail media only.
4. **Owner-local diagnostic lane.** Document the existing route (process-local env values, aggregate traces,
   released reference binaries as read-only triage, no commercial bytes retained) in `docs/testing.md`.
5. **Fault records.** Add a `stage` field and real opcodes at bus/COP0 fault sites so a first-fault log names
   where it happened.
6. **Host-test budget.** Record `tests/retroarch/` (1,958 lines) as a seed to reduce, not a new gate; no fixed
   ceiling without a named recurring fault.
7. **Branch hygiene.** Push the phase branch at ship; prune local branches whose remotes are gone.
8. **Not adopted:** a libfuturo adapter (zero grounded references here), a permanent per-title retail harness
   (Plan 19-06 forbids it for a one-off), and any planning-file fingerprint change (already correct).
