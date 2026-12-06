---
phase: 19-one-retail-game-plays-locally
reviewed: 2026-12-06T02:53:58Z
depth: standard
files_reviewed: 12
files_reviewed_list:
  - /private/tmp/schwaystation-phase19-15-readtoc/probe.sh
  - /private/tmp/schwaystation-phase19-15-readtoc/positive/disc_boot.asm
  - /private/tmp/schwaystation-phase19-15-readtoc/negative/disc_boot.asm
  - /private/tmp/schwaystation-phase19-15-readtoc/positive/src/disc_boot.asm
  - /private/tmp/schwaystation-phase19-15-readtoc/negative/src/disc_boot.asm
  - tests/fixtures/src/disc_boot.asm
  - tests/fixtures/src/header.inc
  - tests/fixtures/src/mailbox.inc
  - tests/fixtures/disc_boot.xml
  - tests/diag/expected.csv
  - tests/built/expected.txt
  - runner/mailbox.c
findings:
  critical: 0
  warning: 0
  info: 1
  total: 1
  necessity: 0
status: issues_found
---

# Phase 19: Plan 19-15 Pre-run Review Report

**Reviewed:** 2026-12-06T02:53:58Z  
**Depth:** standard  
**Files Reviewed:** 12  
**Status:** PASS — no blocking findings

## Summary

PASS for the pre-run execution gate: no blocking issue remains. The wrapper builds from the reviewed `positive/src` and `negative/src` guests, checks each against the canonical fixture plus the bounded ReadTOC insertion, and the negative guest differs only in the second expected interrupt (`2` to `3`). Its task-local CTest view copies the build's generated registration file, and the selector assertion requires exactly one match for each intended selector. The executor reports that the full preflight passes; I did not run CTest or emulation. One nonblocking Info item is recorded below: an unused shell variable. This is not a result for the authored probe or the retail game.

## Predicate Review

| Predicate | Result | Evidence |
|---|---|---|
| Normal boot arguments and approved OpenBIOS identity | PASS | `probe.sh:110-114` uses `--region ntsc-u --bios ... --disc ... --boot full --frames 900 --stop-on mailbox`; `probe.sh:22-23,134-138` checks the approved 524,288-byte BIOS and runner-reported digest against `tests/built/expected.txt`. |
| Source preservation and staged inputs | PASS | `probe.sh:39-70` validates each staged `/src` assembly against the canonical source plus the bounded insertion, and compares SYSTEM.CNF, XML and media against their approved inputs. The staged header and mailbox includes are byte-identical to the canonical includes; staged positive/negative XML, SYSTEM.CNF and media layouts use the expected paths. |
| Build-from-source provenance | PASS | `probe.sh:39-60` checks the complete variant source and the single permitted negative change; `probe.sh:78-85` invokes the pinned armips and mkpsxiso tools on each variant's staged source and XML before running either generated CUE. |
| MIPS load delays and ReadTOC ACK ordering | PASS | The guest waits after loads and calls `cd_ack3` only after consuming/checking the first status-only response, then calls `cd_ack2` only after the second response (`positive/src/disc_boot.asm:46-93`). |
| Distinct handoff and error markers | PASS | The `0001=424f4f54` handoff record is retained; failure records use ID `00f0` with stage 1 or 2 and status `ff` (`positive/src/disc_boot.asm:38-44,96-109`). `runner/mailbox.c:53-66` prints fault mailbox records without requiring a sealed CRC. |
| One-change negative control | PASS | `diff` of the exact staged `/src` variants shows only the second expected IRQ immediate changed from `2` to `3`; the label remains before the second `cd_wait` comparison (`negative/src/disc_boot.asm:72-76`). `probe.sh:56-58` normalizes that immediate and requires exact equality. |
| Cheap selector preflight and scratch location | PASS by static review | `probe.sh:29-31` copies the generated registration file into `$WORK/ctest-view` and points `ctest -N -R` there. It requires exactly one `cdrom.readtoc` and one `fixtures.disc.normal_boot` registration. The executor reports the selector preflight passes; this review did not run CTest. |
| Eight downstream values | PASS | Positive output is compared in order against all eight `disc_boot` rows 1–8 from `tests/diag/expected.csv`; the wrapper also requires exactly one status-00, count-8 mailbox (`probe.sh:139-151`). |
| Baseline geometry | PASS by static guard | Both assembled executables must equal the 55,296-byte baseline before image creation; data/audio image sizes, CUE and generated audio track are compared with the existing fixture (`probe.sh:73-89`). The temporary insertion is repaid from the final `.fill`. |
| Timeout and exit-status assertions | PASS by static review | Each runner is launched directly with `Popen`, capped at 45 seconds, killed and waited on after timeout; positive status must be 0 and negative status 6 with the expected fault marker and stage 2 (`probe.sh:117-131,150-160`). |
| Cleanup | POST-RUN REQUIRED | This review did not launch a child. The wrapper retains outputs under the task directory for evidence; after the eventual run, the executor must reap any task-owned child, remove that directory and verify its absence as required by the plan. |

## Narrative Findings (AI reviewer)

The earlier negative-label mismatch is resolved in the exact staged source. The only current finding is nonblocking.

### IN-01: Unused runner path variable

**File:** `/private/tmp/schwaystation-phase19-15-readtoc/probe.sh:19`
**Issue:** `RUNNER` is assigned but never used. The Python runner block repeats the executable path directly at line 110, leaving two sources of truth if the build path changes.
**Fix:** Remove the unused assignment or pass `RUNNER` into the Python block and use it to build `command`.

---

_Reviewed: 2026-12-06T02:53:58Z_  
_Reviewer: the agent (gsd-code-reviewer)_  
_Depth: standard_
