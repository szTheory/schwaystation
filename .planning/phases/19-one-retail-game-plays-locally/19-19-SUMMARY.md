---
phase: 19-one-retail-game-plays-locally
plan: "19"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-18
    provides: "Successful GetID payload queued/read/drained baseline"
provides:
  - "GetID completion IRQ entry, RFE return, and post-return command-presence predicates"
affects: [19-06, cdrom, compatibility]
requirements-completed: []
coverage:
  - id: disposable-build
    description: "The warning-as-error temporary runner builds with the local CD-ROM dependency cache."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "Temporary runner configure/build; exit 0"
        status: pass
    human_judgment: false
  - id: predicate-parser
    description: "The controller accepts one exact diagnostic record and rejects invalid, missing, duplicate, or extra fields."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "Controller valid/malformed parser self-test; exit 0"
        status: pass
    human_judgment: false
  - id: getid-completion-handoff
    description: "A fully queued/drained GetID completion reaches CPU interrupt entry with its tagged FIFO entry pending, then returns through RFE; the first CD-ROM command after return is classified as Other."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "One bounded normal PAL run, 9,000-frame cap; fixed predicates only; runner exit 0, timeout no"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The title still does not reach gameplay or move beyond the observed Sony logo."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screen and session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "Gameplay, input-driven change, moving picture, and audible game output remain unproven."
  - id: privacy-and-cleanup
    description: "No raw runner output, asset details, or temporary probe artifacts remain."
    verification:
      - kind: command
        ref: "Controller emitted only the reviewed flags/enum and process status; exact temporary directory absence verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 19: GetID Completion Interrupt Handoff

The BIOS consumes the successful GetID payload, enters the matching CD-ROM CPU interrupt, returns through RFE, and starts another CD-ROM command. The first command after return is not ReadN or ReadS; this probe retained only the `Other` category.

## Diagnostic result

The warning-as-error `schwaystation-run` target built from a temporary source snapshot using the already verified local libchdr cache. The parser self-test accepted a valid record and rejected malformed, missing, duplicate, extra, and repeated records.

One normal PAL BIOS/disc run reached the 9,000-frame cap, exited 0, and did not time out. Sanitized predicates were:

- `GetIDSuccessQueued=yes`
- `GetIDSuccessDrained=yes`
- `GetIDCompletionCpuIrqEntry=yes`
- `RfeAfterGetIDCompletionCpuIrq=yes`
- `FirstPostGetIDCommand=Other`

The CPU therefore handled and returned from the tagged GetID completion interrupt. A later CD-ROM command began after that return, so the observed stop is beyond the GetID interrupt handler. The exact command name and command arguments were not retained. Plan 19-18 separately observed `ReadN=no`; this probe does not claim the later command stream or gameplay.

The owner's latest screen remains at the Sony logo, with no gameplay. RETAIL-01 is incomplete and COMPAT-04 remains unknown. A short follow-up will classify the first post-return command among a small public command-name enum; no production fault has been localized.

## Build and cleanup

- Reviewed the temporary FIFO-slot markers for wraparound, overflow, pop, ACK, and reset handling. The CPU marker required both the tagged GetID completion at the interrupt FIFO head and the CD-ROM I_STAT source bit. RFE tracking was one-shot and was cleared on any intervening CPU exception entry.
- Runner stdout/stderr and the local asset arguments were not printed or retained. Only the fixed predicates, `Other` category, exit status, and timeout status were returned.
- The task-owned source/build/controller directory was removed and its absence verified. No task-owned process remained. No production source, permanent harness, Docker resource, hosted CI run, or screenshot was created.
