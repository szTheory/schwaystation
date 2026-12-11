---
status: complete
phase: 17-a-measured-and-trustworthy-playability-baseline
source: [17-01-SUMMARY.md, 17-02-SUMMARY.md, 17-03-SUMMARY.md, 17-04-SUMMARY.md, 17-05-SUMMARY.md, 17-06-SUMMARY.md, 17-07-SUMMARY.md, 17-08-SUMMARY.md, 17-09-SUMMARY.md, 17-10-SUMMARY.md, 17-11-SUMMARY.md, 17-12-SUMMARY.md, 17-13-SUMMARY.md, 17-14-SUMMARY.md, 17-15-SUMMARY.md, 17-16-SUMMARY.md, 17-17-SUMMARY.md, 17-18-SUMMARY.md, 17-19-SUMMARY.md, 17-20-SUMMARY.md, 17-21-SUMMARY.md, 17-22-SUMMARY.md]
started: 2026-11-30T17:12:43Z
updated: 2026-11-30T17:13:26.609Z
---

## Current Test

[testing complete]

## Tests

### 1. Roadmap SC1 / Plan 17-02 T1: a maintainer can inspect up to 40 recent runs, matching fingerprints, critical path, duplicate work, failures/flakes and runner occupancy, with no speedup claim for unmatched runs.
expected: |
  Roadmap SC1 / Plan 17-02 T1: a maintainer can inspect up to 40 recent runs, matching fingerprints, critical path, duplicate work, failures/flakes and runner occupancy, with no speedup claim for unmatched runs.
result: pass
source: automated
coverage_id: PHASE17-01
summary: 17-VERIFICATION.md
evidence: `17-CI-EFFICIENCY.md` inventories 40 runs and 556 exact-attempt jobs; it identifies the only repeated exact group, distinguishes runner occupancy from CPU/billing, and excludes PR runs with missing merge SHAs. It makes no full-CI speedup claim.

### 2. Roadmap SC2 / Plan 17-02 T2: changed timeouts and flaky-check changes have traceable evidence, or remain unchanged where the cohort cannot support them.
expected: |
  Roadmap SC2 / Plan 17-02 T2: changed timeouts and flaky-check changes have traceable evidence, or remain unchanged where the cohort cannot support them.
result: pass
source: automated
coverage_id: PHASE17-02
summary: 17-VERIFICATION.md
evidence: `17-RELIABILITY.md` records the two matching release-please durations (9s, 11s), calculates `ceil(2 × 11 / 60) = 1` minute, and retains the 5-minute floor. It classifies the four failures and changes no timeout or test.

### 3. Plan 17-02 T3: maintainers can see whether the Windows DLL and runner/checkpoint repeat-work claims are supported.
expected: |
  Plan 17-02 T3: maintainers can see whether the Windows DLL and runner/checkpoint repeat-work claims are supported.
result: pass
source: automated
coverage_id: PHASE17-03
summary: 17-VERIFICATION.md
evidence: The report lists ten Windows-x64 jobs, seven explicit clean consumer results, and three not-clean signals; TODO-022 remains pending. TODO-049 records why repeated outputs serve independent assertions.

### 4. Plan 17-01 T1: maintainers can identify exact current test registrations and inventories.
expected: |
  Plan 17-01 T1: maintainers can identify exact current test registrations and inventories.
result: pass
source: automated
coverage_id: PHASE17-04
summary: 17-VERIFICATION.md
evidence: `17-SKELETON.md` records 24 hygiene and 12 policy rows, sorted names/labels, and the CMake inventory registration path. `tests/tests.cmake` includes `tests/policy/tests.cmake`; the existing deferred inventory check enforces the set.

### 5. Plan 17-01 T2: a user can follow the current README installer into an isolated home and obtain the released core and metadata.
expected: |
  Plan 17-01 T2: a user can follow the current README installer into an isolated home and obtain the released core and metadata.
result: pass
source: automated
coverage_id: PHASE17-05
summary: 17-VERIFICATION.md
evidence: The recorded `install_line.cmake` run installed the v0.16.0 dylib and `.info` under an isolated HOME. The flipped-byte control rejected the modified archive and installed nothing. The README command is the exact line exercised by that CMake script.

### 6. Roadmap SC5 / Plan 17-01 T3, 17-04 T1–T3, and 17-08 T1/T3: installation, compatibility and maintenance claims have source-backed dispositions; current docs, repository policy, pins, unknown combinations, and update behavior remain scoped.
expected: |
  Roadmap SC5 / Plan 17-01 T3, 17-04 T1–T3, and 17-08 T1/T3: installation, compatibility and maintenance claims have source-backed dispositions; current docs, repository policy, pins, unknown combinations, and update behavior remain scoped.
result: pass
source: automated
coverage_id: PHASE17-06
summary: 17-VERIFICATION.md
evidence: `17-DOC-AUDIT.md` has dispositions for each inspected claim, corrects four archived links, and preserves 13,407 unknown title entries, 27 unknown required-profile rows, and experimental metadata. `17-UPGRADE-AUDIT.md` maps active runners and consumed pins; the read-only settings check exited 0, and no unrelated pins/caches changed. `DECISIONS.md` and the source confirm Dependabot auto-merge stays off.

### 7. Roadmap SC4 / TUNE-10: published quality bounds match remeasured producers, and each current metric has exact producer/configuration/output evidence.
expected: |
  Roadmap SC4 / TUNE-10: published quality bounds match remeasured producers, and each current metric has exact producer/configuration/output evidence.
result: pass
source: automated
coverage_id: PHASE17-07
summary: 17-VERIFICATION.md
evidence: The hosted WASI producer supports the 1,014,665-byte point bound. Matched control [run 46387041731](https://github.com/szTheory/schwaystation/actions/runs/46387041731) measured 4,170s; selected broad/media [run 46444103198, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46444103198) measured 2,485s at fingerprint `316ea0b4…`, with all 23 required jobs successful and preserved 694-case JUnit, media/OpenBIOS, hash, image and tool evidence. The unchanged 2,249–3,293 comparator exits 0 for 2,485; only the exact workload fingerprint changed in `quality.json`.

### 8. Plan 17-03 T2 / Plan 17-08 T2: users can distinguish measured producer values from device/browser assumptions.
expected: |
  Plan 17-03 T2 / Plan 17-08 T2: users can distinguish measured producer values from device/browser assumptions.
result: pass
source: automated
coverage_id: PHASE17-08
summary: 17-VERIFICATION.md
evidence: `17-BASELINES.md`, `docs/testing.md`, `.planning/PRODUCT-ROADMAP.md`, and `PROMPT-COVERAGE.md` label low-power throughput as assumed, browser speed as unmeasured, and Wasmtime as determinism coverage only.

### 9. Plan 17-03 T3: no quality limit changes merely to hide a failure or compensate for unavailable evidence.
expected: |
  Plan 17-03 T3: no quality limit changes merely to hide a failure or compensate for unavailable evidence.
result: pass
source: automated
coverage_id: PHASE17-09
summary: 17-VERIFICATION.md
evidence: `quality.json` retains the measured 1,014,665-byte WASI point bound and unchanged 2,249–3,293-second interval. The exact selected 2,485-second result is within that interval; the registry changes only its workload fingerprint. No numeric bound was widened or guessed.

### 10. Plan 17-04 T1: maintainers can inspect read-only repository-policy drift and upstream evidence for active runners and tools.
expected: |
  Plan 17-04 T1: maintainers can inspect read-only repository-policy drift and upstream evidence for active runners and tools.
result: pass
source: automated
coverage_id: PHASE17-10
summary: 17-VERIFICATION.md
evidence: `17-UPGRADE-AUDIT.md` records the `--check` result, active runner labels, actual tool consumers, pin identities, official evidence, and keep/change-needed/unavailable dispositions. `scripts/apply-repo-settings.sh --check` exited 0.

### 11. Plan 17-04 T2: update PRs remain reviewable and Dependabot auto-merge remains disabled.
expected: |
  Plan 17-04 T2: update PRs remain reviewable and Dependabot auto-merge remains disabled.
result: pass
source: automated
coverage_id: PHASE17-11
summary: 17-VERIFICATION.md
evidence: `.github/dependabot.yml` is absent, no Dependabot auto-merge workflow was added, and the later settled policy is explicitly reconciled in `DECISIONS.md`.

### 12. Plan 17-05 / 17-14 T1: the exact portable-test partition includes both long libretro tests.
expected: |
  Plan 17-05 / 17-14 T1: the exact portable-test partition includes both long libretro tests.
result: pass
source: automated
coverage_id: PHASE17-12
summary: 17-VERIFICATION.md
evidence: `17-BE32-REVIEW.md` and the matched candidate artifacts record a disjoint 692 + 1 + 1 partition equal to the 694-name inventory; `libretro.host` and `libretro.input.movies` appear once each.

### 13. Plan 17-05 / 17-14–17-22: a maintainer can inspect whether the shard candidate preserves tests, fixtures, reports, artifacts, hashes, and the required route.
expected: |
  Plan 17-05 / 17-14–17-22: a maintainer can inspect whether the shard candidate preserves tests, fixtures, reports, artifacts, hashes, and the required route.
result: pass
source: automated
coverage_id: PHASE17-13
summary: 17-VERIFICATION.md
evidence: Exact selected run 46444103198 preserves all 694 testcase name/classname/status records with 692 broad and two media cases, raw media/OpenBIOS, all eight 124-row hashes, the original image/tool identities, and all 23 required jobs. The unchanged checker accepts the merged union; `17-MEASUREMENT.md` records run/job links and artifact digests.

### 14. Plan 17-05 T3 / 17-20–17-22: production gates remain on the topology that satisfies the full selection contract.
expected: |
  Plan 17-05 T3 / 17-20–17-22: production gates remain on the topology that satisfies the full selection contract.
result: pass
source: automated
coverage_id: PHASE17-14
summary: 17-VERIFICATION.md
evidence: Current workflow/control source matches the exact tested broad/media head `18b6ba0e`; local `disc_registration` control exits 0, both exact selectors are bound in workflow controls, and the exact full route passes the unchanged bound. `quality.json` changes only the matching fingerprint and TODO-052 is completed.

### 15. Roadmap SC3 / Plan 17-06 T1–T2 / Plan 17-07 T1: the weakest dimension is scored from current evidence and receives exactly one verified improvement.
expected: |
  Roadmap SC3 / Plan 17-06 T1–T2 / Plan 17-07 T1: the weakest dimension is scored from current evidence and receives exactly one verified improvement.
result: pass
source: automated
coverage_id: PHASE17-15
summary: 17-VERIFICATION.md
evidence: `17-QUALITY-REVIEW.md` scores all seven dimensions, selects compatibility breadth from the score-2 tie by observed impact, and contracts one frame-120 fixture result. `17-IMPROVEMENT-EVIDENCE.md` and the final local suite verify the result without broadening playability claims.

### 16. Plan 17-06 T3: Dependabot configuration is selected only if upgrade path wins the lowest-score review.
expected: |
  Plan 17-06 T3: Dependabot configuration is selected only if upgrade path wins the lowest-score review.
result: pass
source: automated
coverage_id: PHASE17-16
summary: 17-VERIFICATION.md
evidence: Compatibility breadth won the score-2 tie; TODO-010 remains pending, `.github/dependabot.yml` was not added, and auto-merge remains off.

### 17. Plan 17-07 T2: every changed source file belongs to the selected contract and its focused proof.
expected: |
  Plan 17-07 T2: every changed source file belongs to the selected contract and its focused proof.
result: pass
source: automated
coverage_id: PHASE17-17
summary: 17-VERIFICATION.md
evidence: The source diff changes the compatibility test producer and ledger only for the selected frame-120 predicate; the other candidate routes (cheats, timeout, workflow, install, updater) were not implemented.

### 18. Plan 17-07 T3: the phase remains blocked if the selected improvement cannot be proven within scope.
expected: |
  Plan 17-07 T3: the phase remains blocked if the selected improvement cannot be proven within scope.
result: pass
source: automated
coverage_id: PHASE17-18
summary: 17-VERIFICATION.md
evidence: The change has the pinned expected hash, before/after gap reproduction, wrong/missing-result controls, and exact row scope. The improvement is proven; the separate TUNE-10 gap remains visible.

### 19. Plan 17-09 T1–T2: rolling roadmap and prompt coverage reflect current outcomes, and only new reproduced lessons are exported.
expected: |
  Plan 17-09 T1–T2: rolling roadmap and prompt coverage reflect current outcomes, and only new reproduced lessons are exported.
result: pass
source: automated
coverage_id: PHASE17-19
summary: 17-VERIFICATION.md
evidence: `.planning/PRODUCT-ROADMAP.md` and `PROMPT-COVERAGE.md` preserve Phase 18/19 scope and state unmeasured limits. `17-LESSONS-EXPORT.md` records evidence-backed none; `.planning/LESSONS.md` is unchanged.

### 20. Plan 17-09 T3 / 17-20–17-22: phase handoff identifies every proven result and concrete remaining blocker without treating pending hosted checks as passes.
expected: |
  Plan 17-09 T3 / 17-20–17-22: phase handoff identifies every proven result and concrete remaining blocker without treating pending hosted checks as passes.
result: pass
source: automated
coverage_id: PHASE17-20
summary: 17-VERIFICATION.md
evidence: `17-DELIVERY-EVIDENCE.md` now reconciles TUNE-07–11 with the 2,485s selected result, current two-lane source, matched input/tool evidence, exact comparator and completed TODO-052. It retains the real TODO-022 shortfall and makes no unsupported speedup or billing claim.

### 21. Plan 17-18: generated XA sectors with different unwritten padding normalize to identical bytes, with valid EDC and preserved subheader/audio/EOF data.
expected: |
  Plan 17-18: generated XA sectors with different unwritten padding normalize to identical bytes, with valid EDC and preserved subheader/audio/EOF data.
result: pass
source: automated
coverage_id: PHASE17-21
summary: 17-VERIFICATION.md
evidence: The production normalizer is called before `media.sha256` is written; the active independent regression `python3 tests/fixtures/media_generator.py tools/gen_disc.py` passed 2/2 cases during this verification, including padding, EDC, payload preservation, idempotence, and malformed-input atomicity.

### 22. Plans 17-19–17-22: the controlled full-route measurement records an authoritative matched pair and selects topology only under the unchanged quality rule.
expected: |
  Plans 17-19–17-22: the controlled full-route measurement records an authoritative matched pair and selects topology only under the unchanged quality rule.
result: pass
source: automated
coverage_id: PHASE17-22
summary: 17-VERIFICATION.md
evidence: GitHub API confirms control 46387041731 and selected PR run 46444103198 completed successfully; run 46444103198 has 23/23 successful jobs and its CI-required log emits 2,485s/fingerprint `316ea0b4…`. Exact JUnit/input/tool checks and the unchanged comparator pass; 2,485 is 1,685s below the matched 4,170s control and inside the retained interval. Current workflow source matches the tested head.

### 23. The required code review has a recorded disposition consistent with the repository rule for test/tooling findings.
expected: |
  The required code review has a recorded disposition consistent with the repository rule for test/tooling findings.
result: pass
source: automated
coverage_id: PHASE17-23
summary: 17-VERIFICATION.md
evidence: 17-REVIEW.md reports WR-01; 17-REVIEW-DISPOSITION.md records it as deferred; SEED-261130-xaf preserves the scoped follow-up.

## Summary

total: 23
passed: 23
issues: 0
pending: 0
skipped: 0
blocked: 0

## Gaps

None — the fresh Phase 17 verification reports no gaps or human checks.
