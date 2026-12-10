---
phase: 19-one-retail-game-plays-locally
plan: "27"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-26
    provides: "Exact ReadTOC/SetLoc FIFO fences and post-SetLoc no-write boundary"
provides:
  - "Selected SetLoc status Error-bit classification correlated with the post-SetLoc no-write boundary"
affects: [19-28, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The selected SetLoc returned INT3 with the documented status Error bit clear."
  - "The exact ReadTOC and SetLoc result/interrupt fences opened; no later command-register write occurred within the bounded run."
  - "The Error bit does not explain this run's stop; no production fault or repair is established."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "Controller grammar and process-group checks, cached pin verification, syntax checks, temporary source review, fixed argv checks and offline warning-as-error runner build passed before local inputs were accessed."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Controller self-test, pin verification, syntax checks and runner-only CMake/Ninja build inventory; exit 0."
        status: pass
    human_judgment: false
  - id: setloc-status-and-gate
    description: "One bounded PAL run classified the selected SetLoc status Error bit as clear, confirmed the same-run ReadTOC and SetLoc result/ACK fences, and observed no post-SetLoc command-register write."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Validated P27 record; runner exit 0, timeout no, child group reaped, 3.700 seconds."
        status: pass
    human_judgment: false
  - id: owner-observed-gameplay
    description: "The owner-provided screen remains on the Sony logo; interactive gameplay and input-driven visual progression were not reached."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and report in this session; no commercial capture retained."
        status: fail
    human_judgment: true
    rationale: "The acceptance criteria require gameplay, input response, changing picture and audible output in one owner RetroArch session."
  - id: compatibility-scope
    description: "No compatibility ledger or public report changed; untested title and capability combinations remain unknown."
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; Plan 19-07 remains gated."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "Only fixed enums/booleans and sanitized runner status were retained. The temporary boundary consumed the previously authorized local inputs; no asset values, paths, filenames, bytes, hashes, raw output, traces or captures were retained."
    verification:
      - kind: other
        ref: "runner_exit=0 timeout=no child_reaped=yes; exact temporary task root removed and absence verified. No CI, RetroArch, capture or Docker run."
        status: pass
    human_judgment: false
duration: "3.700s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 27: SetLoc Status Error Bit

**The selected SetLoc completed with the documented Error bit clear, but no later command write occurred within the bounded run.**

## Result

The one PAL full-boot attempt produced this validated record:

- SetLoc response: `INT3`
- SetLoc status Error bit: `no`
- SetLoc result/interrupt gate: `open`
- First later command-register write: `None`
- Command/interrupt pending at the write gate: both `no`
- Runner exit 0; timeout no; child group reaped yes; duration 3.700 seconds.

The exact terminal ReadTOC result drain and matching INT2 acknowledgement opened the selection fence. The selected SetLoc response was drained and its matching FIFO interrupt acknowledged. The documented Error bit was clear, which rules out only this one status condition as an explanation. No later bank-0 command-register write was observed before the 1,200-frame cap, so there was no write rejected by the admission gate in this run. This does not establish what the BIOS CPU was doing or identify an emulator defect.

The owner-provided screen still shows the Sony logo with no gameplay. RETAIL-01 remains failed/incomplete and COMPAT-04 remains unknown. Plan 19-06 stays halted and Plan 19-07 stays gated.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Controller allowlist, contradiction, unrelated-output suppression, and timeout/kill/reap self-tests: pass.
- Cached pinned libchdr verification, Python/shell syntax, temporary source-diff review, fixed argv checks, and runner-only CMake/Ninja inventory: pass.
- Final offline runner build passed with CHD enabled and warnings-as-errors; tests, libretro, and the CHD tool were disabled. No dependency download occurred.
- Exactly one PAL full-boot runner attempt was made with a 1,200-frame cap and 27-second runner limit. It exited 0 in 3.700 seconds; the process group was reaped.
- No repository source changes, authored tests, hosted CI, RetroArch, capture, or Docker run occurred.

## Privacy and cleanup

The BIOS/disc values were consumed only by the temporary library boundary and exposed to the runner as task-local symlinks. Raw streams, commercial paths and filenames, bytes, hashes, captures, traces and audio were not retained. The exact temporary task root was removed and its absence verified. No commit was made.
