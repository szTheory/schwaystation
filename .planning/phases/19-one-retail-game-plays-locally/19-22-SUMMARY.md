---
phase: 19-one-retail-game-plays-locally
plan: "22"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-21
    provides: "ReadTOC completion response queued/drained, with no observed matching CPU IRQ/RFE"
provides:
  - "Bounded ReadTOC diagnostic attempt and explicit report of output-adapter failure"
affects: [19-23, 19-06, cdrom]
requirements-completed: []
coverage:
  - id: temporary-build-and-preflight
    description: "The disposable warning-as-error runner built; the fixed-record parser and timeout kill/reap self-test passed."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "Temporary CHD-enabled runner build and controller self-test; exit 0"
        status: pass
    human_judgment: false
  - id: bounded-readtoc-attempt
    description: "The one capped run returned through its CMake driver, but the controller parsed stdout only and did not receive the driver's default-channel diagnostic messages; no ReadTOC predicates were retained."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "One normal PAL BIOS/disc run with 1,200-frame cap, 27-second runner and 30-second controller limits; sanitized stdout record missing; driver exit 0, controller timeout no"
        status: partial
    human_judgment: false
  - id: retail-gameplay
    description: "The owner-provided screen and report remain at the Sony logo without interactive gameplay; input and picture do not progress, and the intro sound is slow."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screen and same-session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "The boot remains stuck before gameplay; no compatibility pass is claimed."
  - id: cleanup
    description: "The task-owned runner, build, links, and controller directory were removed after the run."
    verification:
      - kind: command
        ref: "Exact temporary directory absent; no task-owned runner or driver process remained"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 22: ReadTOC Mask and Acknowledgement Attempt

The disposable runner built with warnings treated as errors, and the controller's parser and timeout kill/reap self-test passed. One normal PAL run used a 1,200-frame cap and completed through the CMake driver within its outer deadline. The controller reported `predicate_record=missing` because it parsed stdout only; the temporary driver emitted the sanitized record with CMake's default message channel, which the controller did not parse. No raw output or predicate values were retained, and the run was not repeated.

Independent review also found the planned attribution insufficient: I_STAT acknowledgement was only recorded after a matched CPU IRQ entry, so an acknowledgement before CPU entry could not be observed. The custom `cmake -P` reader also did not establish the approved local-preset boundary. Plan 19-23 replaces this path with the existing local `library` preset and a separately tagged IRQ-controller latch. The Plan 19-22 one-run limit remains satisfied.

The owner's screen remains at the Sony logo with no gameplay, no input-driven progress, no picture progression, and slow intro audio. RETAIL-01 remains incomplete and COMPAT-04 unknown. No production source changed. The exact disposable directory was removed and verified absent; no commercial bytes, private paths, raw output, screenshots, hosted CI, or Docker resources remain.
