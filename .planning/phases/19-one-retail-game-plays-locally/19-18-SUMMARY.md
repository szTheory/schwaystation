---
phase: 19-one-retail-game-plays-locally
plan: "18"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-17
    provides: "FIFO-correlated GetID response and acknowledgement predicates"
provides:
  - "GetID result-FIFO queued, read and drain predicates"
affects: [19-06, cdrom, compatibility]
requirements-completed: []
coverage:
  - id: disposable-build
    description: "The warning-as-error runner builds with temporary result-FIFO instrumentation only."
    verification:
      - kind: command
        ref: "Temporary CMake configure and schwaystation-run build; final exit 0"
        status: pass
    human_judgment: false
  - id: controller-preflight
    description: "The fixed predicate parser accepts one valid line and rejects malformed, duplicate, missing and extra fields."
    verification:
      - kind: command
        ref: "Temporary controller syntax check and parser self-check; exit 0"
        status: pass
    human_judgment: false
  - id: getid-result-fifo
    description: "The normal PAL BIOS/disc session fully queues and drains the successful GetID response, without starting ReadN."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-authorized bounded local run; runner exit 0; timeout no; fixed yes/no predicates only"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner’s latest screen remains at the startup logo; gameplay has not begun."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "Interactive gameplay, input-driven gameplay change, moving picture, and game sound must be established in the same session."
  - id: compatibility-scope
    description: "The selected-title acceptance remains incomplete and broader compatibility remains unknown."
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "Plan 19-06 remains gated on same-session retail gameplay predicates"
        status: unknown
    human_judgment: true
  - id: diagnostic-privacy-cleanup
    description: "Raw session output and task-owned temporary files are absent."
    verification:
      - kind: command
        ref: "Controller emitted only fixed predicates/status; task directory absence independently verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 18: GetID Result FIFO Consumption

**The BIOS fully read the successful GetID response, but did not start ReadN.**

## Diagnostic result

The disposable warning-as-error runner build passed after the temporary runner was connected to its internal diagnostic state. The controller syntax check and parser self-test passed. One bounded normal PAL BIOS/disc run returned runner exit 0 without timeout. The controller accepted exactly one fixed predicate line and emitted only these results:

- GetID initial status queued and read: yes / yes.
- Early validation error response: no.
- Successful completion payload fully queued, read, and drained: yes / yes / yes.
- Completion error payload queued, read, and drained: no / no / no.
- ReadN: no.

This establishes that the successful GetID result-FIFO handoff completed; the missing ReadN is later in the BIOS boot path. It does not identify the next command or a production defect. No source repair was established.

The owner’s latest screenshot still shows the startup logo. Gameplay, input-driven change, moving picture, and the complete game sound predicate remain unproven; RETAIL-01 remains incomplete and COMPAT-04 unknown. Resume Plan 19-06 with the updated handoff evidence; no additional screenshot is needed.

## Build and cleanup

- The exact temporary diff was reviewed for FIFO wraparound, overflow, pop and reset alignment. A response was tagged only when fully queued; success and error consumption were kept separate.
- The first controller call stopped before emulation because its expected runner location was incorrect. It exposed no raw output and removed its temporary tree. After correcting the target path, the bounded diagnostic completed and passed controller validation.
- Child output was captured in memory and discarded except for the approved booleans and runner exit/timeout status. The task-owned source/build/controller directory was removed and its absence verified. The repository source tree was unchanged.
- No tests, hosted CI, Docker, or permanent test harness were used.
