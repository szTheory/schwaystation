---
phase: 19-one-retail-game-plays-locally
plan: "15"
subsystem: testing
tags: [ps1, cdrom, readtoc, openbios, fixture]
requires:
  - phase: 19-14
    provides: "A bounded BIOS-disc runner path for local diagnosis"
provides:
  - "Reviewed authored ReadTOC-to-DMA diagnostic result through normal OpenBIOS disc boot"
affects: [19-06, 19-07, cdrom, compatibility]
actuals:
  tokens: 3435
  tasks: 2
  commits: 1
tech-stack:
  added: []
  patterns:
    - "Use isolated authored fixture variants while preserving the canonical disc geometry and media pins."
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-15-REVIEW.md
    - .planning/phases/19-one-retail-game-plays-locally/19-15-SUMMARY.md
  modified:
    - .planning/STATE.md
    - .planning/ROADMAP.md
key-decisions:
  - "Check ReadTOC INT3 and INT2 in the authored guest before its existing GetTN, GetTD, GetID, and DMA3 sequence."
  - "A passing OpenBIOS fixture run does not establish the cause of the Sony BIOS startup stall or retail playability."
requirements-completed: []
coverage:
  - id: owned-readtoc-to-dma
    description: "An authored full-disc guest checks both ReadTOC responses and then matches all eight existing mailbox oracle records through DMA3."
    verification:
      - kind: manual_procedural
        ref: "SCHWAY_READTOC_WORK=/private/tmp/schwaystation-phase19-15-readtoc bash -c 'bash \"$SCHWAY_READTOC_WORK/probe.sh\"'; wrapper exit 0, positive runner exit 0, negative runner exit 6"
        status: pass
    human_judgment: false
  - id: retail-game-acceptance
    description: "The selected retail title's interactive gameplay predicates were not exercised by this authored-fixture diagnostic."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Not run in Plan 19-15; remains at the Plan 19-06 owner-machine acceptance boundary."
        status: unknown
    human_judgment: true
    rationale: "Gameplay progression, input response, picture change, and audible output must be observed in the same retail session."
  - id: compatibility-scope
    description: "This diagnostic changes no measured retail compatibility claim or profile/media scope."
    requirement: COMPAT-04
    verification:
      - kind: other
        ref: "Plan 19-06 and Plan 19-07 remain responsible for exact-scope retail evidence and reporting."
        status: unknown
    human_judgment: true
    rationale: "The owner-selected title and exact retail profile/media predicates were not exercised here."
duration: 37min
completed: 2026-12-06
status: complete
commits: 1
plan_head_before: a37e786898bac9832e6755e39bdeca08d5318675
plan_head_after: acc64d22
---

# Phase 19 Plan 15: ReadTOC-to-DMA Diagnostic Summary

**The authored OpenBIOS guest completed ReadTOC and its existing TOC/GetID/DMA3 path; retail acceptance remains pending.**

## Performance

- Measured elapsed duration: 37 minutes from 2026-12-06 02:29:53 UTC; the final wrapper completed in 2.7 seconds.
- Tasks completed: 2. Plan artifacts plus required state bookkeeping: 4 files.

## Accomplishments

- Inserted a temporary ReadTOC check immediately after the authored guest's BIOS handoff marker. The positive variant observed INT3 then INT2, checked exactly one result byte at each response, and continued through the existing eight records.
- The positive mailbox exited 0 with status `00`, eight records, and the exact values in `tests/diag/expected.csv`, including the sixteen-sector DMA3 count and CRC.
- The negative variant changed only the second expected interrupt from 2 to 3. It reached the guest's stage-2 fault marker (`00F0=00000002`), preserved the handoff marker, reported status `ff`, and exited 6.
- The final independent review passed. Earlier review findings in the disposable wrapper/negative guest were corrected before the run; a selector-preflight typo also stopped before emulation, was corrected, and the full preflight then passed.
- The original fixture source, authored XML/CNF, BIOS pin, generated disc artifacts, and three media files retained their before-run SHA-256 values. Both runner children were waited on and reaped; the task directory was removed and verified absent.

## Focused Verification

The following checks ran from the repository root. The local runs have no hosted run URL.

```sh
bash -n /private/tmp/schwaystation-phase19-15-readtoc/probe.sh # exit 0
LC_ALL=C sort -c tests/fixtures/inventory.txt # exit 0
python3 tools/gen_disc.py --check-media build/ci/fixtures/media # exit 0; XA=7056, CD-DA=4704, STR=1
cmake -E chdir build/ci/fixtures/media shasum -c media.sha256 # exit 0
python3 -c 'import re,subprocess; p=subprocess.run(["ctest","--test-dir","build/ci","-N","-R",r"^cdrom[.]readtoc$|^fixtures[.]disc[.]normal_boot$"],check=True,text=True,capture_output=True); names=re.findall(r"Test #\\d+:\\s+(\\S+)",p.stdout); expected=("cdrom.readtoc","fixtures.disc.normal_boot"); assert len(names)==2 and all(names.count(name)==1 for name in expected), names' # exit 0
SCHWAY_READTOC_WORK=/private/tmp/schwaystation-phase19-15-readtoc bash -c 'bash "$SCHWAY_READTOC_WORK/probe.sh"' # exit 0
build/ci/schwaystation-run --region ntsc-u --bios build/ci/openbios/openbios.bin --disc /private/tmp/schwaystation-phase19-15-readtoc/positive/disc_boot.cue --boot full --frames 900 --stop-on mailbox # child exit 0
build/ci/schwaystation-run --region ntsc-u --bios build/ci/openbios/openbios.bin --disc /private/tmp/schwaystation-phase19-15-readtoc/negative/disc_boot.cue --boot full --frames 900 --stop-on mailbox # child exit 6
test ! -e /private/tmp/schwaystation-phase19-15-readtoc # exit 0
```

OpenBIOS was 524,288 bytes and matched `tests/built/expected.txt`. No RetroArch, retail assets, hosted CI, or broad test suite was run.

The wrapper's exit 0 also confirms that the canonical fixture source, BIOS pin, generated disc artifacts and media files retained their initial SHA-256 values.

## Outcome and Limits

This proves the modeled ReadTOC exchange composes with this authored guest after OpenBIOS hands off control. It does not reproduce or explain the separate Sony BIOS startup stall. `RETAIL-01` remains pending, `COMPAT-04` remains unknown, and the four retail predicates and Plan 19-07 gate are unchanged.

Next: Plan 19-06 remains at the owner-machine retail acceptance boundary. This plan did not use the owner's BIOS or disc and did not attempt retail acceptance.

## Task Commits

- Task 1 prepared only temporary variants; it had no tracked changes.
- Task 2 review artifact: `acc64d22` (`docs(19-15): record authored ReadTOC probe review`).

## Deviations from Plan

**1. [Rule 1 - Bug] Fixed the disposable wrapper's selector assertion before emulation.**
- **Found during:** Task 2
- **Issue:** A transient edit referenced an undefined `work` variable in the CTest selector command; the wrapper exited 1 before starting either runner.
- **Fix:** Restored the reviewed selector assertion and reran the complete preflight successfully.
- **Files modified:** Temporary `probe.sh` only; removed during cleanup.
- **Verification:** Full preflight exit 0, followed by the reviewed wrapper exit 0.

## Issues Encountered

The independent review successively identified stale-image/build provenance, timeout-output handling, and negative-label placement issues in the disposable assets. Each was fixed before the final review. The final run used the reviewed current sources and rebuilt both images.

The generic progress updater counted the halted Plan 19-06 summary as complete and advanced the pointer from 6 to 7. Reconciled the records to 44/46 plans globally and 13/15 for Phase 19, with Plan 19-06 current and Plan 19-07 pending.

## Self-Check: PASSED

- The review and summary files exist; the review commit is an ancestor of the current phase branch.
- Positive and negative output assertions passed, all pinned canonical input hashes are unchanged, and the task temporary directory is absent.

---
*Phase: 19-one-retail-game-plays-locally*
*Completed: 2026-12-06*
