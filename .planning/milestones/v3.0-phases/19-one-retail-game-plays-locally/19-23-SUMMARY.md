---
phase: 19-one-retail-game-plays-locally
plan: "23"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-22
    provides: "A bounded ReadTOC probe whose output adapter failed to retain the fixed predicate record"
provides:
  - "Sanitized ReadTOC completion, interrupt-mask, latch, acknowledgement, and next-command predicates"
affects: [19-24, 19-06, cdrom, compatibility]
actuals:
  tokens: 8000
  tasks: 2
  commits: 0
tech-stack:
  added: []
  patterns:
    - "Keep asset-specific path handling in a temporary copy of the documented local library boundary; emit fixed predicates only."
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-23-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-23-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-23-SUMMARY.md
  modified:
    - .planning/ROADMAP.md
    - .planning/STATE.md
    - .planning/phases/19-one-retail-game-plays-locally/19-06-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-07-PLAN.md
key-decisions:
  - "The disabled CD-ROM INT2 mask explains the missing IRQ edge; this is not evidence of a device or CPU IRQ defect."
  - "Do not change production code or compatibility claims from this diagnostic alone."
requirements-completed: []
coverage:
  - id: runner-preflight
    description: "The strict controller checks, dependency pin, shell syntax, and runner-only warnings-as-errors build passed before the single local pass."
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: "Controller self-test, cached libchdr pin check, shell/Python syntax checks, and cmake --workflow --preset perf; all exit 0"
        status: pass
    human_judgment: false
  - id: readtoc-handoff
    description: "ReadTOC INT2 was queued and drained; the INT2 mask was off, so no I_STAT edge, tagged latch, CPU IRQ, or RFE followed; the CD-ROM FIFO was acknowledged and the next command was Nop."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "One PAL full-boot runner pass capped at 1,200 frames; exit 0, timeout false; only fixed predicates retained"
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner-provided same-session screen remains at the Sony logo and does not reach interactive gameplay."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and same-session report, 2026-12-05; image not retained"
        status: fail
    human_judgment: true
    rationale: "Gameplay progression and its input/picture predicates require actual observation of the retail session."
  - id: compatibility-scope
    description: "No retail compatibility row or generated documentation was changed; untested combinations remain unknown."
    verification:
      - kind: other
        ref: "Compatibility ledger and generated documentation unchanged by Plan 19-23"
        status: pass
    human_judgment: false
  - id: privacy-cleanup
    description: "The disposable runner tree and bootstrap scratch were removed; child processes were reaped; no raw runner output, capture, or commercial file detail was retained."
    verification:
      - kind: other
        ref: "Temporary-run wrapper reported child reaped and cleanup success; exact temporary directories absent"
        status: pass
    human_judgment: false
duration: 72min
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 23: ReadTOC IRQ-Latch Diagnostic

**The bounded pass confirmed that the BIOS consumes the ReadTOC completion by polling with its CD-ROM IRQ mask disabled; it does not identify the boot stall's cause.**

## Result

The parser/controller self-test, cached dependency pin check, shell and Python syntax checks, and runner-only `perf` workflow passed before the local pass. The disposable runner built with CHD enabled and warnings treated as errors. One PAL full-boot run used a 1,200-frame cap, exited 0, and did not time out. Its sanitized result was:

- ReadTOC INT2 response queued and drained: yes.
- CD-ROM INT2 mask enabled: no; I_STAT was clear before the response, and the response raised no I_STAT edge or tagged pending latch.
- CD-ROM result FIFO ACK: yes; I_STAT ACK: no.
- CPU interrupt mask/pending state, IRQ entry, and matching RFE: no.
- First command after the response drain: `Nop`.

The disabled mask explains why no interrupt was raised. The response was still consumed and acknowledged, so this is consistent with polling and is not a localized emulator fault. Plan 19-16 separately saw SetLoc but no ReadN or sector callback; the next useful signal is the ordered SetLoc/ReadN handoff and first sector result. No source or compatibility change is justified yet.

The owner-provided screenshot and same-session report still show the title stopped at the Sony logo, without gameplay or input-driven progression. RETAIL-01 remains incomplete and COMPAT-04 remains unknown. The screenshot was used ephemerally and not retained; no new capture or RetroArch launch was needed.

## Task Commits

No commits were made, as Plan 19-23 explicitly required no staging or commit.

## Execution

- Runtime/model: Codex / GPT-6 (exact deployed root model ID unavailable); independent plan review used gpt-6-luna/xhigh.
- `python3 <task-temp>/controller.py --self-test`, cached pin verification, shell syntax, Python helper syntax, and the runner-only preset assertions: exit 0.
- `cmake --workflow --preset perf` with CHD and warnings-as-errors: exit 0; no dependency download.
- `python3 <task-temp>/run-library-diagnostic.py` (single PAL full-boot pass, 1,200-frame cap): exit 0; timeout false; process reaped.
- Task-tree absence check: exit 0. Hosted URL: none; hosted CI was not run.

## Build and cleanup

The local runner-only warning-as-error build and the single bounded run exited successfully. The temporary wrapper reported the child reaped and its cleanup successful. Both exact task scratch directories are absent. No production source, test harness, compatibility ledger, capture, raw runner output, hosted CI, or Docker resource was changed or retained.

## Next step

Run the reviewed Plan 19-24 command-order probe before reconsidering the retail acceptance plan. Keep the result limited to sanitized stage predicates; do not infer a fault from the disabled IRQ mask.
