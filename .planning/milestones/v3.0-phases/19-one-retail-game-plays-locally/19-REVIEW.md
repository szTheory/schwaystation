---
phase: 19-one-retail-game-plays-locally
reviewed: 2026-12-09T23:20:00Z
depth: standard
files_reviewed: 12
files_reviewed_list:
  - src/cdrom.c
  - src/cdrom.h
  - src/cdrom_sector.c
  - src/spu.c
  - src/bus.c
  - libretro/libretro.c
  - runner/main.c
  - runner/trace.c
  - runner/trace.h
  - tests/libretro/host.c
  - docs/hardware/cdrom.md
  - docs/hardware/spu.md
findings:
  critical: 0
  warning: 4
  info: 3
  total: 7
  necessity: 0
status: fixed
---

# Phase 19: Code Review Report

**Reviewed:** 2026-12-09T23:20:00Z
**Depth:** standard (independent read-only review plus the phase executor)
**Files Reviewed:** 12
**Status:** fixed — three warnings fixed with red→green regressions; one accepted as a documented deviation; three info items become seeds

## Summary

The phase diff since `origin/main` covers the CD-ROM interrupt and buffer fixes, the SPU DMA4 FIFO fix, the bounded
`iohist` trace, the libretro disk-control and stop handling, the on-demand INT1 status byte, and the measured compatibility
row. The production changes match the hardware notes in `docs/hardware/cdrom.md` and
`docs/hardware/spu.md`, and no commercial byte, private path or capture is retained. Three warning-level
correctness findings were fixed in this review round with checks that fail before the fix, one is accepted as a
documented deviation with a seed, and the remaining items are tooling maintainability recorded as a seed.

## Findings and disposition

| # | Severity | Finding | Disposition |
|---|---|---|---|
| W-1 | warning | A deferred INT1 builds its drive-status byte at acknowledgement time, so a command executed while it waited (Pause/Stop clearing Read) can change what the report says. `src/cdrom_sector.c`. | Accepted as a documented deviation: pushing the byte at delivery makes it visible in the FIFO before the interrupt is raised, which broke the nightly control's alignment; the hardware-correct delivery-time sample needs its own state field and a format bump. `SEED-261209-deferred-int1-status`; `docs/hardware/cdrom.md` records it. |
| W-2 | warning | Play report mode (Setmode bit 2) raised INT1 through the data-ready helper, adding a one-byte response where the reference report carries eight time bytes. `src/cdrom_sector.c`. | Fixed: Play report has its own interrupt path with no bytes, and the deviation is documented in `docs/hardware/cdrom.md`. |
| W-3 | warning | STATX DMAWrite availability (bit 8) required an empty FIFO while the DMA4 request path accepted a FIFO with room. `src/spu.c`. | Fixed: both use `< SCHWAY__SPU_FIFO_HALFWORDS`. Red→green in `spu.model`; documented in `docs/hardware/spu.md`. |
| W-4 | warning | The libretro core returned before delivering video/audio for every non-frame stop, including the guest's clean exit hook where the pre-diff core delivered the frame. `libretro/libretro.c`. | Fixed, then corrected at ship: the exit hook completes the frame it ran (`df7c6f31`), and a budget stop also delivers its scanout and queued audio (`08b1bef4`); only a fault returns before delivery. Withholding a budget stop's frame spent a host call without a frame and desynchronized RetroArch's replay and frame accounting from the runner; see `19-VERIFICATION.md`'s post-verification amendment. |
| I-1 | info | `runner/trace.c` duplicates the `iohist` line format and histogram update between the tail and cumulative paths. | Seed `SEED-261209-tooling-cohesion`: one writer and one updater so the two paths cannot drift. |
| I-2 | info | Test-only diagnostics mode numbers are duplicated between `libretro/libretro.c` and `tests/libretro/host.c`; reordering the enum would silently drive a different mode. | Seed `SEED-261209-tooling-cohesion`: share the constants through a test-only header. |
| I-3 | info | The recovery tests assert self-derived instruction counts and cycle constants as exact values, so a queue-depth or tick regression moves the bound with the implementation. | Seed `SEED-261209-tooling-cohesion`: hand-derive the count in a comment and assert a one-sided, independently justified ceiling. |
| I-4 | info | The INT1 status byte is synthesized on a result read rather than stored, so a guest that never reads it cannot fill the FIFO with status bytes. | Accepted: a draining guest sees the same byte; the frozen disc-boot fixture no longer loses its later TOC responses. `docs/hardware/cdrom.md` records it. |

## Fix evidence

- `cdrom.data_read_int1_only` fails at the deferred-byte check with the old acknowledgement-time byte and passes
  with the delivery-time byte.
- `spu.model` fails the partial-FIFO availability check with the old `transfer_count == 0` test and passes with the
  room test.
- The full `cdrom`, `spu`, `disc` and `libretro` suites pass on the fixed head (see `19-VERIFICATION.md`).

## Boundaries checked

- **Private data:** the new logs emit region, source, probe and board values and GPU register values only; the
  tests assert the disc path and serial never appear. No BIOS or disc bytes, captures or private paths are retained.
- **Compatibility scope:** the ledger row carries the title, region, media, four predicates and date; the serial,
  rcheevos MD5 and track SHA-1 are omitted as unvalidated. No other row changes; libretro stays experimental.
- **Fixtures:** the frozen disc-boot fixture is unchanged; the frozen media baseline and its historical artifact
  remain untouched.

---

_Reviewed: 2026-12-09T23:20:00Z_
_Reviewer: the agent (independent read-only review plus the phase executor)_
_Depth: standard_
