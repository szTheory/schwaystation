---
id: SEED-261209-deferred-int1-status
status: dormant
planted: 2026-12-09
planted_during: Phase 19 review (Plan 19-07)
trigger_when: the next phase that touches CD-ROM interrupt state or the state format
scope: small
audit_acknowledged:
  milestone: v3.0
  at: 2026-12-10
  status: dormant
---

# SEED-261209: Sample a deferred INT1 status byte at delivery

## Why This Matters

A data-read INT1 that waits behind an already queued interrupt currently writes its drive-status byte when the guest
acknowledges it. A command executed in between (Pause or Stop clearing Read) therefore changes what the report says.
Games wait for Read to rise, not Seek to fall, so the deferred report can disagree with the delivery-time drive
state. The Phase 19 review found this; the phase kept the acknowledgement-time sample because the hardware-correct
fix needs a state field.

## What Is Known

- The result FIFO must not show the deferred byte before the interrupt is raised: a control test that reads the
  FIFO between delivery and acknowledgement saw the early byte and lost alignment. Pushing the byte at delivery is
  therefore wrong.
- The fix is to capture the status at delivery in its own `uint32_t sector_int1_status` field, serialize it in
  `src/cdrom_state.c`, and push it when the interrupt is raised.
- That changes the serialized layout, so `SCHWAY__STATE_FORMAT` must move from 21 to 22 and `tests/core/test_state.c`
  must expect the new value. Any pinned state digest needs the same recorded update.

## What This Does Not Establish

No retail title in the current set has been observed failing on this path; it is a fidelity gap, not a reproduced
game bug. Do not bump the state format without the serializer and the version test in the same change.

## First Step

Add the field and serializer with the format bump, then extend `cdrom.data_read_int1_only` to clear Read between
delivery and acknowledgement and require the delivered status.
