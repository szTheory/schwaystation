---
title: "Support multi-track PBP disc images"
status: pending
priority: P3
resolves_phase: 22
source: "Owner Steam Deck PBP report and PR #70, 2026-12-15"
created: 2026-12-15
theme: disc
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Admit a PBP whose disc image carries audio tracks, so a retail single-disc PBP with CD audio loads the way the same
disc's CHD and BIN/CUE already do.

## Why this is separate from the metadata fix

PR #70 removed two size-word comparisons that were rejecting valid files at the metadata stage. That was a
validation defect: the words are documented as file size minus a fixed constant, the second marked unknown, and
nothing downstream read them.

What remains is not a defect but a **feature boundary**. `host/disc_pbp_metadata.c` requires a single track: `A0`
first track 1, `A1` last track 1, exactly one track record, and a final `first_track == 1 && last_track == 1`. A
14-track image — the owner's Ridge Racer (USA), one data track plus thirteen audio — now reports
`SCHWAY_DISC_IMAGE_UNSUPPORTED`, which surfaces as "PBP layout is unsupported". That is the honest result: the
container is understood and the disc is simply more than the reader supports.

The same disc loads fine as CHD and as BIN/CUE, so the CD-audio path itself is not in question; only the PBP
container's multi-track layout is.

## What the format does and does not document

psx-spx (*CDROM File Formats*, PBP) documents the TOC at `+0x800` as `0Ah`-byte entries and gives worked examples
including a lead-in with `A0`/`A1`/`A2` plus real track entries. It states plainly that **audio compression is
unknown** and that **multi-disc format is unknown**. So the track table is documented well enough to read; the
per-track audio payload encoding is not.

That distinction sets the shape of the work: parsing and exposing the track table is tractable from the
documentation, while actually decoding compressed audio tracks is not specified and must not be guessed at.

## Acceptance Criteria

- The TOC parser reads every track entry rather than refusing above one, with the existing per-entry validation
  (control byte, ADR, BCD track number, MSF fields) preserved and extended to tracks above 1.
- A generated fixture with a data track plus audio tracks is admitted and reports the right track count, types,
  pregaps and leadout through the normalized TOC.
- A PBP whose audio payload cannot be decoded still reports a specific reason, never a generic metadata error and
  never silence presented as success.
- `libretro.content.pbp`, `runner.disc.pbp` and `disc.image.*` keep passing; no retail bytes enter the repository.
- The unsupported result names multi-track audio as the reason while the feature is incomplete, so a user report
  distinguishes "not supported yet" from "malformed file".

## Binding

Bind this to the phase that next touches disc formats or CD audio. It is a feature, not a fix, and should not be
folded into a validation or CI change.
