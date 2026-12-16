---
id: SEED-261211-pbp-refusal-reason
status: dormant
planted: 2026-12-11
planted_during: v0.19.0 Steam Deck smoke test
trigger_when: the next phase that touches the libretro content-load path or PBP support
scope: small
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
  status: dormant
---

# SEED-261211: A refused PBP reaches the frontend with no reason

## Why This Matters

Three USA PBPs (Final Fantasy VII, Castlevania: Symphony of the Night, Ape Escape) returned to ES-DE before any
boot; RetroArch logged only `Failed to load content` and unloaded the core. The loader knows why: `host/disc_pbp.c`
reports `PBP layout is unsupported` or `PBP metadata is invalid`, and the image-open error carries a message. The
libretro path drops it — `lr_disc_open_one` discards the `schway_disc_image_error`, and `lr_disc_open_set` returns
false without logging — so the owner cannot tell an encrypted/official PSN PBP from a malformed one.

PBP support is the documented unencrypted PSISO subset; a refusal for the rest is correct. The defect is the
missing reason.

## First Step

Log the open error's message through the frontend log interface in the libretro load path before returning false
(no path, no bytes, no guest data), and assert it with the existing invalid-PBP fixture in
`tests/libretro/host.c` (`content-pbp`). Keep the message stable enough for a bug report to quote.
