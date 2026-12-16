---
title: "Cut be32 (broad) wall time from its timed test breakdown"
status: completed
priority: P1
resolves_phase: 23
source: "Phase 23 ship, PR #76 run 49736841180 be32-junit-broad artifact and follow-up run 49749958344"
created: 2026-12-16
theme: ci
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Shorten the `be32 (broad)` shard, which sets the CI critical path, by acting on the per-test durations the
shard already produces — not by re-measuring them.

## Context

The shard uploads `be32-junit-<shard>` (`build/be32/junit.xml`), so the breakdown needs no new
instrumentation. From the `be32-junit-broad` artifact of run 49736841180:

| Measure | Value |
|---------|-------|
| Test cases | 741 |
| Sum of test time | 272.4 min (16,341 s) |
| `Build and test` wall time | 82m54s |
| Job wall time (run 49749958344) | 85m31s |
| Effective parallelism | about 3.3x |

Longest cases:

| Case | Time |
|------|------|
| `runner.import.bk2` | 39.7 min |
| `runner.import.pjm` | 25.4 min |
| `fixtures.playable.disc` | 16.6 min |
| `runner.disc.legacy` | 14.2 min |
| `fixtures.playable.controls` | 13.3 min |
| `runner.hashes_file` | 12.7 min |
| `fixtures.playable.repeat` | 11.7 min |
| `spu.fixture` | 9.7 min |
| `libretro.content.legacy` | 7.1 min |
| `runner.audio.hash` | 6.7 min |
| `runner.disc.iohist_cumulative` | 6.4 min |
| `runner.continue` | 5.6 min |

The two phase-23 import cases are now the shard's first and second longest — 65.1 min, about 24 percent of
its test time — because each runs the 1501-frame schedule several times under qemu-user. They are also the
two cases whose native-lane wall time is 98 s and 161 s, so the multiplier is the emulator, not the work.

## Acceptance Criteria

- The breakdown above is refreshed from the artifact of the run that carries the change, and the change
  names the cases it moves and the measured before/after wall time for the shard and the critical path.
- The test inventory is preserved: every case in `tests/inventory/ci.txt` still runs, and the
  hash-equality check keeps its current control. Nothing is dropped, skipped or made non-gating.
- The result is a shorter critical path, not a longer one — rebalance or shard rather than serialising.
- `quality.json` `ci.critical_path_s` tracks the new hosted measurement with its producer run URL, and its
  floor still detects a truncated or partially reported run.

## Binding

Bind this to the first phase that changes CI routing or the be32 matrix, together with todo 053 (make the
critical-path metric robust to this shard's variance) and todo 056 (rebalance the shards). Todo 053 is the
metric; this one is the workload, and doing both in one run re-pins `workload_sha256` once.

## Result

Closed by the same change. The breakdown this todo carried (741 cases, 272.4 test-minutes, the two import
cases at 39.7 and 25.4) identified exactly the cases that moved in PR #82, and broad's wall time fell from
85.5 to 44.3 minutes on run 49919984839. No test was removed; the inventory and the hash-equality check are
unchanged.
