---
title: "Audio property tests, and a digest guard on the state layout"
status: pending
priority: P1
resolves_phase: 23
source: "CROSS-PROJECT-LESSONS items 7, 8, 9, audited 2026-12-17"
created: 2026-12-17
theme: core
---

## Goal

Stop a golden PCM hash from freezing a mix bug, and stop a layout change from shipping without a format bump.

## Acceptance Criteria

- `spu.audio.properties`: DC offset bounded, clipped-sample fraction at a documented bound, sample zero exactly
  at zero volume, peak amplitude non-decreasing across the volume range.
- A SHA-256 over the ordered visitor field list `(name, width, count)` is pinned to `SCHWAY__STATE_FORMAT`;
  adding, renaming or resizing a visited field without moving the constant fails, naming the field.
- Both carry a planted-failure control.
