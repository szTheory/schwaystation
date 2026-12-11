# Phase 19: ReadTOC Repair Research

**Researched:** 2026-12-05
**Domain:** PS1 CD-ROM command model
**Confidence:** MEDIUM

## Summary

psx-spx defines ReadTOC (`1Eh`) as a no-parameter command returning status through INT3 followed by INT2. It rereads the current session's TOC, returns no TOC payload, is supported from firmware vC1 onward (not vC0), and completes after roughly one second. The command-response overview labels the first status response as late and says its initialization timing is similar to Init. [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=146] [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=172] [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=173]

The current command dispatcher has no ReadTOC case: it handles GetID and Reset, then sends unmatched commands to `command_invalid`. [VERIFIED: src/cdrom.c:1027-1040] Exact source excerpt: `case 0x1Au: begin_getid(inst, now); return;`, `case 0x1Cu: begin_reset(inst); return;`, `default:`, `command_invalid(inst);`. The existing event model already supports a delayed second response: `cd->command_pending = 2u;`, `cd->command_event = 1u;`, `cd->command_deadline = deadline_after(now, delay);` [VERIFIED: src/cdrom.c:167-171].

**Recommendation:** add one ReadTOC handler in `src/cdrom.c`, preserve the current invalid-command path for vC0, and model supported firmware as status-only INT3 then delayed INT2. Keep the change inside the existing CD-ROM model and add one owned `cdrom.readtoc` regression.

## Smallest Regression Seam

The existing owned test binary is `schwaystation-test-cdrom`; its `command` case calls `test_command()` and `test_command_matrix()`. [VERIFIED: tests/cdrom/model.c:1245-1247] The CMake registration is `schway_add_test(NAME cdrom.command` with `COMMAND schwaystation-test-cdrom command`. [VERIFIED: tests/cdrom/tests.cmake:26-30]

Add a `cdrom.readtoc` CTest selector and a matching model-test dispatch to that same binary. Use the existing authored TOC fixture. Assert zero parameters, the status-only INT3, no INT2 before the selected completion deadline, INT2 with status at completion, and vC0 retaining its unsupported response. For supported firmware, assert that ReadTOC does not request sector data. psx-spx says the operation returns only status and actual TOC values are obtained with GetTN/GetTD; treating the already host-supplied current-session TOC as the result of this refresh is the smallest implementation inference for the current model. [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=146]

The firmware discriminator is already represented in instance state as `uint32_t cd_firmware; /* vC0..vC3 represented as 0..3 */`, and the existing Test 22h path checks `if (inst->cd_firmware == 0u) {` before its unsupported response. [VERIFIED: src/internal.h:145] [VERIFIED: src/cdrom.c:947-951] Use that profile boundary for ReadTOC; do not add a new profile field.

## Timing and Implementation Boundary

The response table says `INT3(late-stat), INT2(stat)` and recommends waiting for the second response before issuing another command. [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=172] Its timing section says ReadTOC initialization is similar to Init; the repository's Init path already returns INT3 and schedules its second status response. [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=173] [VERIFIED: src/cdrom.c:719-740] `complete_second_response` already has a default status-INT2 completion path. [VERIFIED: src/cdrom.c:460-463]

**Deterministic timing choice:** psx-spx gives an approximate one-second completion, not an exact cycle count. [CITED: https://psx-spx.consoledev.net/psx-spx.pdf#page=146] The project states, “One CPU tick is one 33.8688 MHz CPU cycle.” [VERIFIED: docs/hardware/cdrom.md:93] Representing the approximation as exactly 33,868,800 CPU cycles is a model choice rather than measured hardware precision. [ASSUMED] The test should pin the chosen deadline and prove there is no early INT2; it should not describe that exact delay as a hardware fact.

**Planned check (not run during this research):** build `schwaystation-test-cdrom`, run CTest selector `^cdrom[.]readtoc$`, then run `cmake --workflow --preset ci` for the behavior change.

## Assumptions Log

| # | Claim | Risk if Wrong |
|---|---|---|
| A1 | Model “about one second” as exactly 33,868,800 CPU cycles. | The delay may differ from the chosen fixed model value on hardware; the documented response remains approximate. |
| A2 | The existing host TOC snapshot is sufficient for ReadTOC's current-session refresh. | A future multisession/session-switch model may require an explicit TOC reload operation. |
