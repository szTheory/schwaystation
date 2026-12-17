---
title: "Record the test-to-source ratio per milestone and turn device failures into failing tests"
status: pending
priority: P3
resolves_phase: 23
source: "CROSS-PROJECT-LESSONS items 22, 24, audited 2026-12-17"
created: 2026-12-17
theme: process
---

## Goal

Two cheap practices the snapshot is right about.

## Acceptance Criteria

- Each milestone closeout records one measured `git log --numstat` line: source, test, docs, and the
  test-to-source ratio. v4.0 measures **1.26x** over `v0.19.0..HEAD` (4,209 source, 5,314 test, 24,749 docs) —
  below the healthy 2-4x band but nowhere near the 7-60x stall signal.
- The three dormant Deck seeds (`SEED-261211-deck-cd-stalls`, `-frogger-black-audio`, `-ridge-racer-pacing`) each
  name a trigger phase and one failing fixture-based regression, without commercial bytes. A device failure must
  not remain a dormant seed.
