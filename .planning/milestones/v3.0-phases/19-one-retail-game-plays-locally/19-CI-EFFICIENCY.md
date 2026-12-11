# Phase 19: CI efficiency record

**Measured on the phase PR #55. Commands, statuses and URLs only; no logs are committed.**

## Local checks (before hosted CI)

| Check | Command | Result |
|---|---|---|
| Full workflow | `cmake --workflow --preset ci` | exit 0 on `9ef3e8ad` (configure, build, full test suite, package, release tests); ~6 minutes incremental on the pinned local toolchain |
| Nightly suite | `ctest --preset nightly` | exit 0, including the full pinned r3000 vectors and `cdrom.reference.controls` |
| Focused compatibility | `sh scripts/compat-doc.sh ... --check` plus the focused ctest set | 16/16 |
| Cheap preflights | line budget, sorted inventories, workflow selectors | pass at the unchanged 5,460-line budget |

## Hosted runs on `9ef3e8ad` (first attempt)

| Workflow | Run | Duration | Result |
|---|---|---|---|
| Nightly | [48473851707](https://github.com/szTheory/schwaystation/actions/runs/48473851707) | 16m26s | success (vectors-full, bench-wasm32, bench, fuzz, report) |
| CI | [48473851710](https://github.com/szTheory/schwaystation/actions/runs/48473851710) | 54m36s | failure in two exact producer bounds only |

Critical path on the CI run: `changes` 7s, then the `be32 (media)` and `build` lanes dominate; `perf` (2m15s) and
`wasm32` (51s) are short. The two failures were producer measurements, not test failures:

- `perf` job 148904811955: testcard head 1,620,389 vs bound 1,620,381; gpu_motion 138,406,452 vs 138,406,446;
  same-run base exactly the old bounds, both deltas 0bp under the unchanged 100bp limit; `spu_idle` extra 1,622,290
  of 4,000,000 and `cd_idle` extra 3,213 of 250,000 both pass.
- `wasm32` job 148904965836: `size.wasm` 1,007,019 linked bytes vs the previous 1,001,090.

## Bound updates and reruns

`quality.json` now tracks the hosted measurements exactly, with the producer output and run URL in its reasons list,
following the recorded-producer rule: testcard 1,620,389, gpu_motion 138,406,452 and wasm 1,007,019 (`4c78ed17`).
The subsequent core change (the result FIFO now wraps, replacing a frozen-fixture edit) moved the WASI module to
1,007,580 in run [48492576054](https://github.com/szTheory/schwaystation/actions/runs/48492576054) job 148967402558;
the perf fixtures were unchanged and passed, so only the wasm bound moved (`f7ce0941`). No test, platform, job or
assertion was removed, and the 100bp relative limit is unchanged.

Run [48492576054](https://github.com/szTheory/schwaystation/actions/runs/48492576054) also confirmed the media
reproducibility test still failed only because the fixture revert had not taken; the proper revert (`ec43722e`) keeps
the frozen fixture and its historical baseline untouched. The final phase head is `b48e675a` (after the host frame-accounting fix and the media re-pin); its CI run
[48636104729](https://github.com/szTheory/schwaystation/actions/runs/48636104729) and Nightly run
[48635940393](https://github.com/szTheory/schwaystation/actions/runs/48635940393) both passed. The critical path was
`be32 (broad)` at 78m15s; the media and build lanes were not the longest.

## Observations

- The PR triggers both the CI and Nightly workflows because the phase changes `src/`, which the change classifier
  marks as needing the full-vector lane. That is designed coverage, not duplicate work to remove: the Nightly lane
  is where the full pinned vectors and the reference controls run.
- The hosted CI wall clock is dominated by the media and build lanes; the phase did not change their topology.
- Local incremental checks (affected suites plus the full workflow) caught every failure before the hosted run
  except the two exact producer bounds, which are hosted-only by design and now recorded from their producer.
