---
phase: 19-one-retail-game-plays-locally
plan: "24"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-23
    provides: "ReadTOC completion, polling/ACK state, and first post-ReadTOC command"
provides:
  - "FIFO-correlated SetLoc response/drain/ACK and bounded ReadN/sector predicates for one local PAL boot"
affects: [19-25, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The BIOS drains and acknowledges the SetLoc INT3 response; no ReadN or sector callback occurs within the bounded run."
  - "Do not infer a fault in sector delivery when the guest never issues ReadN."
requirements-completed: []
coverage:
  - id: probe-preflight
    description: "Strict record parsing, malformed-input and duplicate-record rejection, enum/boolean coverage, timeout/reap self-test, shell syntax, and the cached libchdr pin check passed. The runner-only perf workflow passed with CHD enabled, tests disabled, and warnings-as-errors."
    requirement: RETAIL-01
    verification:
      - kind: other
        ref: "Controller self-test, pin verifier, sh -n, and final cmake --workflow --preset perf; exit 0. The first compile attempt found a missing temporary runner include; it was corrected before the successful workflow."
        status: pass
    human_judgment: false
  - id: ordered-cdrom-handoff
    description: "The first command after ReadTOC result drain was Nop. SetLoc was observed with INT3; its exact result slot was drained and matching CD-ROM FIFO interrupt acknowledged. ReadN and the first sector callback were not observed by the frame cap."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "One PAL full-boot runner pass capped at 1,200 frames; runner exit 0, timeout no, process reaped. Sanitized record only."
        status: pass
    human_judgment: false
  - id: retail-gameplay
    description: "The owner screenshot and same-session report still show the title at the Sony logo without gameplay progression."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner screenshot and same-session report dated 2026-12-05; capture not retained."
        status: fail
    human_judgment: true
    rationale: "Interactive gameplay and input-driven picture progression remain a same-session owner observation."
  - id: compatibility-scope
    description: "No retail compatibility row or generated report was changed; broader compatibility remains unmeasured."
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; this probe does not reach ReadN or gameplay."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "Runner output was captured in memory and reduced to fixed enums and booleans. Task source, local asset links, build log, and temporary scripts were removed; no RetroArch session, capture, Docker resource, or process remains."
    verification:
      - kind: other
        ref: "Runner reported child_reaped=yes; exact task scratch and obsolete planning scratch absence verified."
        status: pass
    human_judgment: false
duration: 24min
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 24: SetLoc-to-ReadN Handoff Diagnostic

**The BIOS acknowledges SetLoc successfully, but does not issue ReadN within the bounded PAL run.**

## Result

The one-pass runner diagnostic produced this sanitized record:

- First command after the ReadTOC result drain: Nop.
- SetLoc: observed; response INT3; result fully drained; matching CD-ROM FIFO interrupt acknowledged.
- ReadN: not observed; no response, drain, or ACK.
- First sector callback: not observed; retry: no.
- Runner: exit 0; timeout no; child reaped.

The SetLoc response and acknowledgement are present, so this run localizes the first unobserved handoff after SetLoc and before ReadN. It does not establish the first command after SetLoc, and it does not test sector delivery or retry behavior. Plan 19-15 continues to provide the authored OpenBIOS protocol regression; no production fix is justified from this diagnostic alone.

The owner's screenshot and same-session report still show the Sony logo without interactive gameplay. RETAIL-01 remains failed/incomplete and COMPAT-04 remains unknown. No new RetroArch session or image/audio capture was made.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Controller self-test, including allowed enums/booleans, malformed/missing/duplicate/extra/repeated-record rejection, and child timeout/reap: exit 0.
- Cached libchdr pin verification, Python syntax, shell syntax, runner-only CHD/Werror configuration check: exit 0.
- cmake --workflow --preset perf: final exit 0, CHD enabled, tests disabled, warnings-as-errors enabled; no dependency download.
- One local PAL full-boot probe with a 1,200-frame cap: exit 0, timeout no, child reaped.
- Hosted CI, RetroArch, and Docker: not used.

The first temporary build attempt found that the runner target did not include the temporary diagnostic declaration; adding the source-relative include fixed it. The final runner-only workflow passed. A separate initial preflight assertion looked for compile commands in a no-op incremental build log; it was replaced by checking Ninja's command inventory. No retry of the asset-backed probe occurred.

## Privacy and cleanup

Only the fixed diagnostic record above is retained. It contains no BIOS or disc paths, command parameters, sector data, raw runner output, screenshot, audio, or trace. The task-local source/build, asset links, controller files, and temporary workflow log were removed, and both exact task scratch directories were verified absent. No repository production source, tests, compatibility ledger, or generated compatibility report changed.

No commit was made for Plan 19-24. The owner-observed acceptance failure remains the phase gate.
