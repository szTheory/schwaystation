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

**Reviewed:** 2026-11-30T14:15:21Z  
**Depth:** standard  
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

## Info

None.

---

_Initial review: 2026-11-30T14:15:21Z_  
_Independent re-review: 2026-11-30T14:21:49Z, gsd-code-reviewer (pass)_  
_Depth: standard_
