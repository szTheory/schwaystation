# Phase 19 source evidence

## DEV0 memory contract

Sources checked on 2026-12-04; hardware-test evidence added on 2026-12-05:

| Source | Revision/date | Relevant sections |
|---|---|---|
| [psx-spx Memory Map](https://psx-spx.consoledev.net/memorymap/) | [source revision `3691915bd0fa9cebc0a0e834b885376eaa7662ee`](https://github.com/psx-spx/psx-spx.github.io/commit/3691915bd0fa9cebc0a0e834b885376eaa7662ee), 2026-10-08 | Memory Map, Memory Mirrors, Memory Exceptions |
| [psx-spx Memory Control](https://psx-spx.consoledev.net/memorycontrol/) | [source revision `386f231a217602c56a7e034cca33b1733dd67367`](https://github.com/psx-spx/psx-spx.github.io/commit/386f231a217602c56a7e034cca33b1733dd67367), 2026-10-08 | DEV0 Base Address, DEV0/DEV1 Delay/Size, COM_DELAY |
| [psx-spx CPU Specifications](https://psx-spx.consoledev.net/cpuspecifications/) | [source revision `0d531d3248b4aa85cbc990ee8a3e3a5331df6c81`](https://github.com/psx-spx/psx-spx.github.io/commit/0d531d3248b4aa85cbc990ee8a3e3a5331df6c81), 2026-10-08 | Load/Store Opcodes, Exceptions |

The Memory Map assigns physical `1F000000h`–`1F7FFFFFh` to the DEV0 expansion region, described as ROM/RAM. It says expansion hardware, if present, may mirror within that region. It separately describes bus errors for unused memory regions, including I/O gaps, unless a RAM/BIOS/expansion mirror is mapped there. The psx-spx text does not say whether an address in the named DEV0 window becomes an unused region when no cartridge or other expansion device is attached. The mapped DEV0 window is therefore not a genuine unmapped gap; the direct hardware measurement below establishes its read behavior.

Memory Control documents `1F801000h` as the configurable DEV0 base, aligned according to the DEV0 size/address-line setting (with a separate PIO-DMA qualification). `1F801008h` and `1F80100Ch` select DEV0 and DEV1 read/write timing, bus width, and address-line count; the documented maximum window is 8 MiB. The Memory Map places DEV1 at fixed physical base `1FA00000h`; it has no programmable base register. An address outside a selected port size causes a bus exception. The published timing formula explains first and sequential transfers and how byte/halfword/word transaction costs depend on the 8- or 16-bit bus. These are expansion-port configuration rules; they do not identify an electrically absent DEV0/DEV1 read value or its fault-cycle cost.

CPU Specifications distinguishes IBE for an instruction-fetch bus error from DBE for a data load/store bus error. It says a faulting load leaves its destination register untouched. It does not define absent-expansion return values or whether a disconnected expansion responds differently from another invalid address. The hardware test below establishes the read response at the tested widths and bases; no cited source establishes empty-expansion write or fetch behavior.

### Empty DEV0 read measurement

The [psx.wiki CPU Bus Gaps and Cache Isolation hardware test](https://psx.wiki/tests/cpu-bus-gaps/) reports runs of its authored bus-gap test on a physical SCPH-5501 with no cartridge installed. The page states that expansion 1 and expansion 3 answer without a cartridge, and reads there return all ones without an exception. Its raw run transcripts show the expansion-1 base `1F000000h` and expansion-3 base `1FA00000h` returning `FFFFFFFFh` for `lw`, `0000FFFFh` for `lhu`, and `000000FFh` for `lbu`; the test preloads the destination with `5A5A5A5Ah` and confirms it changes, while BadVaddr remains unchanged. Multiple dated runs on the same SCPH-5501 report the same values. This is direct hardware evidence for completed all-ones reads at all three tested widths in both empty expansion regions, including the width used by the reported preboot access at `1F000084h`; it does not claim a separate measurement at that offset.

The test contrasts those reads with genuinely unused memory and I/O-gap reads, which raise data bus errors and leave the destination unchanged. It also probes delayed bus errors on those true gaps. It does not test empty-expansion writes, instruction fetches, accesses at nonzero offsets, DEV0 base remapping, DEV0/DEV1 size changes, or absent-device cycle cost. Therefore the source resolves the read completion/value question for both empty expansion regions, but not those other behaviors. Keep the implementation bounded to the existing decoded regions and preserve current write/fetch behavior. Continue charging the existing deterministic port read costs as the project's configured timing model; do not report those costs as measured on empty hardware ports. Do not change physical ranges, DEV0 base remapping, or DEV0/DEV1 size behavior on this evidence.

This measurement supersedes DEC.26 and the bus-page wording only for reads inside decoded DEV0 and DEV1 expansion regions when no cartridge is present: those reads complete with all ones. It does not weaken bus errors for true gaps or establish disconnected-device write/fetch behavior. The address `1F000084h` remains a reported observation rather than a title-specific exception.

The finding corrects [DEC.26](../../preparation/DECISIONS.md#exceptions-and-faults) and [the bus page](../../../docs/hardware/bus.md#expansion-regions-and-the-debug-ports) for reads from empty DEV0 and DEV1 expansion regions. Their true-gap and I/O-gap bus-error behavior remains supported; the test does not establish absent-device writes or fetches.

Before the Plan 19-02 correction, code kept the physical DEV0 range as `1F000000h`–`1F7FFFFFh` and DEV1 as `1FA00000h`–`1FBFFFFFh`, recorded read/fetch faults there, and dropped writes while charging the configured expansion write cost. The access decoder does not apply the programmable DEV0 base or DEV0/DEV1 size settings to these decoded regions; DEV1's physical base is fixed at `1FA00000h`. This describes the pre-correction implementation, not the measured hardware contract.

### Owned normal-boot tracer

`cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^fixtures[.]disc[.]normal_boot$' --output-on-failure --no-tests=error` exited 0. The exact test was present and passed 1/1 in 2.56 seconds. Its runner path validated the checked OpenBIOS handoff, booted the generated owned `disc_boot` fixture, reached the expected guest mailbox, and verified bounded frame/audio hashes and a PNG. This is the existing normal OpenBIOS path; no retail BIOS, retail disc, or title data was used. The generated PNG was removed after verification. The tracer feedback gate reran the same command after Task 1's commit and exited 0, with 1/1 passing in 2.35 seconds; its generated PNG was removed as well.

## Existing test skeleton and gate budget

The phase's target directories already have registered test modules and per-directory inventories:

| Directory | Registration | Selected inventory |
|---|---|---|
| `tests/bus` | `tests/bus/tests.cmake` | `tests/inventory/ci.txt` |
| `tests/cpu` | `tests/cpu/tests.cmake` | `tests/inventory/ci.txt` |
| `tests/libretro` | `tests/libretro/tests.cmake` | `tests/inventory/ci.txt` |
| `tests/compat` | `tests/compat/tests.cmake` | `tests/inventory/ci.txt` |
| `tests/policy` | `tests/policy/tests.cmake` | `tests/inventory/ci.txt` |
| `tests/hygiene` | `tests/hygiene/tests.cmake` | `tests/inventory/hygiene.txt` |

`tests/cmake/inventory.cmake` verifies selected directory inventories exist, are byte-sorted, and have no duplicate case names. `cmake/SchwaystationTests.cmake` then compares the registered CTest name/label set with the selected inventory union at configure time. Both the `ci` and `hygiene` configure presets completed, establishing the current registrations and exact inventory wiring. New behavior cases in later plans belong in these existing inventories alongside their registration.

The counted repository-check total is **4,809 lines against the existing 4,809-line Phase 18 ceiling**. `policy.gate_budget` passed, as did a direct `tests/cmake/line_budget.cmake` measurement at exactly 4,809. No speculative allowance was added or proposed; later counted-file work must measure its necessary delta before editing and keep all existing controls.

### GitHub Actions checkout and receipt contract

Official GitHub documentation reviewed on 2026-12-04:

| Source | Sections used | Supported fact |
|---|---|---|
| [Events that trigger workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) | `pull_request`, “How the merge branch affects your workflow” | For an open mergeable PR, `GITHUB_REF` is `refs/pull/<number>/merge`, `GITHUB_SHA` is the merge-branch commit, and default `actions/checkout` checks out that merge branch. |
| [REST API: workflow runs](https://docs.github.com/en/rest/actions/workflow-runs) | List/get workflow runs | Run metadata includes a run ID, `head_sha`, `run_attempt`, event, and links to jobs/artifacts; the response example includes a commit tree ID. `head_sha` alone is not evidence of the commit/tree that the checkout step actually tested. |
| [REST API: workflow jobs](https://docs.github.com/en/rest/actions/workflow-jobs#list-jobs-for-a-workflow-run-attempt) | List jobs for a workflow run attempt | The API takes both `run_id` and `attempt_number`, and returns per-job status and conclusion. The proof checker can query the exact current attempt and must require the complete applicable required job/matrix set. |
| [REST API: artifacts](https://docs.github.com/en/rest/actions/artifacts) | List artifacts, Get an artifact | Artifact metadata exposes the run ID, `head_sha`, expiry, and a SHA-256 digest. The documented artifact record has no `run_attempt` field. |
| [REST API: Git commits](https://docs.github.com/en/rest/git/commits) | About Git commits, Get a commit | A commit snapshots a Git tree; the tree ID is the content identity needed for exact-tree comparison. |

**Receipt contract for Plan 19-04:** capture identity from the actual PR checkout in a tiny JSON receipt: schema version, repository, workflow identity, run ID and attempt, PR number plus head/base repository/ref/SHA identities, and `git rev-parse HEAD` commit and tree IDs. Upload only this bounded receipt, under a run/attempt-specific name with short retention, on the full same-repository PR route after the required roll-up succeeds. The verifier must fetch it from that run, check artifact digest/expiry and unique exact name, compare all receipt identities with live PR/run metadata, require the receipt attempt to equal live `run_attempt`, and query every required job from that explicit attempt. It must compare the receipt checkout tree to the pushed merge commit's tree using Git commit data. Any missing, stale, failed, skipped, fork, called-release, malformed, duplicate, incomplete, mismatched, or unverifiable evidence selects full Main CI.

**Proof limit:** GitHub's documented artifact metadata binds an artifact to a workflow run and provides a digest, but does not expose the attempt number as a server-side artifact field. A run/attempt-specific artifact name and receipt payload must therefore be checked against the live run attempt; the required job conclusions must come from the explicit attempt endpoint. If that receipt/name convention is not accepted as a sufficient attempt binding, or any API field is absent, the duplicate-work path remains full. In all cases, `run.head_sha` alone is insufficient: the producer must record the checked-out commit/tree. No hosted workflow was run by this plan.

### Verification record

- `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake` — exit 0.
- `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` — exit 0.
- `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` — exit 0.
- `LC_ALL=C sort -c` on the six named per-directory inventories and the `ci`/`hygiene` selector inventories — exit 0; both preset configure-time exact-inventory checks also passed.
- `cmake -DROOT=. -P tests/cmake/budgets.cmake` — exit 0.
- `cmake -DROOT=. -DPATTERNS='scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4809 -P tests/cmake/line_budget.cmake` — exit 0; measured 4,809/4,809 lines.
- `cmake --preset hygiene` — exit 0.
- `ctest --test-dir build/hygiene -R '^ci[.]classify$' --no-tests=error --output-on-failure` — exit 0, 1/1 passed.
- `ctest --test-dir build/hygiene -R '^policy[.]gate_budget$' --no-tests=error --output-on-failure` — exit 0, 1/1 passed.
- Plan's combined hygiene verification ending in `git diff --check origin/main` — exit 2. The CMake configure, both selected tests, and documentation budget passed first; `git diff --check` reports pre-existing trailing blank lines at EOF in the seven Phase 19 plan files. Those files are outside this plan's authorized edits and remain unchanged. The source-evidence file itself passes the staged whitespace check.

All checks were local; no hosted run URL exists for this discovery plan. No test log was retained. The normal-boot PNG was removed after the passing tracer run. The shell waited for the CMake build and CTest commands to finish before continuing.
