---
id: SEED-261209-display-offset
status: dormant
planted: 2026-12-09
planted_during: Phase 19 retail acceptance (owner observation, Point Blank 3)
trigger_when: the next phase that touches GPU display output, or any milestone that claims visual accuracy
scope: small
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261209: Retail title renders off center

## Why This Matters

While watching Point Blank 3 through the isolated RetroArch during Phase 19, the owner observed that the title
screen is not centered in the window. Every predicate in the retail acceptance (gameplay, input, motion, audio)
passed or was being measured independently, so this is a visual-accuracy defect, not an acceptance blocker. It is
exactly the kind of human-visible seam the milestone exists to surface.

## What Is Known

- The game programs a display area and ranges: the earlier whole-run probe recorded GP1 `05h` display start
  `0x05000400`, horizontal range `06h` `0x06c7e27e`, and vertical range `07h` `0x0704682b` (Y1=43, Y2=282) on
  another title; the Point Blank 3 values were not captured.
- The core's frame output is a fixed 320x240 or 640x240 image; `src/gpu.c` keeps the display start and ranges, and
  `src/frame.c` crops. The crop may ignore the display-start offset (and the horizontal range), so the visible
  window is shifted relative to what a console shows.
- The owner also noted the FMV playing very fast; that pass was intentionally unthrottled (vsync and audio sync
  off), so it is not evidence of a timing defect.

## Steam Deck smoke evidence (2026-12-11, v0.19.0)

The owner's Deck pass widened the pattern. The **BIOS itself** is clipped at the bottom and off-center on Point
Blank 3, Pool Hustler, Revolution X, Ridge Racer and Actua Pool, and Actua Pool's Mirage logo is cut off at the
bottom. Point Blank 3's title screen is clipped and flashes black; Pool Hustler's title and menu are clipped while
its table is centered; Revolution X's title is off-center. A clipped BIOS across unrelated titles points at the
core's display-area crop (or the vertical range) rather than per-game behavior.

## What This Does Not Establish

Whether the shift comes from the display-start offset, the horizontal range, the host's integer scaling, or a
combination. No capture was retained (commercial content stays local), so the seed needs a self-authored fixture
that programs a non-zero display start and a known range, plus a host-independent expected crop.

## First Step

Extend an owned GPU fixture to program GP1 `05h` with a non-zero start and check the emitted frame's crop against
an independently computed expectation; then compare the retail title's GP1 values against the core's output.
