---
phase: 17-a-measured-and-trustworthy-playability-baseline
reviewed: 2026-11-30T14:15:21Z
re_reviewed: 2026-11-30T14:21:49Z
depth: standard
files_reviewed: 5
files_reviewed_list:
  - .github/workflows/ci.yml
  - scripts/ci-critical-path.sh
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - docs/testing.md
findings:
  critical: 0
  warning: 0
  info: 0
  total: 0
  necessity: 0
status: clean
---

# Phase 17: Broad/media BE32 review

**Reviewed:** 2026-11-30T14:15:21Z<br>
**Depth:** standard<br>
**Status:** issues_found

## Review scope and identity

- Source commit: `2ff0972b189a0e9df95495eb6b98a5c91ec02232`
- Guide commit: `9c2b92b9c81987ffc811739348f71adb7a4bd875`
- Selector-control fix: `a6c5042672d79ad5fef5ee8d587613702db1cc8b`
- Monolithic control: `b0acf015ab14dce612af0dbed8ff90167c6b22bf`
- Reviewed source is the four-file source diff from the control through the source commit; the guide review is the `docs/testing.md` diff in the guide commit.

SHA-256 digests of the reviewed commit contents:

| File | SHA-256 |
| --- | --- |
| `.github/workflows/ci.yml` | `32d77d30dc38ae50b75ba03548d3e581363da9b2b8bd694a2954e0141111f5dd` |
| `scripts/ci-critical-path.sh` | `d1336dd0d564264ef63a7c6b2b2cb28767a38dd489908cbb012566c2cb0dd8ec` |
| `tests/cmake/quality_controls.cmake` | `b95f84dc8bd1530d4210b16b00f2f4cc0c352e4ec779199524f06f70543ccc16` |
| `tests/cmake/workflows.cmake` | `e654a59eefab6594760edfc438d6ffe919155f6b0bfee0c6b4757953fde258cd` |
| `docs/testing.md` | `4ab9cdf2413db71371a5398f4374a90c99e0deb441ee0ab4756301a2beb1fc0d` |

## Summary

The current broad/media workflow uses the intended exact selectors, separate matrix workspaces, mandatory run-local artifacts, two required JUnit reports, and a broad-only hash artifact. The timing producer requires the two matrix job identities and uses the slower complete lane duration before downstream hash and release-input branches. The checked actions remain pinned, the BE32 job retains its timeout, and the guide stays within its documented byte limit. The initial review found one warning in the permanent selector assertion; the targeted re-review confirms it is fixed and found no remaining source, security, route, or control issue.

## Critical Issues

None.

## Resolved Finding

### WR-01: Workflow control does not assert the exact broad/media selectors

**File:** `tests/cmake/workflows.cmake:76`
**Issue:** The assertion checks only that the broad lane has some `-E` selector and the media lane has some `-R` selector. It does not require either expression to be `^libretro[.](host|input[.]movies)$`. For example, broad can exclude only `libretro.host` while media runs only `libretro.host`; the merged report still contains every expected inventory case exactly once, so `check_junit.cmake` succeeds, but the lanes no longer own the reviewed 692/2 partition. The one-off selector proof validates this candidate; the committed workflow preflight would not catch a later selector drift that preserves union coverage.
**Fix:** Assert the exact selector strings in `workflows.cmake`, or parse the matrix entries and compare their selected test-name sets against the expected disjoint 692/2 ownership.

## Fix and Independent Re-review

The existing BE32 workflow assertion now locks the broad `-E '^libretro[.](host|input[.]movies)$'` and media `-R '^libretro[.](host|input[.]movies)$'` values while retaining all other route, matrix, JUnit artifact, CTest, and hash checks. The current workflow control exited 0. A disposable overlay changed each selector separately to a partial expression; both mutations were rejected with exit 1. The independent re-review at commit `a6c5042672d79ad5fef5ee8d587613702db1cc8b` passed and confirmed only the selector assertion changed.

## Measurement Boundary and Inherited Evidence

- Frozen monolithic control: commit `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, PR CI [run 46387041731](https://github.com/szTheory/schwaystation/actions/runs/46387041731), complete-DAG result 4,170 seconds, workload fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`.
- Rejected three-lane candidate: PR CI [run 46406715785](https://github.com/szTheory/schwaystation/actions/runs/46406715785), complete-DAG result 2,128 seconds, workload fingerprint `cfcca04a3094b68b71fd3f5485608ec91f02b3a30257df39f396dfdf3af0be4c`; it preserved the matched inputs and 694 cases but fell below the unchanged 2,249-second floor.
- Plan 17-21 prepares a new two-lane hypothesis only. It makes no producer measurement and does not infer a speedup or eligibility from either prior run. Current PR: [#50](https://github.com/szTheory/schwaystation/pull/50). No push or hosted CI request was made.
- The only planned source/document changes are the four topology/control files and `docs/testing.md`. Product code, test inventories, tools, pins, presets, media fixtures, `quality.json`, and TODO-052 were not changed. This plan makes no cross-run source, raw-input, host/tool, artifact, or timing equality claim; Plan 17-22 must verify those on its exact run. The shared monolithic control handoff remains present with its original ten files.

## Plan 17-21 Local Evidence

| Check | Result |
| --- | --- |
| `sh -n scripts/ci-critical-path.sh` plus the Plan 17-21 `quality_controls.cmake`, `workflows.cmake` (`disc_registration`), 4,694-line budget, and `git diff --check origin/main` command | Exit 0. The timing controls accepted both broad and media as possible critical paths; the workflow binding and complete route passed. |
| `ctest --preset ci --show-only=json-v1 -L '^portable$'` with the task-owned exact-selector/JUnit identity validator | Exit 0; broad=692, media=2, union=694, intersection=0. The retained monolithic JUnit identities matched the selected name/classname/status rows. |
| Task-owned synthetic broad/media report wrapper through the workflow's actual merge body and unchanged `tests/cmake/check_junit.cmake` | Exit 0 for a complete merged report; missing-lane report rejected with exit 1. The one-off validator also rejected missing, duplicate, unexpected, cross-owned, failed, and skipped cases. |
| `cmake -DROOT=$PWD -DCASE=disc_registration -P tests/cmake/workflows.cmake` after WR-01 fix; disposable broad-selector and media-selector drift mutations | Workflow control exit 0; each partial-selector mutation rejected with exit 1. |
| `cmake -DROOT=$PWD -P tests/cmake/budgets.cmake && cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake && git diff --exit-code b0acf015ab14dce612af0dbed8ff90167c6b22bf -- quality.json && git diff --check origin/main` | Exit 0; `docs/testing.md` is 61,429/61,440 bytes, quality registry and bounds pass, and `quality.json` matches the frozen control. |
| Actual PR identity `act --dryrun` on sanitized event #50, head `c536bdfef69d3bb1930c889b36a933d4c0bc1314`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894` | Exit 0; act parsed the current PR identity and workflow. Dryrun did not execute `changes`, so output-gated jobs were not selected in this pass. |
| Forced-output `act --dryrun` over a disposable workflow copy; only `changes.outputs.heavy` and `release_inputs` were fixed to `true`, and every runner label mapped to the same Linux act image | Exit 0; all 23 required job instances parsed, including broad/media, both nofp legs, six build legs, RetroArch, rehearsal, cleanup, and `CI required`. Routing only; no Docker execution. |

The dryruns cannot establish GitHub's Ubuntu image/tool versions, PowerPC/QEMU tests, real artifact transport, platform-host behavior, RetroArch, permissions, release rehearsal/cleanup, or an authoritative critical-path measurement. Those remain hosted checks for Plan 17-22; no run URL is claimed for this preparation.

Exact `act` invocations (each command exited 0; output was redirected to its plan-owned log):

```sh
act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase17-plan21.7CDo12/actrun/cache --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan21.7CDo12/actrun/pull_request.json --workflows .github/workflows/ci.yml --json pull_request
```

```sh
act --dryrun --container-architecture linux/arm64 --action-offline-mode --action-cache-path /private/tmp/schwaystation-phase17-plan21.7CDo12/actrun/cache-forced --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --platform ubuntu-26.04-arm=catthehacker/ubuntu:act-latest --platform macos-15=catthehacker/ubuntu:act-latest --platform macos-15-intel=catthehacker/ubuntu:act-latest --platform windows-2025=catthehacker/ubuntu:act-latest --platform windows-11-arm=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan21.7CDo12/actrun/pull_request.json --workflows /private/tmp/schwaystation-phase17-plan21.7CDo12/actrun/ci-heavy-release.yml --json pull_request
```

## Info

None.

---

_Initial review: 2026-11-30T14:15:21Z_<br>
_Independent re-review: 2026-11-30T14:21:49Z, gsd-code-reviewer (pass)_<br>
_Depth: standard_
