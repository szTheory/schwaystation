---
title: "Gate a real-time multiple on one named host class"
status: pending
priority: P2
resolves_phase: 23
source: "CROSS-PROJECT-LESSONS item 11, audited 2026-12-17"
created: 2026-12-17
theme: perf
---

## Goal

Nothing currently asserts the core runs at 60 Hz anywhere; the nightly bench reports `p50_us` with no threshold.

## Acceptance Criteria

- The nightly bench prints `RTM = 16667 / p50_us` and fails below 1.0 for one **named** host class (macos-15 arm64),
  using the existing `--bench` path that isolates `schway_run_frame`.
- The threshold is recorded in `quality.json` with its producer run URL.
- Instruction-count gating is unchanged; this adds a wall-clock claim beside it, not instead of it.
