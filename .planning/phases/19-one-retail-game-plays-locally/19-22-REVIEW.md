# Plan 19-22 Independent Review

## BLOCK

The runner and controller self-tests passed, but the plan did not provide usable ReadTOC predicates.

- The I_STAT ACK marker depended on an already matched CPU IRQ context. It therefore missed an I_STAT clear that happened before CPU entry, the exact case needed to explain the absent IRQ/RFE. Carry a one-shot tag on IRQ bit 2 from the tagged ReadTOC completion through the I_STAT write, independent of CD-ROM FIFO acknowledgement; correlate CPU entry/RFE only while that latch remains pending.
- The temporary `cmake -P` driver read asset-path environment values without establishing the approved local-preset driver boundary in ASSET_POLICY.md §4.
- The controller parsed stdout only, while the driver used CMake's default message stream. The one run completed, but the controller returned `predicate_record=missing`; no predicates were retained. Per the one-run limit, this plan did not repeat the session.
- The plan's self-test should precede configure/build, and cleanup should be an explicit failing postcondition.

Plan 19-23 is the follow-up candidate pending independent review. It uses the existing local `library` preset, makes the temporary CMakeLists configure driver the only asset-environment reader, uses `message(STATUS ...)` for sanitized fields, fixes latch attribution, runs one new bounded pass, and asserts cleanup.
