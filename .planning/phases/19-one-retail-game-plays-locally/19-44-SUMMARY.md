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
  - "CD-ROM command latch accepts a write while a second response is pending, gated by cdrom.post_getid_wait"
affects: [RETAIL-01, COMPAT-04]
actuals:
  tokens: 7093
  tasks: 3
  commits: 4
plan_head_before: 9af93cd4940e080d7e2476fcdf3f6a84bbefc36b
plan_head_after: 480df627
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
    - src/cdrom.c
    - tests/cdrom/model.c
    - tests/cdrom/tests.cmake
    - tests/cdrom/inventory.txt
    - docs/hardware/cdrom.md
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
    description: "The drive-status-poll seam is reproduced on self-authored inputs: a command written while BUSYSTS is clear and a second response is pending is accepted, so the completion the BIOS polls is delivered."
    requirement: RETAIL-01
    verification:
      kind: unit
      ref: "ctest -R '^cdrom[.](post_getid_wait|command|readtoc)$' exit 0; cdrom.post_getid_wait red before 480df627 and green after"
      status: pass
    human_judgment: false
  - id: COMPAT-04-scope
    description: "This plan produces no compatibility row; exact-scope reporting remains 19-07's responsibility."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "No ledger or compatibility projection change in 19-44"
      status: pass
    human_judgment: false
metrics:
  duration: "Tasks 1-2 earlier; Task 3 reproduction, fix and focused verification in this continuation."
  completed: 2026-12-08
status: complete
---

# Phase 19 Plan 44: Post-GetID Wait Diagnostic

**Task 1 landed an aggregate device-register histogram; one local retail run classified the stall as a drive-status poll; Task 3 reproduced the dropped completion in the command latch and fixed it.**

## Task 1 — bounded histogram (`ea781899`)

`--trace iohist` aggregates `SCHWAY_TRACE_RD`/`SCHWAY_TRACE_WR` by (device, raw address) into
`iohist dev=<name> reg=0x<8hex> rd=<n> wr=<n>` lines plus an `iohist records=<n>` trailer, bounded by the
4,096-record ring. It is legal only for a bounded BIOS-disc run and refused for `--exe`, `--bench`, a repeated
`--trace`, or a missing `--bios`/`--disc`/`--frames`. The first-fault writer and its mailbox rule are unchanged.
The owned regression `runner.disc.iohist` went red before the CLI accepted the mode and green after; the focused
`runner.disc.(iohist|trace)` and auxiliary runner selectors pass.

## Task 2 — local classification (`89749870`)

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
command writes, no result reads and no acknowledgements — it is waiting on the drive controller for a completion
that does not arrive. No SIO activity and no read-data path appear in the retained ring, so `pad-memcard-probe`
and `wrong-read-result` are excluded. The GPU status register (`0x1F801814`, rd=29) and guest RAM flags are also
polled, consistent with a spin loop.

## Task 3 — reproduction and fix (`480df627`)

The polled completion belongs to a command written just before the retained ring. The controller contract in
`docs/hardware/cdrom.md` latches a command whenever BUSYSTS is clear. BUSYSTS also clears when the sub-CPU accepts
a command whose second response is still pending (Pause, Init, GetID, ReadTOC, SeekL/SeekP, MotorOn, Stop,
Setsession), so that window accepts a write. `src/cdrom.c` required `command_pending == 0` and silently dropped
the write; the guest then polled HSTS (bit 7 clear) and HINTSTS (no interrupt) for a completion that was never
queued — exactly the observed tail shape.

Reproduction: the authored PAL MODE2 fixture. GetID's INT3 is acknowledged while its eight-byte INT2 answer is
still pending, then GetTN is written in that window. Before the fix `command_pending` stayed 2, HSTS bit 7 stayed
clear, and neither the GetID answer nor GetTN's acknowledge appeared; after the fix the queued GetID answer (INT2,
`02 00 20 00 SCEE`) is delivered first, then GetTN's INT3 with its documented `status, 01, track count` bytes.
SetLoc and ReadN follow with their single acknowledges, and the status/IRQ poll then sees an idle controller.

Red→green: `ctest -R '^cdrom[.]post_getid_wait$'` failed before the change at
`inst->cdrom.command_pending == 1u` (2 != 1) and passed after it. The focused
`cdrom.(post_getid_wait|command|readtoc)` suite passes, all 75 `(cdrom|disc)` tests pass, and the ten
`core.state.*` tests plus `fuzz.regress.cdrom` pass. Scoped `git diff --check origin/main` on the owned files is
clean.

Fix: in `schway__cdrom_write`, a command write while `command_pending == 2` first calls
`complete_second_response` (delivering the queued second response) and then latches the new command with the
existing 50,000-cycle acknowledge. No state field, format or public header changed.

Hardware citation: `docs/hardware/cdrom.md#command-behavior` now states that BUSYSTS clears when the sub-CPU
accepts a second-response command, so a write in that window is accepted and the queued response is delivered
first; the Init duplicate row is scoped to "before its first acknowledge". Source: SCM.02 (psx-spx CDROM Drive),
already cited on that page.

Retail acceptance remains unclaimed. No same-session retail run was made in this plan; RETAIL-01 and COMPAT-04
stay open and 19-07 stays gated.

## Self-Check: PASSED

- `19-44-SUMMARY.md` exists and carries the Task 2 `wait_class`/`wait_reg`/`wait_evidence` keys.
- Task 3 fix commit `480df627` is an ancestor of HEAD, and these planning artifacts are committed in the current HEAD.
- `cdrom.post_getid_wait` is registered once in the sorted inventory and passes after failing before the fix.

