---
phase: 19-one-retail-game-plays-locally
plan: "26"
subsystem: diagnostics
tags: [ps1, cdrom, bios-disc, local-diagnostic]
requires:
  - phase: 19-25
    provides: "SetLoc INT3 result drain and matching CD-ROM FIFO acknowledgement"
provides:
  - "A bounded result distinguishing no post-SetLoc command write from a rejected command write"
affects: [19-27, 19-06, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The exact ReadTOC terminal result and INT2 FIFO acknowledgement opened the SetLoc selection fence."
  - "The selected SetLoc INT3 result was drained and its matching FIFO interrupt acknowledged."
  - "No later bank-0 command-register write was observed; a blocked command write was not the cause within this run."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "Controller grammar and process-group self-tests, cached pin verification, syntax checks, temporary diff review, fixed argv checks, and the offline runner-only warnings-as-errors build passed. Two instrumentation prototypes were added after the first compile; a cache type assumption in the checker was corrected using the actual CMake cache and Ninja -Werror commands."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "controller.py --self-test, verify-pin.py, py_compile, shell syntax, CMake workflow and Ninja inventory; final exit 0 with CHD on and tests/libretro/CHD tool off."
        status: pass
    human_judgment: false
  - id: post-setloc-command-write
    description: "Same-run exact FIFO gates opened for the terminal ReadTOC and selected SetLoc INT3. The first post-SetLoc bank-0 offset-1 write remained None within the 1,200-frame PAL full-boot cap; both admission blockers were false because no write was observed."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Validated P26 record; runner exit 0, timeout no, child group reaped, 3.652 seconds."
        status: pass
    human_judgment: false
  - id: owner-observed-gameplay
    description: "The owner-provided screen remains at the Sony logo; interactive gameplay and input-driven visual progression were not reached."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and report in the current session; no commercial capture retained."
        status: fail
    human_judgment: true
    rationale: "The phase's interactive gameplay and same-session input/display acceptance requires owner-visible gameplay."
  - id: compatibility-scope
    description: "No compatibility ledger or public report changed; other title and capability combinations remain unmeasured."
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; Plan 19-07 remains gated."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "Only the fixed enum/boolean predicates and sanitized runner status were retained. The temporary boundary consumed the previously authorized local inputs; no asset values, paths, names, hashes, raw output, trace, image or audio were retained."
    verification:
      - kind: other
        ref: "runner_exit=0 timeout=no child_reaped=yes; exact task root removed and both ordinary and symlink absence verified. No CI, RetroArch, capture or Docker run."
        status: pass
    human_judgment: false
duration: "3.652s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 26: Post-SetLoc Command Write

**The SetLoc response was fully handled; the BIOS made no later CD-ROM command-register write within the bounded run.**

## Result

The one PAL full-boot attempt produced this validated record:

- setloc_gate=open
- first_write=None
- accepted=no
- command_pending=no
- interrupt_pending=no
- Runner exit 0; timeout no; child group reaped yes; duration 3.652 seconds.

The open gate means this run observed the exact terminal ReadTOC result drain and matching INT2 FIFO acknowledgement, then the selected SetLoc INT3 result drain and matching FIFO acknowledgement. No bank-0 offset-1 command write followed within the 1,200-frame run cap. Since no write was observed, this does not indicate a command rejected by the existing admission branch. It also does not establish what the BIOS CPU was doing or why it issued no command.

The owner-provided screen still shows the Sony logo. RETAIL-01 remains failed/incomplete and COMPAT-04 remains unknown. Plan 19-06 stays halted and Plan 19-07 stays gated.

## Verification and execution

- Runtime/model: Codex / GPT-6; exact deployed root model ID unavailable.
- Controller allowlist, contradiction, unrelated-output suppression, and timeout/kill/reap self-tests: pass.
- Cached pinned libchdr verification, Python/shell syntax, temporary source-diff review, fixed argv checks, and runner-only CMake/Ninja inventory: pass.
- Final offline runner build passed with CHD enabled and warnings-as-errors; tests, libretro, and the CHD tool were disabled. No dependency download occurred.
- Exactly one PAL full-boot runner attempt was made with a 1,200-frame cap and 27-second runner limit. It exited 0 in 3.652 seconds; the process group was reaped.
- No repository source changes, authored tests, hosted CI, RetroArch, capture, or Docker run occurred.

## Privacy and cleanup

The BIOS/disc values were consumed only by the temporary library boundary and exposed to the runner as task-local symlinks. The raw streams, commercial paths and filenames, bytes, hashes, captures, trace and audio were not retained. The exact temporary task root was removed and verified absent. No commit was made.
