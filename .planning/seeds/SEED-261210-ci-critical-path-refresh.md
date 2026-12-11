---
id: SEED-261210-ci-critical-path-refresh
status: dormant
planted: 2026-12-10
planted_during: v3.0 milestone audit
trigger_when: the next phase that changes the CI route, the quality producers, or the timing bounds
scope: medium
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261210: The critical-path timing gate has not compared a matching workload since Phase 17

## Why This Matters

`quality.json` stores `ci.critical_path_s` with `workload_sha256=76b24c47…` and the 2,249–3,293 s interval from
Phase 17 run 46444103198 (2,485 s). Every later PR measured a different fingerprint, so
`scripts/ci-critical-path.sh` prints "unbaselined workload … comparison deferred" and exits 0. The gate has not
enforced the bound since Phase 17.

Measured evidence:
- Phase 18 final PR: 2,231 s at fingerprint `e413af3a…`.
- Phase 19 final PR (run 48636104729): 4,731 s at fingerprint `6c7e7abb…`, 1,438 s above the stored ceiling. The
  critical path was `be32 (broad)` at 78m15s, not the media or build lanes.

The Phase 17 verification's claim that "no later-phase deferral is needed" is contradicted by both later runs and
was corrected in `17-VERIFICATION.md`.

## What This Does Not Establish

4,731 s is not yet proven to be the route's stable cost: the BE32 shard grew by 14 tests in Phase 19, but the
measured time is dominated by pre-existing slow cases (`spu.fixture` 885 s, `libretro.content.legacy` 570 s). A
refresh must decide whether to ratchet the bound to a measured matched route or to split the shard, with the
producer output and run URL recorded in `quality.json` — not a guessed widening.
