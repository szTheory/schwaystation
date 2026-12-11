---
phase: 19-one-retail-game-plays-locally
plan: "28"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-27
    provides: "Selected SetLoc status classification and post-SetLoc no-write boundary"
provides:
  - "Closed the one-run CPU IRQ probe attempt and identified an invalid temporary disc-link name"
affects: [19-29, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The Plan 19-28 runner attempt produced no validated predicate record; no CPU IRQ/RFE observation is available."
  - "The temporary disc link omitted the .chd suffix. The runner dispatches by the supplied filename before canonicalizing it, so the attempt stopped before BIOS execution."
  - "Treat this as a diagnostic-boundary failure, not an emulator finding; Plan 19-29 fixes and cheaply validates the boundary before one bounded local run."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "Controller and timeout/reap self-checks, syntax, cached pin verification, offline configuration, and a runner-only warning-as-error build passed before local input access."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Controller self-test, pin verification, Python/shell syntax, and isolated runner build; exit 0."
        status: pass
    human_judgment: false
  - id: cpu-irq-rfe-observation
    description: "The single runner attempt emitted no validated P28 record and did not reach BIOS execution because the temporary CHD link lacked its required suffix. No CPU or emulator behavior was measured."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Fixed safe result: record_invalid; runner exit 1, timeout no, child reaped yes, duration 3 ms. Static source inspection confirmed extension dispatch precedes canonicalization."
        status: fail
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
    description: "The local boundary retained no asset values, filenames, paths, bytes, hashes, raw output, traces, or captures. The runner process was reaped and task scratch was removed."
    verification:
      - kind: other
        ref: "runner_exit=1 timeout=no child_reaped=yes; exact task root absent and no attributable runner remained."
        status: pass
    human_judgment: false
duration: "0.003s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 28: SetLoc CPU Interrupt Handoff Attempt

**The bounded attempt did not reach BIOS execution. The diagnostic wrapper's temporary disc link omitted the `.chd` suffix required for format dispatch.**

## Result

The runner emitted no validated P28 record and exited 1 after 3 ms. The fixed controller result was `record_invalid`; there was no timeout, the child was reaped, and the task scratch directory was removed. No SetLoc IRQ, CPU entry, RFE, or command-write predicates were obtained.

A static check of the runner's normal disc loader identified the cause. It checks the supplied path extension before resolving the symlink. Plan 28's task-local disc link had no extension, so the CHD handler could not be selected. The attempt therefore says nothing about BIOS behavior or the emulator. The raw process output was suppressed and not retained as required by the plan.

Plan 29 corrects the temporary link name and validates extension routing with disposable files before opening the previously authorized local inputs. It will make one bounded run only after those checks pass.

The owner's screenshot still shows the Sony logo. RETAIL-01 remains failed/incomplete, COMPAT-04 remains unknown, Plan 19-06 stays halted, and Plan 19-07 stays gated.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Python/shell syntax, controller grammar and process-group self-tests: pass.
- Cached libchdr pin verification: pass; CMake download fallback disabled.
- Isolated CHD runner build with warnings-as-errors: pass; tests, libretro, and CHD tool disabled.
- Exactly one PAL runner invocation was made with the 1,200-frame cap. It exited 1 in 3 ms, produced no validated record, did not time out, and was reaped.
- No repository source change, repository tests, hosted CI, RetroArch session, capture, Docker resource, stage, or commit occurred.

## Privacy and cleanup

The local boundary accepted only the previously authorized inputs and suppressed the runner's raw streams. No asset names or paths, bytes, hashes, captures, audio, or traces were retained. The exact task tree is absent, and no attributable runner process remains.
