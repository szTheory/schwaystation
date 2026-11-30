---
phase: 17-a-measured-and-trustworthy-playability-baseline
verified: 2026-11-29T23:57:00Z
status: gaps_found
score: 19/20 truths verified
re_verification:
  previous_status: gaps_found
  previous_score: 19/20
  gaps_closed: []
  gaps_remaining:
    - "The current exact PR workload measured 5,787 seconds and 5,048 seconds on the same fingerprint; both exceed the retained 3,293-second ceiling, so TUNE-10 remains unresolved."
  regressions: []
covered_files:
  - .github/workflows/ci.yml
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-01-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-01-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-02-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-02-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-03-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-03-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-04-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-04-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-05-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-05-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-06-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-06-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-07-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-07-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-08-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-08-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-09-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-09-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-10-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-10-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-11-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-11-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-12-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-12-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-13-PLAN.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-13-SUMMARY.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-DELIVERY-EVIDENCE.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md
  - .planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-REVIEW.md
  - quality.json
  - scripts/ci-critical-path.sh
  - tests/cmake/quality.cmake
  - tests/cmake/quality_controls.cmake
covered_digest: "v4:sha256:85e4dfb29646063934ee42970448cea386fea0b761e04de373d913044978714b"
behavior_unverified: 0
overrides_applied: 0
decision_coverage:
  honored: 13
  total: 13
  not_honored: []
gaps:
  - truth: "Published quality bounds match remeasured existing producers, and a maintainer can trace each current quality metric to its exact producer, configuration, and measured output."
    status: partial
    reason: "Three exact hosted WASI outputs support the 1,014,665-byte point bound. The current exact PR workload fingerprint 2d055afd… has two complete timing results, 5,787 seconds and 5,048 seconds; both exceed the unchanged 3,293-second ceiling. Attempt 2 failed before the timing producer, but attempt 3 completed and emitted the authoritative current result. The registry and stored 453c9901… fingerprint remain unchanged because no source or producer evidence justifies widening the bound; the BE32 timing variance has no CPU/load explanation in the available logs."
    artifacts:
      - path: ".planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-BASELINES.md"
        issue: "Records all current producer results and preserves the existing timing interval; two complete exact current-fingerprint measurements are above the ceiling."
      - path: ".planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-DELIVERY-EVIDENCE.md"
        issue: "Correctly leaves TUNE-10 open because both complete current-fingerprint measurements exceed the retained ceiling and no cause supports a change."
      - path: ".planning/phases/17-a-measured-and-trustworthy-playability-baseline/17-MEASUREMENT.md"
        issue: "Attempt 3 measures 5,048 seconds on the current fingerprint and the exact comparator rejects it above 3,293; attempt 1 measured 5,787 seconds on that same fingerprint. Host CPU/load data is unavailable to explain BE32 variance."
      - path: "quality.json"
        issue: "The stored 453c9901… fingerprint and 2,249–3,293-second interval remain unchanged; both complete 2d055afd… measurements are above the ceiling, with no supported basis to widen it."
    missing:
      - "Evidence-backed reconciliation of the current critical path with the active interval, such as a scoped workload improvement that preserves every required job and test and produces an exact result within the retained bounds; do not widen the interval to make an outlier pass."
---

# Phase 17: A measured and trustworthy playability baseline — Verification Report

**Phase Goal:** Players and maintainers can rely on current installation guidance, scoped compatibility claims and measured performance and CI limits before playability work begins.
**Verified:** 2026-11-29T23:57:00Z
**Status:** gaps_found
**Re-verification:** Yes — after Plan 17-13 obtained a complete exact PR timing result and the comparator rejected it above the retained ceiling.

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---:|---|---|---|
| 1 | Roadmap SC1 / Plan 17-02 T1: a maintainer can inspect up to 40 recent runs, matching fingerprints, critical path, duplicate work, failures/flakes and runner occupancy, with no speedup claim for unmatched runs. | ✓ VERIFIED | `17-CI-EFFICIENCY.md` inventories 40 runs and 556 exact-attempt jobs; it identifies the only repeated exact group, distinguishes runner occupancy from CPU/billing, and excludes PR runs with missing merge SHAs. It makes no full-CI speedup claim. |
| 2 | Roadmap SC2 / Plan 17-02 T2: changed timeouts and flaky-check changes have traceable evidence, or remain unchanged where the cohort cannot support them. | ✓ VERIFIED | `17-RELIABILITY.md` records the two matching release-please durations (9s, 11s), calculates `ceil(2 × 11 / 60) = 1` minute, and retains the 5-minute floor. It classifies the four failures and changes no timeout or test. |
| 3 | Plan 17-02 T3: maintainers can see whether the Windows DLL and runner/checkpoint repeat-work claims are supported. | ✓ VERIFIED | The report lists ten Windows-x64 jobs, seven explicit clean consumer results, and three not-clean signals; TODO-022 remains pending. TODO-049 records why repeated outputs serve independent assertions. |
| 4 | Plan 17-01 T1: maintainers can identify exact current test registrations and inventories. | ✓ VERIFIED | `17-SKELETON.md` records 24 hygiene and 12 policy rows, sorted names/labels, and the CMake inventory registration path. `tests/tests.cmake` includes `tests/policy/tests.cmake`; the existing deferred inventory check enforces the set. |
| 5 | Plan 17-01 T2: a user can follow the current README installer into an isolated home and obtain the released core and metadata. | ✓ VERIFIED | The recorded `install_line.cmake` run installed the v0.16.0 dylib and `.info` under an isolated HOME. The flipped-byte control rejected the modified archive and installed nothing. The README command is the exact line exercised by that CMake script. |
| 6 | Roadmap SC5 / Plan 17-01 T3, 17-04 T1–T3, and 17-08 T1/T3: installation, compatibility and maintenance claims have source-backed dispositions; current docs, repository policy, pins, unknown combinations, and update behavior remain scoped. | ✓ VERIFIED | `17-DOC-AUDIT.md` has dispositions for each inspected claim, corrects four archived links, and preserves 13,407 unknown title entries, 27 unknown required-profile rows, and experimental metadata. `17-UPGRADE-AUDIT.md` maps active runners and consumed pins; the read-only settings check exited 0, and no unrelated pins/caches changed. `DECISIONS.md` and the source confirm Dependabot auto-merge stays off. |
| 7 | Roadmap SC4 / Plan 17-03 T1: published bounds match remeasured existing producers, and each current quality metric has exact producer/configuration/output evidence. | ✗ FAILED | The three hosted WASI jobs support the exact 1,014,665-byte point bound. PR run 46176626003 attempt 1 measured 5,787 seconds and attempt 3 measured 5,048 seconds on the same current fingerprint `2d055afd…`; the exact attempt-3 result is 1,755 seconds above the unchanged ceiling. The registry still carries the prior `453c9901…` fingerprint and 2,249–3,293-second interval. Attempt 2 failed before producing a timing result. Available CI evidence gives no CPU/load cause for the BE32 variation, so the bound remains unresolved rather than widened. |
| 8 | Plan 17-03 T2 / Plan 17-08 T2: users can distinguish measured producer values from device/browser assumptions. | ✓ VERIFIED | `17-BASELINES.md`, `docs/testing.md`, `.planning/PRODUCT-ROADMAP.md`, and `PROMPT-COVERAGE.md` label low-power throughput as assumed, browser speed as unmeasured, and Wasmtime as determinism coverage only. |
| 9 | Plan 17-03 T3: no quality limit changes merely to hide a failure or compensate for unavailable evidence. | ✓ VERIFIED | `quality.json` tightens only `size.wasm` to the exact repeated hosted value. The `ci.critical_path_s` interval and stored fingerprint remain unchanged after two complete current-fingerprint results, 5,787 and 5,048 seconds, exceed the ceiling; no bound is widened and no speedup claim is made. |
| 10 | Plan 17-04 T1: maintainers can inspect read-only repository-policy drift and upstream evidence for active runners and tools. | ✓ VERIFIED | `17-UPGRADE-AUDIT.md` records the `--check` result, active runner labels, actual tool consumers, pin identities, official evidence, and keep/change-needed/unavailable dispositions. `scripts/apply-repo-settings.sh --check` exited 0. |
| 11 | Plan 17-04 T2: update PRs remain reviewable and Dependabot auto-merge remains disabled. | ✓ VERIFIED | `.github/dependabot.yml` is absent, no Dependabot auto-merge workflow was added, and the later settled policy is explicitly reconciled in `DECISIONS.md`. |
| 12 | Plan 17-05 T1: the exact portable-test partition includes both long libretro tests. | ✓ VERIFIED | `17-BE32-REVIEW.md` records a disjoint 692 + 1 + 1 partition equal to the current 694-name inventory, with `libretro.host` and `libretro.input.movies` present once each. |
| 13 | Plan 17-05 T2: a maintainer can inspect whether a shard candidate preserves every test, fixture, report, artifact, and hash consumer. | ✓ VERIFIED | The BE32 review records the exact JUnit-union positive and six malformed negative controls plus fixture, `hashes-be32`, hash-equality, and required-DAG ownership. The hosted shard candidate itself is explicitly unmeasured. |
| 14 | Plan 17-05 T3: BE32 production gates remain unchanged when comparable hosted gain is unproven. | ✓ VERIFIED | `.github/workflows/ci.yml` retains the monolithic BE32 job and required `hashes-be32` route; TODO-052 remains pending because no comparable hosted shard run exists. |
| 15 | Roadmap SC3 / Plan 17-06 T1–T2 / Plan 17-07 T1: the weakest dimension is scored from current evidence and receives exactly one verified improvement. | ✓ VERIFIED | `17-QUALITY-REVIEW.md` scores all seven dimensions, selects compatibility breadth from the score-2 tie by observed impact, and contracts one frame-120 fixture result. `17-IMPROVEMENT-EVIDENCE.md` and the final local suite verify the result without broadening playability claims. |
| 16 | Plan 17-06 T3: Dependabot configuration is selected only if upgrade path wins the lowest-score review. | ✓ VERIFIED | Compatibility breadth won the score-2 tie; TODO-010 remains pending, `.github/dependabot.yml` was not added, and auto-merge remains off. |
| 17 | Plan 17-07 T2: every changed source file belongs to the selected contract and its focused proof. | ✓ VERIFIED | The source diff changes the compatibility test producer and ledger only for the selected frame-120 predicate; the other candidate routes (cheats, timeout, workflow, install, updater) were not implemented. |
| 18 | Plan 17-07 T3: the phase remains blocked if the selected improvement cannot be proven within scope. | ✓ VERIFIED | The change has the pinned expected hash, before/after gap reproduction, wrong/missing-result controls, and exact row scope. The improvement is proven; the separate TUNE-10 gap remains visible. |
| 19 | Plan 17-09 T1–T2: rolling roadmap and prompt coverage reflect current outcomes, and only new reproduced lessons are exported. | ✓ VERIFIED | `.planning/PRODUCT-ROADMAP.md` and `PROMPT-COVERAGE.md` preserve Phase 18/19 scope and state unmeasured limits. `17-LESSONS-EXPORT.md` records evidence-backed none; `.planning/LESSONS.md` is unchanged. |
| 20 | Plan 17-09 T3: phase handoff identifies every proven result and concrete remaining blocker without treating pending hosted checks as passes. | ✓ VERIFIED | `17-DELIVERY-EVIDENCE.md` lists TUNE-07–11, three exact WASI outputs, two complete current-fingerprint timing results above the ceiling, the incomplete attempt 2, seven unresolved source-audit items, and no phase-18/19 implementation. |

**Score:** 19/20 truths verified (one failed).

### Deferred Items

None. Roadmap Phases 18 and 19 cover game playability and a retail title, not the remaining Phase 17 metric evidence gap.

### Required Artifacts

| Artifact | Expected | Status | Details |
|---|---|---|---|
| `17-SKELETON.md` | CMake wiring, exact inventories, install evidence | ✓ VERIFIED | Substantive report with commands and installer outcome; referenced by the documentation audit. |
| `17-DOC-AUDIT.md` | Source-to-claim drift and correction record | ✓ VERIFIED | Dispositions cover installation, compatibility, hardware, metrics, and maintainer claims; later updated with final output identities. |
| `17-CI-EFFICIENCY.md` | Run membership, exact attempts, comparisons, timing, and occupancy | ✓ VERIFIED | 40 runs, 556 jobs, fingerprints, critical path and explicit measurement limits. |
| `17-RELIABILITY.md` | Timeout/flakiness dispositions and DLL evidence | ✓ VERIFIED | Exact matching sample, formulas, failure classes, ten Windows jobs, and pending shortfall. |
| `17-BASELINES.md` | Five metric producer/config/output records and bounds | ✓ VERIFIED | All five keys have producer evidence. The report distinguishes the exact current WASI point bound from the two exact current-fingerprint timing results above the retained interval; TUNE-10 is separately failed. |
| `quality.json` | Producer-supported metric registry | ✓ VERIFIED | The corrected 17-03 must-have path exists. The WASI point bound matches three exact hosted outputs; the CI interval and stored fingerprint remain unchanged because both complete current-fingerprint values exceed the ceiling. |
| `17-MEASUREMENT.md` | Exact hosted PR producers and discrepancy comparison | ✓ VERIFIED | Direct hosted logs confirm the 2,761-second historical result and 5,787/5,048-second results on the current fingerprint, exact WASI output, route and BE32 timing comparison. |
| `17-12-PLAN.md` | One bounded measurement attempt and terminal-result acceptance | ✓ VERIFIED | Corrected branches preserve the interval and fingerprint for incomplete/unmatched output; plan structure and shell validation pass. |
| `17-12` attempt-2 evidence in `17-MEASUREMENT.md` | Exact attempt identity, jobs, failure, missing timing and registry disposition | ✓ VERIFIED | Fresh GitHub API assertion confirms completed failure on the expected head and 22 unique jobs: 17 success, two failures and three skips. The saved JSON has null timing/comparator fields, retains the original fingerprint and leaves TUNE-10 open. |
| `17-13-SUMMARY.md` | Current exact PR timing outcome and bound disposition | ✓ VERIFIED | The recorded current-fingerprint result matches the direct successful attempt-3 log and expected comparator rejection; the registry remains unchanged. |
| `17-11-SUMMARY.md` | Plan 17-11 outcome and evidence handoff | ✓ VERIFIED | Summary metadata and coverage preserve the open TUNE-10 result; no timing bound or fingerprint refresh is claimed. |
| `17-UPGRADE-AUDIT.md` | Settings, runner, pin, consumer and update-policy audit | ✓ VERIFIED | Read-only status, consumers, sources, and bounded dispositions are present. |
| `.planning/preparation/DECISIONS.md` | Reconcile older Dependabot wording | ✓ VERIFIED | DEC.94 history is retained and superseding no-auto-merge policy is linked. |
| `17-BE32-REVIEW.md` | Selector, JUnit, fixture, hash, and hosted disposition | ✓ VERIFIED | Exact set proof and preservation conditions are recorded; no unsupported hosted speedup claim. |
| `052-be32-movie-test-shard.md` | Current candidate evidence and pending status | ✓ VERIFIED | Todo remains pending with both long tests and missing hosted proof identified. |
| `17-QUALITY-REVIEW.md` | Seven scores and impact-based weakest-dimension selection | ✓ VERIFIED | Complete seven-dimension table and tie-break. |
| `17-IMPROVEMENT-CONTRACT.md` | One selected path, exact before/after and proof contract | ✓ VERIFIED | Selects one fixture predicate and claim boundary. |
| `17-IMPROVEMENT-EVIDENCE.md` | Actual outcome and focused proof | ✓ VERIFIED | Direct hash output and active positive/negative controls recorded. |
| `docs/testing.md` | Current producer guidance and evidence links | ✓ VERIFIED | Links canonical `quality.json` and Phase 17 evidence; budgets pass. |
| `docs/maintaining.md` | Current scoped maintenance guidance | ✓ VERIFIED | Existing guidance was audited and remained current; file exists and links to CI procedures. |
| `17-DOC-AUDIT.md` | Final dispositions for original drift items | ✓ VERIFIED | Each audited row has a retained/corrected/blocked disposition. |
| `.planning/PRODUCT-ROADMAP.md` | Current tune-up outcomes and unchanged playability boundary | ✓ VERIFIED | Links evidence and keeps later phase scope intact. |
| `.planning/preparation/PROMPT-COVERAGE.md` | Current measured/unknown prompt coverage | ✓ VERIFIED | Updated rows describe current evidence and limitations. |
| `17-LESSONS-EXPORT.md` | New lessons or evidence-backed none | ✓ VERIFIED | Explicit no-new-lesson result with supporting evidence. |
| `17-DELIVERY-EVIDENCE.md` | Requirement evidence and final handoff | ✓ VERIFIED | Exact local/hosted evidence and open limitations included. |
| `docs/compatibility.md` | Generated compatibility output | ✓ VERIFIED | Freshness check passes; frame-120 row is sourced from the live ledger and retains unknowns/experimental status. |

### Key Link Verification

| From | To | Via | Status | Details |
|---|---|---|---|---|
| `README.md` | `tests/cmake/install_line.cmake` | Extract and execute the verbatim installer | WIRED | The CMake control reads the README line, substitutes the download base, and verifies install/tamper behavior. |
| `tests/tests.cmake` | `tests/policy/inventory.txt` | Include and deferred CMake inventory check | WIRED | Policy tests are included; inventory names/labels are listed and the registration check enforces equality. |
| `.github/workflows/ci.yml` | `scripts/ci-critical-path.sh` | Exact-attempt DAG producer | WIRED | CI required passes the selected complete job payload to the script. |
| `tests/install/tests.cmake` | `TODO-022` | Consumer failure evidence | WIRED (evidence) | The test and exact Windows job observations are tied in `17-RELIABILITY.md`; the link is audit evidence, not a runtime import. |
| `.github/workflows/ci.yml` | `quality.json` | Existing metric producers | WIRED | CI invokes quality checks for Cachegrind, linked WASI, state and the exact-attempt path where its route applies. |
| `tests/cmake/quality.cmake` | `quality.json` | Integer bound validation | WIRED (manual trace) | The static link helper returned 2/3 and did not infer the variable handoff. `quality.cmake` reads `${QUALITY}`; `quality_controls.cmake` sets `-DQUALITY=${quality_file}`, and CI passes `-DQUALITY=${QUALITY_FILE:-quality.json}`. Plan 17-12's exact quality/control command passes with the root registry. |
| `17-DELIVERY-EVIDENCE.md` | `17-MEASUREMENT.md` | Exact current attempt, comparator result, and TUNE-10 disposition | WIRED (document) | The delivery evidence links the measurement report for focused commands; both records identify attempt 3 at 5,048 seconds, comparator exit 1, retained bounds, and TUNE-10 open. |
| `scripts/apply-repo-settings.sh` | `.github/rulesets/main.json` | Read-only `--check` | WIRED | Script reads the configured ruleset and live settings check exited 0. |
| `pins.txt` | `.github/workflows/ci.yml` | Actual pin consumers | WIRED | CI calls the pin-fetch path, which reads `pins.txt`; direct download/tool consumers are mapped in the audit. |
| `tests/libretro/inventory.txt` | `.github/workflows/ci.yml` | Portable registration | WIRED | CI configures portable CTest labels and runs both named serial tests in the BE32 graph. |
| `tests/cmake/check_junit.cmake` | `tests/inventory/ci.txt` | Exact registered test set | WIRED | The CI workflow passes the inventory path to the JUnit checker. |
| `.github/workflows/ci.yml` | `scripts/ci-critical-path.sh` | Required DAG and hashes artifact | WIRED | `be32` → `hash-equality` → `CI required` dependencies remain required. |
| `17-BASELINES.md` | `17-QUALITY-REVIEW.md` | Evidence for scoring | WIRED (document) | The review cites the baseline report, measured values, and limitations. |
| `17-UPGRADE-AUDIT.md` | `17-IMPROVEMENT-CONTRACT.md` | Conditional update route | WIRED (document) | The contract records why TODO-010 remains unselected. |
| `17-IMPROVEMENT-CONTRACT.md` | `17-IMPROVEMENT-EVIDENCE.md` | Selected route proof | WIRED (document) | Exact selected row and test evidence match the contract. |
| `tests/runner/cheats.c` | `host/cheats.c` | Conditional architecture candidate | N/A | Architecture was not selected; neither file changed, so this conditional branch is not required. |
| `tests/compat/tests.cmake` | `tests/compat/ledger.csv` | Fresh measured frame row | WIRED | Live compatibility producer runs frames 60 and 120, selects the row predicate, and compares the fresh value. |
| `quality.json` | `docs/testing.md` | Canonical current bounds | WIRED | The testing guide links the root registry and Phase 17 producer report. |
| `tests/compat/ledger.csv` | `17-DOC-AUDIT.md` | Source-to-output disposition | WIRED (evidence) | The audit identifies the added row and its generator-owned compatibility output. |
| `17-QUALITY-REVIEW.md` | `.planning/PRODUCT-ROADMAP.md` | Selected outcome and remaining gaps | WIRED (document) | Product roadmap links the one selected improvement and keeps remaining quality gaps. |
| `17-BASELINES.md` | `quality.json` | Producer results and retained bounds | WIRED | The report enumerates the exact five root metric keys and their current bound dispositions. |
| `tests/compat/ledger.csv` | `docs/compatibility.md` | Existing generator and freshness check | WIRED | `scripts/compat-doc.sh ... --check` exits 0; output is generated from ledger/features/capability inputs. |

### Data-Flow Trace (Level 4)

| Artifact | Data variable | Source | Produces real data | Status |
|---|---|---|---|---|
| `quality.json` | `ir_per_frame.testcard` | Cachegrind frames 60/360 from the runner | Yes; exact `1,620,381` Ir/frame | ✓ FLOWING |
| `quality.json` | `ir_per_frame.gpu_motion` | Cachegrind frames 10/60 on the pinned generated fixture | Yes; exact `138,406,446` Ir/frame | ✓ FLOWING |
| `quality.json` | `size.wasm` | Linked `build/wasm32/schwaystation-run` passed to `quality.cmake` | Yes; three exact hosted jobs report `1,014,665` bytes, matching the point bound | ✓ FLOWING |
| `quality.json` | `state.bytes` | Stable save/load/save producer on Linux x64 | Yes; exact `3,757,754` bytes | ✓ FLOWING |
| `quality.json` | `ci.critical_path_s` | Exact Actions attempt job payload → `scripts/ci-critical-path.sh` | The historical 2,761s result matches the stored fingerprint. Current fingerprint `2d055afd…` has two complete results, 5,787s and 5,048s, both above the retained ceiling; attempt 2 has no producer output. | ⚠️ FLOWING / DISCREPANT (current timing not baselined) |
| `docs/compatibility.md` | fixture evidence rows | Runner output → `compat.ratchet.rows` → `tests/compat/ledger.csv` → `scripts/compat-doc.sh` | Yes; fresh frame-120 row uses the pinned fixture predicate and generator check passes | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|---|---|---|---|
| Existing and new `gpu_motion` frame predicates agree with their pinned hashes | `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^fixtures[.]gpu_motion[.]hash[.](60|120|self_test)$'` | Exit 0; 3/3 passed, per `17-IMPROVEMENT-EVIDENCE.md`. | ✓ PASS |
| Live ledger rows, transitions, protected wrong/missing controls, and doc freshness | `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^compat[.]ratchet[.](rows|transitions|protected_controls)$|^policy[.]compat_doc_fresh$'` | Exit 0; 9/9 passed, per `17-IMPROVEMENT-EVIDENCE.md`. | ✓ PASS |
| Final local configured CI build, packaging and registered test set | `cmake --workflow --preset ci` | Exit 0; 273 build targets and 742/742 CI tests passed, per final orchestrator evidence. | ✓ PASS |
| Final hosted required CI workflow | [Run 46112240653](https://github.com/szTheory/schwaystation/actions/runs/46112240653) | GitHub API confirms `workflow_dispatch`, head `a61d25944125fe42a0f6f59065812c399379fd18`, 18 success jobs, 4 event-inapplicable skips, and successful `CI required`. BE32 passed 694/694 in 5,033s. | ✓ PASS (event-scoped) |
| Historical PR timing producer | [Job 141069205674](https://github.com/szTheory/schwaystation/actions/runs/46170139230/job/141069205674) | Direct job log prints `measured=2761 s`, fingerprint `453c9901…`, and the stored fingerprint. This prior observation passes the retained comparator but does not establish the current fingerprint. | ✓ PASS (historical matching observation) |
| Exact PR timing attempt 1 | [Job 141103021591](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591) | Direct log prints `measured=5787 s`, fingerprint `2d055afd…`, and unbaselined against stored `453c9901…`. | ✗ FAILED (above active ceiling) |
| Exact PR timing attempt 3 | [Job 141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988) | The completed exact-head route prints `measured=5048 s`, fingerprint `2d055afd…`; the direct comparator exits 1 because 5,048 exceeds 3,293 by 1,755 seconds. | ✗ FAILED (current exact producer) |
| Exact PR WASI producer | [Job 141076918857](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141076918857) | Direct job log prints `quality: size.wasm: measured 1014665; within configured bounds`; the same output appears in the two earlier exact-head WASI jobs. | ✓ PASS |
| Registered quality measurement controls | `ctest --test-dir build/ci --no-tests=error --output-on-failure -R '^policy[.]quality_metrics$'` | `build/ci/Testing/Temporary/LastTest.log` records `Test Passed` in 63.86 seconds; the command wrapper's final exit status was not captured after the 30-second tool yield. Supporting evidence only. | PASS (CTest log) |

The earlier workflow-dispatch result remains event-scoped and is not used for current metric claims. Attempts 1 and 3 are complete exact PR measurements on the same `2d055afd…` fingerprint, at 5,787 and 5,048 seconds; both exceed the stored ceiling. Attempt 2 is incomplete and supplies no timing integer. The CI log does not expose CPU model/load data to explain the differing BE32 times.

### Re-verification Evidence (2026-11-29, after Plan 17-13)

| Command | Exit | Result |
|---|---:|---|
| `gh api repos/szTheory/schwaystation/actions/runs/46176626003/attempts/3` | 0 | Confirms completed successful `pull_request` attempt 3 on exact head `e3079fab…`; the attempt-3 jobs API lists BE32 job 141507578540 and CI required job 141532410988 as successful. [Run 46176626003](https://github.com/szTheory/schwaystation/actions/runs/46176626003). |
| `XDG_CACHE_HOME=<task-temp>/gh-cache gh run view 46176626003 --attempt 3 --job 141532410988 --log --repo szTheory/schwaystation` | 0 | Retrieved the authoritative log; exact-revision checkout succeeded and the timing producer printed 5,048 seconds with fingerprint `2d055afd…`, unbaselined against `453c9901…`. [Job 141532410988](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141532410988). |
| `XDG_CACHE_HOME=<task-temp>/gh-cache gh run view 46176626003 --attempt 1 --job 141103021591 --log --repo szTheory/schwaystation` | 0 | Confirms the previous complete current-fingerprint result of 5,787 seconds. The logs use the same exact PR head and merge checkout. [Job 141103021591](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141103021591). |
| `cmake -DQUALITY=quality.json -DMETRIC=ci.critical_path_s -DMEASURED=5048 -P tests/cmake/quality.cmake` | 1 (expected) | The exact current result is 1,755 seconds above the retained 3,293-second ceiling. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | 0 | The unchanged registry schema and bounds validate. |
| `git diff --exit-code 11c432d5ca16bd93d68fe1f0970232a873fa3688 HEAD -- quality.json` | 0 | `quality.json` remains byte-identical to the reviewed registry. |
| `git log --since='2026-11-29T18:51:28Z' --oneline -- .github/workflows/ci.yml src include tests quality.json scripts CMakeLists.txt` | 0 | No source, test, workflow, or quality-registry commit changed after the prior verification. Plan 17-13 changed planning evidence only. |
| `gh api repos/szTheory/schwaystation/compare/558f207c1229848cd3454243e0a0084ee4a042e3...e3079fab84d9b6712e93e0745d67f231b229148b` | 0 | The only changed file in the timing fingerprint projection was `tests/cmake/quality_controls.cmake`, whose change substitutes a synthetic all-zero fingerprint in the test fixture. This explains the hash change, not the BE32 runtime shift. No workflow, CTest inventory, preset, or product source changed. |
| `gsd_run query verification.fingerprint <phase-dir> <13-13 summary, evidence files, quality.json>` | 0 | Current exact `covered_files` were captured; digest is `v4:sha256:eb022a90f24b3fe23583b14c4a945bf1cef6616c1ee653d56e4839ecb979b41e`. |
| `gsd_run query check.decision-coverage-verify <phase-dir> 17-CONTEXT.md` | 0 | All 13 trackable phase decisions are honored; this gate is non-blocking. |

Attempt 2 remains a separate incomplete route: [macOS x64 job 141420143897](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141420143897) timed out downloading the pinned archive, and [CI required job 141438781508](https://github.com/szTheory/schwaystation/actions/runs/46176626003/job/141438781508) skipped its exact-revision checkout and timing comparison. It contributes no timing integer. Attempt 3 supplied the current exact result; it does not pass the active interval.

### Probe Execution

| Probe | Command | Result | Status |
|---|---|---|---|
| Phase-declared or conventional probe scripts | `find scripts -path '*/tests/probe-*.sh' -type f` and plan/summary probe search | No probe scripts or declared probe paths found; Phase 17 is not a migration/tooling phase. | SKIPPED (none applicable) |

### Test Quality Audit

| Test file | Linked requirement | Active | Skipped | Circular | Assertion level | Verdict |
|---|---|---:|---:|---|---|---|
| `tests/compat/tests.cmake` | TUNE-09 | Yes | 0 | No | Behavioral and value | PASS; fresh runner values are compared with the ledger and protected controls reject wrong/missing frame-120 values. |
| `tests/fixtures/tests.cmake` | TUNE-09 | Yes | 0 | No | Value | PASS; frame-120 expectation is pinned independently in the fixture test. |
| `tests/cmake/quality.cmake` and `quality_controls.cmake` | TUNE-10 | Yes | 0 | No | Bound/value and malformed-input | PARTIAL; controls pass and three exact WASI outputs support the size point bound. Current-fingerprint PR attempts 1 and 3 measured 5,787 and 5,048 seconds, both above the retained ceiling; the direct attempt-3 comparator exits 1. Attempt 2 failed before timing output. TUNE-10 remains open. |
| `tests/cmake/check_junit.cmake` | TUNE-07, TUNE-08 | Yes | 0 | No | Exact set/status | PASS; existing checker is wired to the inventory; BE32's one-off cross-report control rejected missing, duplicate, extra, wrong-shard, failure, and skipped cases. |

**Disabled tests on requirement-linked files:** 0. **Circular expected-value patterns:** 0. **Insufficient assertions:** 0 for verified fixture/compatibility claims; TUNE-10 remains partial because both complete current-fingerprint timings exceed the retained bound, and available logs do not identify a causal host difference. The comparator assertions are not the gap.

### Decision Coverage

The configured decision-coverage gate checked all 13 trackable `17-CONTEXT.md` decisions: 13 honored, 0 not honored. It is non-blocking and does not alter the phase status.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|---|---:|---|---|---|
| — | — | No unreferenced debt markers, placeholder output, empty implementation, or console-only implementation in changed source/test files | None | No blocker found. |

### Unresolved Source-Audit Inputs

The seven probe items serialized in `17-DELIVERY-EVIDENCE.md` remain unresolved as specified by Plan 17-09: TUNE-07 and TUNE-09/TUNE-11 unclassified manual-review flags; TUNE-08 empty-input and text-encoding assumptions; TUNE-10 generic boundary and precision assumptions. They were not silently marked resolved or promoted to new product requirements. The bespoke prohibition probe was empty; no prohibition was inferred as passed from that empty probe.

## Requirements Coverage

| Requirement | Source plans | Status | Evidence |
|---|---|---|---|
| TUNE-07 | 17-02, 17-05, 17-09 | ✓ SATISFIED | Bounded 40-run matching/exclusion analysis, exact critical-path/job evidence, no unmatched speedup claim; BE32 selector and preservation review. |
| TUNE-08 | 17-02, 17-05, 17-07, 17-09 | ✓ SATISFIED | Timeout derivation uses the slowest exact matching job; no timeout or test was weakened. Failure review and TODO-022's three-sample shortfall are explicit; no flaky product-test removal/change is claimed. |
| TUNE-09 | 17-01, 17-06, 17-07, 17-09 | ✓ SATISFIED | Seven linked scores selected compatibility breadth from the minimum tie; the existing fixture's frame-120 result is freshly produced, tested and documented. |
| TUNE-10 | 17-03, 17-08, 17-09, 17-10, 17-11, 17-12, 17-13 | ✗ BLOCKED | Three exact hosted WASI measurements support the point bound. Complete current-fingerprint PR attempts 1 and 3 measured 5,787 and 5,048 seconds, both above the 3,293-second ceiling. The exact attempt-3 comparator rejects the current result; `quality.json` is unchanged. The changed fingerprint is explained by a synthetic control fixture change, while the BE32 runtime variance remains unexplained. |
| TUNE-11 | 17-01, 17-04, 17-06, 17-07, 17-08, 17-09 | ✓ SATISFIED | Read-only settings/pin audit, update-policy reconciliation, scoped guidance, roadmap/prompt coverage, compatibility freshness and evidence-backed lesson disposition. |

All five Phase 17 requirement IDs appear in at least one plan; no Phase 17 requirement is orphaned. No later milestone phase addresses the TUNE-10 metric evidence gap.

### Advisory (New Scope, Unevidenced)

None. This re-verification found no new-scope concern that lacked deterministic evidence.

## Human Verification Required

N/A — no owner-machine, BIOS/disc, visual, audio, or interactive playability check is part of Phase 17. Installation was exercised under isolated HOME, compatibility output has a machine-checked generator, and the final hosted run is observable through GitHub's job API.

## Gaps Summary

The exact WASI artifact has three repeated hosted measurements and its point bound matches. Current-fingerprint PR attempts 1 and 3 measured 5,787 and 5,048 seconds; both exceed the unchanged 3,293-second ceiling. The exact attempt-3 comparator exits 1 as expected. Attempt 2 failed before timing output, and is not a timing result. The fingerprint difference comes from a synthetic `quality_controls.cmake` fixture change, but that does not explain the BE32 runtime variance; the logs expose no CPU/load data, and no product, preset, inventory, or CI-workflow change occurred between the compared heads. `quality.json` and its 2,249–3,293-second interval/fingerprint remain unchanged under D-07. TUNE-10 is the sole unresolved requirement; no later Phase 18/19 criterion covers this metric gap. The next action is a scoped, evidence-backed timing/workload improvement before another hosted request or any bound change. No owner-machine input is needed for this work.

---

_Verified: 2026-11-29T23:57:00Z_
_Verifier: the agent (gsd-verifier)_
