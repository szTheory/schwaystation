---
phase: 19-one-retail-game-plays-locally
plan: "20"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-19
    provides: "GetID completion interrupt and RFE handoff predicates"
provides:
  - "Exact public name for the first CD-ROM command after GetID return"
affects: [19-21, 19-06, cdrom]
requirements-completed: []
coverage:
  - id: runner-build-and-parser
    description: "The temporary warning-as-error runner built and the strict parser self-test passed."
    requirement: RETAIL-01
    verification:
      - kind: command
        ref: "Temporary runner build and parser self-test; exit 0"
        status: pass
    human_judgment: false
  - id: post-getid-command
    description: "After the successful GetID result drained and its matched CPU IRQ returned through RFE, the first following command was ReadTOC."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "One bounded normal PAL run, 1,200-frame cap; fixed fields only; runner exit 0, timeout no"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner-provided screen remains at the Sony logo with no gameplay."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screen and session report, 2026-12-06; no image retained"
        status: fail
    human_judgment: true
    rationale: "A named BIOS command is diagnostic evidence only; gameplay remains unproven."
  - id: privacy-and-cleanup
    description: "No raw runner output, asset details, or task-owned temporary files remain."
    verification:
      - kind: command
        ref: "Controller emitted fixed fields only; exact temporary directory absence verified"
        status: pass
    human_judgment: false
completed: 2026-12-06
status: complete
---

# Phase 19 Plan 20: Identify the Post-GetID Command

A bounded PAL BIOS/disc run confirmed the first CD-ROM command after the successful GetID result was drained, the matching CPU interrupt was entered, and RFE returned is `ReadTOC`.

The temporary warning-as-error runner and strict output parser built and passed preflight. The one 1,200-frame run exited 0 without timeout. Its only retained evidence was:

- GetID success queued and drained: yes
- Matched GetID completion interrupt entered: yes
- RFE returned from that interrupt: yes
- First command after GetID return: `ReadTOC`
- Runner exit: 0; timeout: no

This identifies the first post-GetID command only. It does not establish that ReadTOC completion reached the BIOS, that the BIOS issued a later command, or that the game reached gameplay. The owner's screen remains at the Sony logo; RETAIL-01 is incomplete and COMPAT-04 unknown.

The temporary source/build/controller directory was removed and its absence verified. No commercial bytes, paths, captures, or raw process output were retained. No production source, hosted CI, Docker resource, or permanent harness was changed.
