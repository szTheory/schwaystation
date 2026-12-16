---
phase: 23-bk2-and-pjm-import
fixed_at: 2026-12-16T02:02:01Z
review_path: .planning/phases/23-bk2-and-pjm-import/23-REVIEW.md
iteration: 1
findings_in_scope: 3
fixed: 3
skipped: 0
status: all_fixed
---

# Phase 23: Code Review Fix Report

**Fixed at:** 2026-12-16T02:02:01Z
**Source review:** .planning/phases/23-bk2-and-pjm-import/23-REVIEW.md
**Iteration:** 1

**Summary:**
- Findings in scope: 3
- Fixed: 3
- Skipped: 0

The four Info findings (IN-01 through IN-04) remain in REVIEW.md; `fix_scope` was `critical_warning`.

## Fixed Issues

### WR-01: Refusal assertions matched the generated file path, so they were vacuous

**Files modified:** `tests/runner/tests.cmake`
**Commit:** 5c0f14e7
**Applied fix:** Both `refused()` helpers now strip the generated fixture path from stderr before
checking the expected fragment. Fixtures named after their asserted token no longer satisfy the
assertion on the path alone.

### WR-02: `control-reset` integration case used the wrong control byte

**Files modified:** `tests/runner/tests.cmake`
**Commit:** ade2455b
**Applied fix:** The PJM record now writes control byte `1` (bit 0 = Reset) instead of `2` (bit 1 =
lid). With the path-stripping fix in place the case exercises the Reset refusal. Verified against the
built runner: byte `1` prints `PJM control function Reset is unsupported` (exit 9); byte `2` prints
`PJM control function lid is unsupported`, which the `Reset` fragment no longer matches outside the
path.

### WR-03: Planning-artifact IDs in code comments

**Files modified:** `runner/import.c`
**Commit:** 2dde40ed
**Applied fix:** Replaced all six `23-RESEARCH.md` references with the external format sources they
describe (PSXjin `PsxCommon.h` / `PSEmu_Plugin_Defs.h`, TASVideos `EmulatorResources/PSXjin/PJM`,
BizHawk `PSXSchema.cs` / `Nymashock.cs` at fc90c78) or `docs/runner.md`. `grep 23-RESEARCH
runner/import.c` now returns no matches.

## Verification

All gates ran in the main checkout (`workflow.use_worktrees` is `false`), so these results are
reproducible from the current tree.

- `cmake --build build/ci --target schwaystation-run schwaystation-test-import schwaystation-fixtures`
  — exit 0.
- `ctest --test-dir build/ci -R '^runner\.import\.' --output-on-failure` — exit 0; 5/5 passed
  (runner.import.pjm, bk2, refusals, cli, unit).

---

_Fixed: 2026-12-16T02:02:01Z_
_Fixer: Claude (gsd-code-fixer)_
_Iteration: 1_
