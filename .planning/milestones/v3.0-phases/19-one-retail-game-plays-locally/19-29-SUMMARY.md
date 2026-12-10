---
phase: 19-one-retail-game-plays-locally
plan: "29"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-28
    provides: "The fixed SetLoc CPU IRQ/RFE predicate contract"
provides:
  - "One valid PAL SetLoc CPU interrupt and RFE observation through the corrected CHD input boundary"
affects: [19-30, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The selected SetLoc returned INT3 with its documented Error bit clear; exact result and CD-ROM interrupt acknowledgement gates opened."
  - "The selected tagged INT3 was at the FIFO head during a CPU hardware interrupt entry with the live CD-ROM I_STAT, system I_MASK, CPU SR source mask, and aggregate pending gates set; RFE followed. Other sources may also have been pending."
  - "No post-SetLoc command-register write occurred within the 1,200-frame cap; this does not establish a source defect."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "Strict record/controller checks, timeout/reap self-test, cached pin verification, syntax checks, offline warning-as-error runner build, and synthetic CHD suffix-routing positive/negative checks passed before owner input access."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "controller_self_test=pass; pin=pass; configure/build=pass; disc_routing=pass; offline_fallback=disabled."
        status: pass
    human_judgment: false
  - id: setloc-interrupt-handoff
    description: "The selected SetLoc response and matching result/IRQ acknowledgement gates opened. The tagged INT3 remained the FIFO head at a CPU interrupt entry with the live CD-ROM I_STAT, system I_MASK, CPU SR source mask, and aggregate CPU-pending gates set; an RFE followed. The first later CD-ROM command write remained absent."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Validated fixed P28 record; runner exit 0, timeout no, child reaped yes, duration 3.601 seconds."
        status: pass
    human_judgment: false
  - id: owner-observed-gameplay
    description: "The owner screenshot still shows the Sony logo; interactive gameplay has not been reached."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and report in this session; no commercial capture retained."
        status: fail
    human_judgment: true
    rationale: "Acceptance requires interactive gameplay, input response, changing picture, and audible output in the owner's RetroArch session."
  - id: compatibility-scope
    description: "No compatibility ledger or public report changed; untested title and capability combinations remain unknown."
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; Plan 19-07 remains gated."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "Only the fixed predicate record and safe process status were retained. The temporary boundary used the previously authorized local inputs and removed its exact scratch tree."
    verification:
      - kind: other
        ref: "runner_exit=0 timeout=no child_reaped=yes; scratch=absent."
        status: pass
    human_judgment: false
duration: "3.601s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 29: SetLoc CPU Interrupt Handoff

**The SetLoc interrupt reached the CPU, returned through RFE, and was acknowledged, but the BIOS issued no later CD-ROM command within the bounded run.**

## Result

The single PAL full-boot runner attempt produced a validated record:

- SetLoc response: `INT3`; documented status Error bit: `no`.
- Exact result and CD-ROM FIFO acknowledgement gate: `open`.
- INT3 head snapshots: HINTMSK, CD-ROM I_STAT, system I_MASK, CPU SR source mask, and aggregate CPU pending were all `yes`.
- A CPU hardware interrupt entry occurred while the selected INT3 remained at the tagged FIFO head and the live source gates were set; an RFE followed.
- First later command-register write: `None`; no write was attempted or rejected within the 1,200-frame cap.

Other interrupt sources may also have been pending at the CPU entry; the result does not claim that SetLoc was the sole cause. The handoff and RFE were observed, but the BIOS did not issue a later CD-ROM command in this run. This narrows the stall beyond a missing SetLoc interrupt or RFE; it does not establish a production defect or its cause.

The owner screenshot still shows the Sony logo. RETAIL-01 remains failed/incomplete, COMPAT-04 remains unknown, Plan 19-06 stays halted, and Plan 19-07 stays gated. The next bounded diagnostic checks whether the BIOS clears the CD-ROM I_STAT source after this entry and whether the same tagged source causes a second CPU entry. This is the final planned micro-probe unless it identifies a concrete, testable source issue.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Controller strict grammar, contradictions, noisy-output suppression, fixed argv, and timeout/reap self-tests: pass.
- Cached libchdr pin verification: pass; CMake download fallback disabled.
- Offline CHD runner build with warnings-as-errors: pass; tests, libretro, and CHD tool disabled.
- Synthetic route check: the `.chd` link reached CHD header validation; the extensionless link failed the expected-format gate.
- Exactly one PAL full-boot runner attempt was made with a 1,200-frame cap. It exited 0 in 3.601 seconds, did not time out, and its process group was reaped.
- No repository source change, repository tests, hosted CI, RetroArch session, capture, Docker resource, stage, or commit occurred.

## Privacy and cleanup

The local boundary consumed only the previously authorized BIOS/disc inputs through task-local links whose names preserve their required extensions. Raw streams, private paths/names, commercial bytes, hashes, captures, audio, and traces were not retained. The exact task tree was removed and its absence verified.
