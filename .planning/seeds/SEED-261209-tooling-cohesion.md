---
id: SEED-261209-tooling-cohesion
status: dormant
planted: 2026-12-09
planted_during: Phase 19 review (Plan 19-07)
trigger_when: the next phase that touches runner traces or the libretro test harness
scope: small
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261209: Three tooling-cohesion fixes

## Why This Matters

The Phase 19 review found three places where test or diagnostic tooling can drift from the code it measures without
any test failing. None blocks retail acceptance; each is a small, self-contained repair.

## Items

1. **`runner/trace.c` duplicate histogram paths.** The tail and cumulative `iohist` paths carry their own line
   format and update logic over the same `io_histogram_entry`. Extract one write-line helper and one update helper
   so the two outputs cannot disagree.
2. **Duplicated diagnostics mode numbers.** `libretro/libretro.c` and `tests/libretro/host.c` each define the
   test-only diagnostics mode values numerically. Reordering the core enum would silently make the test drive a
   different mode. Share the constants through a small test-only header.
3. **Self-derived recovery bounds.** `tests/libretro/host.c` asserts exact instruction counts and cycle constants
   the test itself computed (`recovery_release_to_keyon_insns`, `RECOVERY_FIFO_PAIRS`,
   `RECOVERY_CYCLES_PER_AUDIO_PAIR`, `RECOVERY_MAX_INSN_CYCLES`). Hand-derive the count in a comment and assert a
   one-sided, independently justified ceiling, so a queue-depth or tick regression cannot move the bound with the
   implementation.

## What This Does Not Establish

None of the three has caused a measured failure. They are maintainability and oracle-independence work; do not
change a passing bound without recording the derivation that replaces it.
