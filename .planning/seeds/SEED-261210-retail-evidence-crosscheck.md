---
id: SEED-261210-retail-evidence-crosscheck
status: dormant
planted: 2026-12-10
planted_during: v3.0 milestone audit
trigger_when: the next phase that changes the compatibility ledger or the retail evidence file
scope: small
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261210: The retail ledger row and its evidence file are only predicate-checked

## Why This Matters

`tests/compat/tests.cmake` (`compat.ratchet.rows`) reads `tests/compat/retail-evidence.csv` and substitutes only the
predicate into the fresh ledger row. The ledger's `evidence` string also encodes the region, profile and media
(`retail.point_blank_3.pal.scph5502.chd:observed=2026-12-09`), and the ledger row carries the date. A mismatch in
profile, media or date between the two files would still pass.

Current values agree: PAL, CHD, SCPH-5502, 2026-12-09.

## What This Does Not Establish

This is an evidence-integrity check, not a new compatibility claim. Do not widen the predicate comparison into a
second source of truth; compare the fields the two files already both carry.
