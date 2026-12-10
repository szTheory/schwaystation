---
phase: 19-one-retail-game-plays-locally
plan: "17"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-16
    provides: "Sanitized BIOS-disc progress predicates"
provides:
  - "FIFO-correlated GetID response and acknowledgement predicates"
affects: [19-06, cdrom, compatibility]
requirements-completed: []
coverage:
  - id: disposable-build
    description: "The run-local GetID instrumented runner builds without modifying production source."
    verification:
      - kind: command
        ref: "Temporary warning-as-error CMake configure and schwaystation-run build; exit 0"
        status: pass
    human_judgment: false
  - id: getid-response-ack-predicates
    description: "The bounded BIOS-disc session observes and acknowledges both GetID response stages without error predicates."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-authorized local run; runner exit 0; timeout no; named yes/no predicates only"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner’s latest screen remains at the Sony startup logo and does not reach gameplay."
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
        ref: "Plan 19-06 remains gated on the same-session retail gameplay predicates"
        status: unknown
    human_judgment: true
  - id: diagnostic-privacy-cleanup
    description: "Raw session output and task-owned temporary files are absent."
    verification:
      - kind: command
        ref: "Controller accepted only the fixed predicate line and run status; temporary directory absence verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 17: GetID Response and Acknowledgement

**GetID’s initial and completion responses were acknowledged without an error predicate, but the BIOS still did not start ReadN.**

## Diagnostic result

The disposable runner built successfully with warning-as-error enabled. In one bounded normal PAL BIOS/disc run, the FIFO-aligned sidecar predicates were:

- GetID first INT3 response observed: yes; acknowledged: yes.
- Early validation INT5: no.
- GetID completion INT2: yes; completion INT5: no; completion response acknowledged: yes.
- ReadN observed: no.
- Runner exit: 0; timeout: no; controller validation: pass.

These results show that both GetID response stages were queued and acknowledged and that neither measured error stage occurred. They do not show whether the BIOS consumed the result bytes, why it did not start ReadN, or whether a production defect exists. No source repair was established.

The owner’s latest screenshot still shows the startup logo. Gameplay, input-driven change, moving picture, and the complete game sound predicate remain unproven; RETAIL-01 remains incomplete and COMPAT-04 unknown. The next useful question is whether the BIOS reads and drains the GetID result FIFO before the ReadN handoff.

## Build and cleanup

- The exact disposable instrumentation diff was reviewed; it used FIFO-aligned response tags and acknowledged only the tag at the current interrupt FIFO head.
- The bounded local run completed with runner exit 0 and no timeout. Child output was captured in memory and discarded except for the approved yes/no predicates and runner status.
- The task-owned directory was removed and its absence verified. The repository source tree was unchanged. No Docker or hosted CI was used.
- Independent plan review passed. No permanent source or test change was made.
