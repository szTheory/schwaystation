---
phase: 19-one-retail-game-plays-locally
plan: "37"
subsystem: offline-observer
tags: [scratch-only, pal-diagnostic, sealed-producer]
dependency_graph:
  requires:
    - phase: 19-36
      provides: "P36 handoff and comparable-window contract"
  provides:
    - "Sealed media-free P37 observer producer for independent P38 review"
  affects: [19-38, RETAIL-01, COMPAT-04]
tech-stack:
  added: []
  patterns: ["pinned source snapshot", "offline dependency archive", "canonical producer file map"]
key-files:
  created: [.planning/phases/19-one-retail-game-plays-locally/19-37-SUMMARY.md]
  modified: []
key-decisions:
  - "Keep P37 producer-only; Plan 19-38 owns independent review, preflight, and the single local observation."
  - "Leave retail gameplay and compatibility acceptance open because the content-free runner cannot establish either."
metrics:
  duration: "34m31s wall; active time not independently separated"
  completed: 2026-12-06
  status: complete
actuals:
  tokens: 2386.25
  tasks: 2
  commits: 0
plan_head_before: 88e3f0597f5a1c95446b4a238ba644fc30d50cb6
plan_head_after: 88e3f0597f5a1c95446b4a238ba644fc30d50cb6
requirements-completed: []
runtime-model: gpt-6-luna/xhigh
coverage:
  - id: P37-offline-producer
    description: "Authored controls prove the post-RFE retirement observer and the sealed producer emits a fixed content-free record."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "p37-retirement-controls --tracer; p37-retirement-controls; schwaystation-run --region pal --frames 1"
      status: pass
    human_judgment: false
  - id: RETAIL-01-acceptance
    description: "Retail gameplay acceptance remains open until same-session gameplay is established."
    requirement: RETAIL-01
    verification:
      kind: other
      ref: "No retail title was run in P37; acceptance remains open."
      status: not_completed
    human_judgment: false
  - id: COMPAT-04-acceptance
    description: "Compatibility remains unknown pending the existing acceptance gate."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "A content-free run does not establish title compatibility."
      status: unknown
    human_judgment: false
---

# Phase 19 Plan 37: Offline Retirement Observer Summary

**A sealed, media-free producer now classifies successful post-RFE retirements, and its authored controls verify RAM, BIOS, other, invalidation, and frame-boundary cases.**

## Performance

- **Duration:** 34m31s elapsed from recorded start and completion times; active time was not separately measured. Core controls passed just before the 30-minute split threshold, with sealing and handoff reconciliation completed afterward.
- **Started:** 2026-12-07 01:57:54 UTC.
- **Completed:** 2026-12-07 02:32:25 UTC.
- **Tasks:** 2/2.
- **Repository files modified:** this unstaged summary only; no plan evidence or pre-existing changes were staged or committed.

## Accomplishments

- Built a scratch-only observer at the successful CPU retirement boundary, after instruction state and cycle updates and before IRQ arbitration. It classifies the original PC using the existing side-effect-free bus mapper and retains only the first region plus the sticky RAM predicate.
- Reapplied the P36 ReadTOC result/ACK fence, SetLoc FIFO result identity, actual CPU IRQ entry, real I_STAT clear, matched RFE, generation guard, cancellation, and post-RFE close hooks in the pinned source copy. The opening RFE is excluded from retirement classification.
- Authored controls passed through the real untraced CPU step, including BIOS then RAM, RAM-first, KUSEG/KSEG0/KSEG1 aliases and a warm I-cache hit, EXP2 debug-port retirement, trapped and failed fetch exclusions, I_STAT and generation negatives, pre-RFE reset/lid cancellation followed by a fresh attempt, same-tag/read/command invalidation, no-retirement, and final-frame boundary cases.
- The content-free PAL one-frame run exited 0, was reaped, and emitted the fixed all-no/none record. No BIOS, disc, or other private media input was looked up or read.
- CD-ROM FIFO responses were authored in memory to exercise the P36 observer hooks; no BIOS or disc boot sequence was simulated.

## Verification

| Check | Result |
|---|---|
| Offline CMake configure: runner and CHD on; tests, libretro, and CHD tool off; warnings as errors | exit 0 |
| Ninja Release build of `schwaystation-run` and `p37-retirement-controls`, at most two workers | exit 0 |
| `p37-retirement-controls --tracer` | exit 0; exact record showed opened=yes, invalidated=no, BIOS first, sticky RAM=yes |
| `p37-retirement-controls` boundary suite | exit 0; `P37_CONTROLS=passed` |
| `schwaystation-run --region pal --frames 1` | exit 0; process group reaped; exact all-no/none P37 record |
| C17 compiler command and warning flags | `/usr/bin/cc`, `-std=c17`, `-Werror` confirmed from Ninja commands |
| Pinned source recheck against HEAD, index, and worktree | exit 0 for the pinned source paths |
| Offline libchdr archive and source-pin stamp | both matched the committed pin SHA-256 |
| Producer map recomputation | passed; 1,897 safe relative paths hashed |

## Producer Handoff

- **Root:** `/private/tmp/schwaystation-phase19-37-dBvjUV`
- **Identity:** mode `0700`, device/inode `16777233:1530759067`.
- **Producer digest:** `66e95b5775a0033bf6d4091c957d4630ee672a532fa12aba73edfa02582bdc75` (SHA-256 of canonical `producer-files.json`).
- The map binds the pinned source archive and scratch snapshot, observer and authored control sources, actual CMake settings, Ninja dependency database, verified libchdr archive and stamp, and the exact runner/control executables. A fresh executor can independently recompute it before P38 review.
- All raw root logs, test output files, diff scratch, and the unused CMake compiler-ID executable were removed before sealing. The earlier incomplete draft named a separate root `schwaystation-phase19-37-oKee4d`; that exact path is absent and none of its contents were reused.
- The PAL runner process group was explicitly waited and verified absent. Build and control invocations were synchronous and all command sessions exited. macOS process inventory via `ps`/`pgrep` was denied by the sandbox, so no system-wide process-list claim is made.

## Acceptance Limits

The authored controls establish that the observer behaves as specified on synthetic instructions and controlled observer events. The one-frame runner result establishes only that the clean, content-free runner exits normally and emits the fixed record. It says nothing about the retail boot stall, game code, game entry, gameplay, controller input, picture motion, audio, performance, or compatibility. `RETAIL-01` remains open and `COMPAT-04` remains unknown. Plan 19-06 stays halted at the Sony-logo stall; Plan 19-07 stays gated by its existing acceptance criteria.

## Deviations and Issues

- The first build exposed a missing declaration because the production runner includes `internal.h` only in test builds. A scratch-only runner prototype header fixed the compile error; the two-target warnings-as-errors build then passed.
- The first boundary-control pass exposed fixture reuse of a nonempty CD-ROM interrupt queue after the permanent-close case. The authored fixture was isolated and the full boundary suite passed on rerun.
- The plan estimate put the offline slice at 20–28 minutes and called for splitting if it would exceed 30. The build and authored checks completed just before that boundary; the remaining work was only the required cleanup, map seal, and summary reconciliation. The parent directed completion within this same offline scope, which finished at about 35 minutes. No run authority or scope was added.
- No product source was modified. All instrumentation, controls, builds, and disposable output stayed under the sealed task root until logs and obsolete scratch were removed.

## Next Phase Readiness

Plan 19-38 is the next active plan. It consumes this exact sealed producer and requires independent review and offline preflight before the previously authorized single local PAL observation. The independent plan comparison also identified focused synthetic ACK, response/FIFO identity, and individual IRQ-predicate negatives to include before that measurement. P37 does not authorize or perform that observation. No user action is needed for this handoff.

## Plan Metadata

- **Task commits:** 0, as required by the plan's unstaged-evidence contract.
- **HEAD:** unchanged at `88e3f0597f5a1c95446b4a238ba644fc30d50cb6`.
- **Earlier draft:** the prior incomplete summary described a distinct, already removed scratch attempt. Its reported root is absent; its files and evidence were not reused. This summary replaces that draft with the current sealed producer record.

## Self-Check: PASSED

---
*Phase: 19-one-retail-game-plays-locally*
*Plan: 37*
