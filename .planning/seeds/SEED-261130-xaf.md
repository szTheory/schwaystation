---
id: SEED-261130-xaf
status: dormant
planted: 2026-11-30
planted_during: v3.0 phase 17
trigger_when: before the next plan that relies on tools/gen_disc.py to prove XA source coverage
scope: Correct XA output-frame accounting and add a truncation control without changing media payloads or hashes.
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261130-xaf: Count decoded XA audio frames in media coverage

## Why This Matters

`tools/gen_disc.py` currently multiplies XA sector count by 2,352, the raw CD sector byte count, and reports that as decoded audio frames. A 37.8 kHz stereo XA Form 2 sector carries 2,016 sample frames, so three sectors cover 6,048 frames even though the current 7,000-frame source can be reported as 7,056 and accepted. This can let truncated XA output pass the media-coverage preflight. The derivation is recorded in `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md`.

## When to Surface

**Trigger:** before the next plan that relies on `tools/gen_disc.py` to establish XA source coverage. Bind the resulting work to that plan; keep this a tooling correction, not a new product requirement.

Use the decoded frame count per sector, document its source, and add a negative control that rejects three sectors for the 7,000-frame source while accepting four. Preserve existing payload and output identity checks.

## Scope Estimate

Small — limited to the XA coverage calculation, its focused control, and source-backed documentation.

## Breadcrumbs

- `tools/gen_disc.py`
- `tests/fixtures/media_generator.py`
- `tests/fixtures/tests.cmake`
- `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md`
- `.planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-REVIEW.md`

## Notes

Phase 17 code review reported this as WR-01. It was triaged as a seed because it affects test/tooling coverage and does not add a Phase 17 product requirement.
