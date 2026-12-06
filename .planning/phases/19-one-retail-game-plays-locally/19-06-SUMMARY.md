---
phase: 19-one-retail-game-plays-locally
plan: "06"
subsystem: compatibility
tags: [retroarch, retail-acceptance, owner-hardware]
requires:
  - phase: 19-02
    provides: "Retail acceptance evidence boundaries and capability policy"
  - phase: 19-03
    provides: "Metadata-only local diagnostics"
  - phase: 19-09
    provides: "Bounded reset and audio recovery controls"
provides:
  - "Owner-observed failure predicates for one normal local European Castlevania session"
  - "Concrete boot-stop evidence for a scoped Plan 19-06 revision"
affects: [19-07, compatibility]
actuals:
  tokens: 2980
  tasks: 0
  commits: 0
tech-stack:
  added: []
  patterns: []
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-06-SUMMARY.md
  modified:
    - .planning/STATE.md
key-decisions:
  - "A same-session stop at the intro logo with no gameplay progression is a failed retail acceptance, even though audio is present."
  - "Keep the ledger and compatibility documentation unchanged until all four acceptance predicates pass."
patterns-established: []
requirements-completed: []
coverage:
  - id: retail-session
    description: "The owner-observed normal local session stopped at the Sony intro logo; gameplay, input-driven gameplay change and motion/progression were absent, while audible output was present but very slow."
    requirement: RETAIL-01
    verification:
      kind: manual_procedural
      ref: "Owner same-session report and ephemeral screenshot observation, 2026-12-05; no capture retained"
      status: fail
    human_judgment: true
  - id: compatibility-record
    description: "No measured compatibility row or generated documentation was published because Task 2 requires a passing Task 1. COMPAT-04 remains pending."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "Task 2 gate not met; ledger and compatibility documentation were left unchanged"
      status: unknown
    human_judgment: true
duration: 27min
completed: 2026-12-05
status: halted
commits: 0
plan_head_before: f70fc197f07b0e014685c7613291e201aced749e
plan_head_after: f70fc197f07b0e014685c7613291e201aced749e
---

# Phase 19 Plan 06: Retail acceptance checkpoint summary

**The normal local Symphony of the Night session reached the Sony intro logo and stopped; retail acceptance failed, so no compatibility claim was published.**

## Performance

- **Runtime/model:** Codex / gpt-6-luna.
- **Duration:** About 27 minutes; the exact start time was not captured.
- **Completed:** 2026-12-05 checkpoint closeout.
- **Tasks completed:** 0 of 2. Task 1 was attempted and reproduced a boot stop; Task 2 remained gated.
- **Files changed:** This summary and `.planning/STATE.md` only. The compatibility ledger and compatibility docs were not changed.

## Outcome

The owner confirmed that the normal local session reached the Sony intro logo and stopped there. The four same-session predicates are:

| Predicate | Result |
| --- | --- |
| Interactive gameplay reached | False |
| Input caused a gameplay change | False |
| Picture motion or gameplay progression | False |
| Audible game output | Present, but very slow |

This is not an acceptance pass. The owner-provided screenshot was used only ephemerally and was not saved or copied. RetroArch remains open for the owner. No raw logs, screenshots, audio, paths, media, BIOS, saves, RAM or traces were retained.

## Verification

- Preflight listed the focused selector before the run — **exit 0**, 22 tests selected.
- `cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^bus[.]|^cpu[.]exception[.]dev0_preboot$|^libretro[.]diagnostics$' --output-on-failure --no-tests=error` — **exit 0**, 22/22 tests passed.
- No hosted CI ran. The test process exited and task-owned temporary output was removed.
- Task 2's compatibility schema, freshness and inventory checks did not run because its acceptance gate was not met.

## Recheck with the repaired core (2026-12-05)

Plan 19-13's updated libretro core was installed through the existing local RetroArch setup and byte-matched
the fresh build. The focused Plan 19-06 configure/build plus bus, DEV0 preboot and libretro diagnostics
selectors passed 22/22. No compatibility ledger or user-facing compatibility documentation changed.

The shell launcher returned `kLSNoExecutableErr`; directly invoking the signed universal bundle executable
aborted before content initialization, and no standalone RetroArch CLI was available on `PATH`. The native
RetroArch UI was opened through the app entrypoint. Its accessibility state confirms a window is active but
does not identify its content. The newest matching file log predates this launch by about eight minutes, so
it cannot establish the loaded core or content. No screenshot, audio, raw log, private path, media or BIOS data
was captured or retained. No task-owned test, probe or shell process remains. RetroArch is left open for the
owner to inspect.

**Owner follow-up received:** the owner supplied a fresh screenshot after the ReadTOC core update. It still shows
the Sony startup logo; the owner reports no gameplay progression and only the intro chime/music. This confirms
the known retail boot failure, so further screenshots are unnecessary. The image was used ephemerally and was not
saved or copied. RETAIL-01 and COMPAT-04 remain pending.

## Decisions and Blocker

- Keep RETAIL-01 and COMPAT-04 pending; do not update the compatibility ledger or generated documentation.
- The boot stop is reproduced in the owner-observed session. Plan 19-14 completed its bounded trace without establishing a source seam or root cause. The screenshot is sufficient; no further capture is needed.
- Keep Plan 19-06 incomplete and Plan 19-07 gated on actual retail acceptance.

**Next action:** Execute reviewed Plan 19-15, which checks ReadTOC through a disposable authored OpenBIOS guest path while preserving canonical fixture bytes. It cannot establish what the Sony BIOS is waiting for. After that owned check, select a source repair only if its result supports one; then retry Plan 19-06. Plan 19-07 remains gated on actual retail acceptance.

## Commits

No task commits were made. The GSD metadata commit could not stage the checkpoint files because creation of `.git/index.lock` was denied; the summary and STATE changes remain uncommitted. No code, ledger or compatibility-documentation change is included.

## Self-Check: PASSED

- This summary exists and reports the owner-confirmed four predicate outcomes.
- STATE remains at Plan 6 with RETAIL-01 and COMPAT-04 pending; the owner config and untracked prompt remain untouched.
- The compatibility ledger and docs have no Plan 19-06 changes. The branch head remains `f70fc197f07b0e014685c7613291e201aced749e` with no task commit.
