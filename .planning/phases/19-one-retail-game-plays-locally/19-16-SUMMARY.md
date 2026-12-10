---
phase: 19-one-retail-game-plays-locally
plan: "16"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-15
    provides: "Authored OpenBIOS ReadTOC-to-DMA result and negative control"
provides:
  - "Sanitized PAL BIOS/disc boot-progress predicates"
affects: [19-06, cdrom, compatibility]
requirements-completed: []
coverage:
  - id: diagnostic-build
    description: "The disposable runner builds with run-local yes/no instrumentation only."
    verification:
      - kind: command
        ref: "Temporary CMake configure and schwaystation-run build; exit 0"
        status: pass
    human_judgment: false
  - id: cdrom-progress-predicates
    description: "A bounded normal PAL BIOS/disc run emits only the reviewed command, interrupt-class, and seek/stream sector predicates."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-authorized local BIOS/disc session; runner exit 0; timeout no; only named yes/no predicates retained"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner screenshot remains at the Sony startup logo; gameplay has not begun."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner screenshot and same-session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "Gameplay, input response, picture progression, and sound must all be observed in the same retail session."
  - id: compatibility-scope
    description: "The one-title compatibility predicates remain incomplete and broader compatibility is unknown."
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "Plan 19-06 remains gated on successful same-session gameplay"
        status: unknown
    human_judgment: true
  - id: diagnostic-privacy-cleanup
    description: "No raw session output or temporary source/build files remain."
    verification:
      - kind: command
        ref: "Runner output filtered in memory to approved predicates; task directory absence verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 16: BIOS Disc Progress Predicates

**The bounded runner sees ReadTOC and GetID activity but no ReadN or seek/stream sector activity; the retail boot still does not reach gameplay.**

## Diagnostic result

The normal PAL BIOS/disc runner exited successfully within its timeout. The disposable source build had only run-local boolean flags. It used no trace, TTY, hash, screenshot, audio capture, injected input, save, or patch path. Only the approved predicate outcomes and runner status were retained.

- Command presence: ReadTOC=yes, GetID=yes, ReadN=no, SetLoc=yes, GetTN=no, GetTD=no, Seek=no, Other=yes, Invalid=no.
- Queued interrupt classes: INT1=no, INT2=yes, INT3=yes, INT4=no, INT5=no.
- Seek/stream sector callback predicates: success=no, failure=no, retry/fail=no.

This places observed activity after ReadTOC/GetID command issue and before a ReadN or seek/stream sector path. The flags are presence-only: they do not correlate an interrupt to a command or establish event order. The sector flags cover seek/stream delivery, not GetID's separate region-metadata lookup, so `SectorCallbackSuccess=no` does not mean that no callback occurred anywhere in the GetID path. The diagnostic does not prove whether the BIOS consumed a GetID success response, and it does not identify a production defect.

The owner’s same-session screenshot still shows the Sony logo. Interactive gameplay, input-driven change, moving picture, and the complete game sound sequence remain unproven; RETAIL-01 remains incomplete and COMPAT-04 unknown. The next useful diagnostic is a narrowly scoped GetID result/acknowledgement predicate, which can distinguish a rejected result from a successful result the BIOS does not consume. Do not make a source repair without an authored-input regression and reviewed plan.

## Build and cleanup

- The disposable CMake configure and warning-clean `schwaystation-run` build passed. The first instrumented build exposed an invalid write from a const-qualified metadata helper; that helper was excluded, and the final flags cover the mutable seek/stream paths only.
- The local session completed with runner exit 0 and no timeout. All child output was held in memory and discarded except the reviewed yes/no predicate line and exit status.
- The task-owned source/build directory was removed and its absence verified. The repository source tree remained unchanged. No Docker or hosted CI was used.
- Independent plan review passed. No permanent source change or compatibility claim was made.
