---
id: SEED-261211-deck-cd-stalls
status: dormant
planted: 2026-12-11
planted_during: v0.19.0 Steam Deck smoke test
trigger_when: the next phase that touches CD-ROM streaming, the sector scheduler, or the budget stop
scope: medium
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
  status: dormant
---

# SEED-261211: Two retail titles stall during disc streaming

## Why This Matters

On the v0.19.0 core, Magical Drop III (Disc 1) stayed on its loading screen at the 89-second check while the core
logged repeated `runtime state=execution-stop reason=budget`, and Actua Pool (launched from a `Pool Shark` CHD)
showed a prolonged loading screen before the owner quit. Four other PAL titles reached gameplay on the same core,
so this is a title-specific stall, not a global boot failure.

The budget stop means a host call ran a full field without the guest completing a frame. Repeated budget stops at
a loading screen are the same signature the Phase 19 diagnosis chased before the CD-ROM fixes: a guest waiting on
a response the core does not deliver, or a frame boundary the guest never reaches.

## First Step

Reproduce locally with the owner's media (no bytes retained) using the runner's bounded trace: log the CD command,
parameter and IRQ sequence and the LBA before/after each read, as Phase 19 did. Classify the wait as drive-status
poll, command latch, data-end, or a non-CD wait before changing the core. Add a self-authored regression only once
the class is known.
