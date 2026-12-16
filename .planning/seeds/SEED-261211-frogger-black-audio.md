---
id: SEED-261211-frogger-black-audio
status: dormant
planted: 2026-12-11
planted_during: v0.19.0 Steam Deck smoke test
trigger_when: the next phase that touches display enable, scanout or SPU output
scope: small
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
  status: dormant
---

# SEED-261211: Frogger boots to a black picture while audio continues

## Why This Matters

Frogger (Europe) booted, then showed a nearly black screen for the whole ten-second capture while audio continued
(the owner heard it as garbled). The core's own diagnostic distinguishes `display-disabled output=black-frame` from
a black picture with the display enabled; the smoke run did not capture which one occurred.

This is distinct from the CD streaming stalls: the guest keeps producing audio, so it is running, and the picture
path is the question.

## First Step

On the owner's machine, load the title with the frontend log captured and check the core's runtime state line:
`display-disabled` (the guest never enables the display, or the core misreads GP1 `03h`) versus a delivered black
frame (scanout or VRAM). If the display is enabled, compare the GP1 `05h`/`06h`/`07h` display area with the emitted
crop — the same seam as `SEED-261209-display-offset`. No commercial bytes are retained.
