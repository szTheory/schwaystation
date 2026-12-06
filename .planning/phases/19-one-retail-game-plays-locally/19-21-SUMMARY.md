---
phase: 19-one-retail-game-plays-locally
plan: "21"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-20
    provides: "First post-GetID command classification"
provides:
  - "ReadTOC completion result queue/drain and tagged CPU interrupt/RFE handoff predicates"
affects: [19-22, 19-06, cdrom]
requirements-completed: []
coverage:
  - id: temporary-runner
    description: "The disposable warning-as-error runner and strict fixed-record parser built and passed preflight."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "Temporary CHD-enabled runner build and parser self-test; exit 0"
        status: pass
    human_judgment: false
  - id: readtoc-completion-handoff
    description: "The ReadTOC completion response was queued and drained, but no matching CPU IRQ entry or RFE was observed within the bounded run."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "One normal PAL BIOS/disc run, 1,200-frame cap; fixed predicates only; runner exit 0, timeout no"
        status: partial
    human_judgment: false
  - id: retail-gameplay
    description: "The owner-provided screen remains at the Sony logo with no gameplay."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screen and session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "ReadTOC response drain does not establish a playable title."
  - id: privacy-and-cleanup
    description: "No raw runner output, commercial bytes, or task-owned temporary files remain."
    verification:
      - kind: command
        ref: "Controller returned fixed predicates only; exact temporary directory absence verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 21: Trace ReadTOC Completion Handoff

The disposable warning-as-error runner built, and its strict parser self-test passed. One normal PAL run capped at 1,200 frames exited 0 without timeout. The fixed result was:

- GetID success queued/drained, matching CPU IRQ entry, and RFE: yes
- First post-GetID command: `ReadTOC`
- ReadTOC completion INT2 response queued/drained: yes
- Matching ReadTOC CPU IRQ entry and RFE: no
- First command after a ReadTOC RFE: `None`
- Runner exit: 0; timeout: no

This localizes the observed progress to the ReadTOC completion response being produced and consumed. It does not establish whether controller masks, the CPU interrupt mask, polling, or another handoff detail prevented the matching CPU IRQ entry. No source defect is established. The next bounded diagnostic records the controller/I_STAT/I_MASK/CPU-pending state and whether the completion interrupt was acknowledged.

The first temporary compile exposed only an internal-header include-path issue in the diagnostic runner; correcting that path produced a successful warning-as-error build. The temporary source/build/controller directory was removed and its absence verified. No production changes, captures, commercial bytes, raw logs, hosted CI, or Docker resources were retained. RETAIL-01 remains incomplete and COMPAT-04 unknown.
