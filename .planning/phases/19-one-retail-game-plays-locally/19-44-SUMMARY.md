---
phase: 19-one-retail-game-plays-locally
plan: "44"
subsystem: testing
tags: [local-only, cdrom, trace, post-getid]
requires:
  - phase: 19-43
    provides: "The recorded post-GetID seam and the committed command-latch fix (d1b367c5)"
provides:
  - "Aggregate device-register histogram (--trace iohist) and its owned regression"
  - "Post-GetID wait classified as drive-status-poll at the CD-ROM status/IRQ registers"
affects: [RETAIL-01, COMPAT-04]
actuals:
  tokens: null
  tasks: 2
  commits: 1
runtime-model: "@preset/ivs-flash-sticky"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-44-SUMMARY.md
  modified:
    - runner/trace.c
    - runner/trace.h
    - runner/main.c
    - tests/runner/tests.cmake
    - tests/runner/inventory.txt
    - docs/runner.md
wait_class: drive-status-poll
wait_reg: "0x1f801803"
wait_evidence: "cd_status_rd=29 cd_status_wr=60 cd_cmd_rd=0 cd_cmd_wr=0 cd_data_rd=0 cd_data_wr=0 cd_irq_rd=30 cd_irq_wr=0 sio_rd=0 sio_wr=0; ring records=4096 over 1200 frames"
requirements-completed: []
coverage:
  - id: P44-iohist-diagnostic
    description: "A bounded BIOS-disc run reduces to an aggregate device-register histogram with no guest PCs, opcodes, values or disc/BIOS bytes, regressed on the owned disc fixture."
    requirement: RETAIL-01
    verification:
      kind: unit
      ref: "ctest -R '^runner[.]disc[.](iohist|trace)$' exit 0; runner.disc.iohist selector present"
      status: pass
    human_judgment: false
  - id: P44-wait-classification
    description: "One local retail run names the post-GetID wait as drive-status-poll at 0x1f801803 with aggregate counts only."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "local iohist run: wait_class=drive-status-poll, wait_reg=0x1f801803, records=4096"
      status: pass
    human_judgment: false
  - id: P44-owning-fix
    description: "Task 3 reproduces the drive-status-poll seam on self-authored inputs and fixes the owning device model with a gating regression, or records a no-fix outcome."
    requirement: RETAIL-01
    verification:
      kind: unit
      ref: "cdrom.post_getid_wait pending Task 3"
      status: pending
    human_judgment: false
  - id: COMPAT-04-scope
    description: "This plan produces no compatibility row; exact-scope reporting remains 19-07's responsibility."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "No ledger or compatibility projection change in 19-44"
      status: pass
    human_judgment: false
status: in_progress
---

# Phase 19 Plan 44: Post-GetID Wait Diagnostic

**Task 1 landed an aggregate device-register histogram; one local retail run classified the stall as a drive-status poll.**

## Task 1 — bounded histogram (`ea781899`)

`--trace iohist` aggregates `SCHWAY_TRACE_RD`/`SCHWAY_TRACE_WR` by (device, raw address) into
`iohist dev=<name> reg=0x<8hex> rd=<n> wr=<n>` lines plus an `iohist records=<n>` trailer, bounded by the
4,096-record ring. It is legal only for a bounded BIOS-disc run and refused for `--exe`, `--bench`, a repeated
`--trace`, or a missing `--bios`/`--disc`/`--frames`. The first-fault writer and its mailbox rule are unchanged.
The owned regression `runner.disc.iohist` went red before the CLI accepted the mode and green after; the focused
`runner.disc.(iohist|trace)` and auxiliary runner selectors pass.

## Task 2 — local classification

Run through the reviewed runner with the owner's European BIOS and the SotN (Europe) CHD, 1200 frames, aggregate
output only. Raw output and the task-owned scratch directory were removed; no paths or commercial bytes were
retained.

| Register | Reads | Writes |
|----------|-------|--------|
| CD-ROM status/index `0x1F801800` | 29 | 60 |
| CD-ROM command `0x1F801801` | 0 | 0 |
| CD-ROM data `0x1F801802` | 0 | 0 |
| CD-ROM IRQ flag `0x1F801803` | 30 | 0 |
| SIO `0x1F801040..0x1F80105F` | 0 | 0 |

Classification: **drive-status-poll**. The BIOS repeatedly reads the drive status and IRQ-flag registers with no
command writes and no data reads — it is waiting on the drive controller for a state/IRQ that does not arrive.
No SIO activity and no read-data path appear in the retained ring, so `pad-memcard-probe` and
`wrong-read-result` are excluded. The GPU status register (`0x1F801814`, rd=29) and guest RAM flags are also
polled, consistent with a spin loop.

## Task 3 — pending

Reproduce the drive-status-poll seam with self-authored inputs in `src/cdrom.c` and land the smallest fix with a
gating `cdrom.post_getid_wait` regression, or record a no-fix outcome. Retail acceptance remains unclaimed;
RETAIL-01 and COMPAT-04 stay open and 19-07 stays gated.
