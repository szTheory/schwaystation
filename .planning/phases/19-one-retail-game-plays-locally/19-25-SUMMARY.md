---
phase: 19-one-retail-game-plays-locally
plan: "25"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-24
    provides: "SetLoc INT3 response, result drain, and matching CD-ROM FIFO acknowledgement"
provides:
  - "One bounded local result for the first accepted command and ReadN attempt after the SetLoc response gate"
affects: [19-26, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "SetLoc completed with INT3, its result byte drained, and its matching device interrupt acknowledged."
  - "No accepted next command, ReadN attempt, or streamed sector callback was observed within 1,200 frames; no source repair is justified."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "Strict parser/process self-tests, pin verification, helper syntax checks, temporary diff review, and the offline CHD runner build passed with warnings-as-errors. The first build surfaced an instrumentation-only narrowing warning, fixed by an explicit cast before the successful build."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "controller.py --self-test, verify-pin.py, py_compile, shell syntax, preset/build inventory, and final cmake --workflow --preset perf; exit 0. No dependency download."
        status: pass
    human_judgment: false
  - id: post-setloc-handoff
    description: "The selected SetLoc returned INT3; the exact result slot was drained and matching CD-ROM FIFO interrupt acknowledged. No command was accepted afterward; no ReadN write attempt or streamed sector callback was observed by the frame cap."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "One PAL full-boot runner attempt capped at 1,200 frames; sanitized record only; runner exit 0, timeout no, child group reaped."
        status: pass
    human_judgment: false
  - id: owner-observed-gameplay
    description: "The owner-provided screen remains at the Sony logo; gameplay and input-driven visual progression were not reached."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided image in the current turn; capture not retained."
        status: fail
    human_judgment: true
    rationale: "Interactive gameplay and same-session input/display progression require owner observation."
  - id: compatibility-scope
    description: "No compatibility ledger or public report was changed; other title and capability combinations remain unmeasured."
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; Plan 19-07 remains gated."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "Only the fixed enum/boolean record and sanitized process status were retained. The local inputs were accessed only through the temporary library boundary."
    verification:
      - kind: other
        ref: "Runner reported child_reaped=yes; exact task tree and symlink existence checks confirmed scratch=absent. No CI, RetroArch, capture, or Docker run."
        status: pass
    human_judgment: false
duration: "3.594s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 25: First Command After SetLoc

**The selected SetLoc response was fully handled, but no next command was accepted within the bounded PAL run.**

## Result

The one local PAL full-boot attempt returned this validated record:

- SetLoc response: INT3; exact result drained: yes; matching CD-ROM FIFO acknowledgement: yes.
- First accepted command after that gate: none observed.
- ReadN write attempt/acceptance: no/no.
- ReadN response, result drain, FIFO acknowledgement, streamed sector callback, and retry: none/no/no/none/no.
- Runner exit: 0; timeout: no; child group reaped: yes; measured runtime: 3.594 seconds.

This narrows the furthest proven transition to after SetLoc completion but before an accepted follow-up command. It does not establish whether the BIOS wrote another command that the device rejected, or issued no command write. The next bounded probe will distinguish those two cases. No emulator fault or source repair is established.

The owner’s latest screen still shows the Sony logo. RETAIL-01 remains failed/incomplete and COMPAT-04 remains unknown. Plan 19-06 stays halted and Plan 19-07 stays gated.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Controller grammar, enum/boolean, negative-control, fixed-argv, and process-group timeout self-tests: pass.
- Cached libchdr pin verification, Python/shell syntax, temporary source seam review, and runner-only preset checks: pass.
- The first warnings-as-errors build found an instrumentation narrowing warning. An explicit temporary cast corrected the preflight; the final offline runner build and compile-command inventory passed.
- Exactly one PAL full-boot run was made, capped at 1,200 frames and 27 seconds. No second run was made.
- No hosted CI, RetroArch, capture, or Docker was used. No production source, authored tests, or compatibility reporting changed.

## Privacy and cleanup

No BIOS/disc paths or filenames, asset hashes, command parameters, sector bytes, raw runner output, trace, or image/audio capture were retained. The child group exited and was reaped. The exact temporary task directory, links, source copy, build, helpers, and logs were removed and verified absent. No commit was made.
