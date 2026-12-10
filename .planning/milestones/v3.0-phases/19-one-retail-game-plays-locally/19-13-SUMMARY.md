---
phase: 19-one-retail-game-plays-locally
plan: "13"
subsystem: cdrom
tags: [ps1, cdrom, readtoc, retroarch]
requires:
  - phase: 19
    provides: "The CD-ROM command path and owner-selected local retail acceptance plan"
provides:
  - "ReadTOC support for vC1+ with status INT3 and delayed status INT2"
  - "A gating MMIO and scheduler regression for the ReadTOC firmware and timing contract"
affects: [19-06, 19-07, cdrom]
actuals:
  tokens: 12233
  tasks: 2
  commits: 2
plan_head_before: 7eb7b3efa523e1a2439808a73aa86d4e611be580
plan_head_after: 910967af291845deea8ee68508ae86858a8b4126
tech-stack:
  added: []
  patterns: ["Use the existing CD-ROM command event for delayed status completion"]
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-13-PLAN.md
    - .planning/phases/19-one-retail-game-plays-locally/19-13-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-RESEARCH.md
  modified:
    - src/cdrom.c
    - tests/cdrom/model.c
    - tests/cdrom/tests.cmake
    - tests/cdrom/inventory.txt
    - docs/hardware/cdrom.md
    - .planning/phases/19-one-retail-game-plays-locally/19-06-PLAN.md
key-decisions:
  - "Model the documented approximate one-second ReadTOC completion as exactly 33,868,800 CPU cycles; this is a deterministic model choice, not hardware timing precision."
  - "Leave RETAIL-01 and COMPAT-04 pending until Plan 19-06 proves the selected title's same-session predicates."
patterns-established:
  - "Exercise CD-ROM response ordering and deadlines through the owned MMIO and scheduler test helpers."
requirements-completed: []
coverage:
  - id: READTOC-CONTROLLER
    description: "Supported-firmware ReadTOC response contract and vC0/parameter controls"
    requirement: COMPAT-04
    verification:
      kind: unit
      ref: "ctest --test-dir build/ci -R '^cdrom[.]readtoc$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
duration: 34min
completed: 2026-12-05
status: complete
---

# Phase 19 Plan 13: ReadTOC Controller Repair Summary

**Implemented the CD-ROM ReadTOC response path and a focused register/scheduler regression; retail playability remains unproven.**

## Performance

- **Duration:** Approximately 34 minutes elapsed from the earliest durable plan marker; active time was not measured.
- **Started:** 2026-12-05T23:06:13Z (earliest durable state marker)
- **Completed:** 2026-12-05
- **Tasks:** 2
- **Files modified:** 12 across implementation and phase bookkeeping

## Accomplishments

- Added ReadTOC (`1Eh`) for vC1+ firmware using the existing command path: status with INT3, then status with INT2 after the selected 33,868,800-cycle delay. vC0 and excess-parameter behavior retain their existing error paths.
- Added a gating `cdrom.readtoc` test for MMIO responses, the exact selected deadline, firmware variants, parameter handling, drive settings, current TOC queries and absence of sector reads. Documented the command and the approximate timing model.
- Independent review found no actionable issues. The post-review configure/build and focused owned suite passed. A separate generated-disc/full-BIOS control remained inconclusive for retail boot and does not close either phase requirement.

## Task Commits

1. **Task 1: Support ReadTOC through the existing register and scheduler path** — `92a71db2` (`fix`).
2. **Task 2: Review and verify the controller repair before resuming the retail session** — `910967af` (`docs`).

The final STATE/ROADMAP metadata commit is separate from the two task commits.

## Files Created or Modified

- `src/cdrom.c` — supported-firmware handler and dispatcher case.
- `tests/cdrom/model.c`, `tests/cdrom/tests.cmake`, `tests/cdrom/inventory.txt` — registered MMIO/scheduler regression.
- `docs/hardware/cdrom.md` — command response and approximate timing contract.
- `.planning/phases/19-one-retail-game-plays-locally/19-13-PLAN.md`, `19-RESEARCH.md`, `19-13-REVIEW.md` — bounded plan, source research and clean review.
- `.planning/phases/19-one-retail-game-plays-locally/19-06-PLAN.md` — records the dependency on this repair before the local retail session resumes.

## Decisions Made

- Use the existing delayed-command event for the second ReadTOC response. The exact 33,868,800-cycle deadline is an explicit deterministic approximation of the documented one second.
- Keep commercial assets and their private locations out of the repository and retained evidence. Keep RETAIL-01 and COMPAT-04 pending.

## Deviations from Plan

The planned bounded generated-disc/full owner-BIOS diagnostic could not produce the requested post-ReadTOC aggregates. Its temporary public-trace harness exited 139 before emitting results; the debugger could not launch it in this environment. The task-owned scratch directory was removed, and no source instrumentation or emulator changes were added for this diagnostic.

The preceding runner control completed: normal full-BIOS boot with the generated nonlicensed disc exited 8 within the 1,200-frame bound; its fast-boot control exited 0. Because the generated disc lacks Sony licence data, exit 8 cannot establish a ReadTOC regression or identify the later boot failure. Whether ReadTOC received both responses, whether a sector callback followed, and the next command/error remain unknown. Plan 19-06 must repeat the local retail session with the repaired core; no gameplay claim is made here.

The roadmap updater counts a halted summary as an executed plan. Plan 19-06's checkpoint summary records zero completed tasks and failed retail predicates, so it remains incomplete. I corrected the phase record to 11/13 and project progress to 42/44, leaving Plan 19-06 unchecked and next.

## Verification Evidence

- TDD expected-red: the newly registered `cdrom.readtoc` selector failed on the unchanged controller with the expected unsupported INT5 response before the source change.
- Cheap preflight: bytewise sorted inventory, CI configure, exact single-selector listing and `git diff --check` passed.
- Post-review local verification: build of the library, runner, libretro core and CD-ROM test target passed; the selected CD-ROM tests plus `fixtures.disc.normal_boot` and `libretro.content.boot` passed 13/13. No hosted CI run applied to this plan.
- Generated-disc boot controls: normal full BIOS exit 8; fast boot exit 0. These results are troubleshooting controls only, not retail evidence.
- The diagnostic harness terminated immediately with exit 139 and was not retried. No raw trace, BIOS/disc bytes, private path, log or capture was retained. Its task-owned temporary directory is absent.

## Deferred Acceptance

`RETAIL-01` and `COMPAT-04` remain pending. The controller test proves only the implemented command contract. Plan 19-06 owns the actual selected SOTN RetroArch session and its gameplay, input, motion and sound predicates; this summary does not infer them from the logo screen, the generated-disc controls or the unit test.

## Self-Check: PASSED

The summary, plan, research and review files exist. Task commits `92a71db2` and `910967af` are ancestors of the current phase branch. The temporary diagnostic directory is absent.
