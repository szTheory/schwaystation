# Plan 17-20 candidate source review

**Verdict:** Clean. The independent focused review found no blockers, warnings, or information findings.

## Frozen comparison

- Candidate topology: `c988896a3b776645c57aaa37be30dd8931269c25`.
- Fresh monolithic control: PR head `b0acf015ab14dce612af0dbed8ff90167c6b22bf`, base `7185b7ad9e6078070b8bbcecd9763fc0a497b894`, merge checkout `35db0713604ea41e01d21a0618c796c4d82438b3`.
- Normalized product, test, and media-generator source: `c5f56e06aaaf00aed5bfd112f9958a446d062f03`.
- Run: [PR CI 46387041731, attempt 1](https://github.com/szTheory/schwaystation/actions/runs/46387041731).
- Only `.github/workflows/ci.yml`, `scripts/ci-critical-path.sh`, `tests/cmake/quality_controls.cmake`, and `tests/cmake/workflows.cmake` were restored from the candidate reference. They compare byte-for-byte with that reference. Product, tests, tools, fixture, preset, pin, and other workload inputs remain those of the fresh control.

## Independent review

The read-only reviewer inspected the frozen four-file patch against the current normalized source and complete release-input route. Earlier review evidence was reused only for byte-identical portions; the interaction with the new deterministic media normalization and current full route was checked independently.

The workflow retains the complete 24-job route and every platform, release-input job, timeout, pin, and consumer. The three CTest selectors select exactly 694 unique portable names in disjoint broad/audio/movie sets of 692/1/1. Each shard emits its required JUnit artifact; `hash-equality` merges those reports and calls the unchanged inventory checker. Only the broad shard owns `hashes-be32`, and the existing eight-file comparison remains required. The shards download the same run-local `openbios-handoff` and `disc-media-handoff`; the workflow still verifies those inputs before use. The timing producer validates the exact required job identities and includes the longest shard path, report/hash consumer, other required paths, release rehearsal, and cleanup in its complete-DAG calculation.

No changed path introduces a new product endpoint, credential path, or trust boundary outside the planned report transport. No security finding was raised.

## Reproduced control and local evidence

The exact control run and all 11 relevant Actions artifacts were rechecked. Fresh Actions API metadata and local ZIP SHA-256 values agree for the OpenBIOS, media, monolithic JUnit, and eight platform/BE32 hash artifacts. The extracted control media and both OpenBIOS files match the digests recorded in `17-MEASUREMENT.md`. The original JUnit has 694 unique portable cases with no failures, errors, or skips, and the eight 124-row hash payloads are byte-identical.

| Check | Result |
| --- | --- |
| `ctest --preset ci --show-only=json-v1` plus exact-set/selector comparison with the preserved control inventory | Exit 0; 694 names, disjoint 692/1/1 partition. |
| `cmake -DJUNIT=<control-run>/extracted/be32-junit-monolithic/junit.xml -DINVENTORY=tests/inventory/ci.txt -DLABELS=portable -P tests/cmake/check_junit.cmake` | Exit 0; 694 tests ran once each. |
| `cmake -DROOT=$PWD -DBIN=<task-temp>/quality -P tests/cmake/quality_controls.cmake` | Exit 0; existing timing and negative controls passed. |
| `cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake` | Exit 0; current route and artifact bindings passed. |
| `cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | Exit 0; all 65 action pins passed. |
| `cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake` | Exit 0; all 26 timeout comments passed. |
| `cmake -DQUALITY=quality.json -P tests/cmake/quality.cmake` | Exit 0; registry and unchanged bounds passed. |
| `cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=4694 -P tests/cmake/line_budget.cmake` | Exit 0; 4,690 / 4,694 lines. |
| `cmake -DROOT=. -P tests/cmake/budgets.cmake` | Exit 0; `docs/testing.md` is 61,439 / 61,440 bytes. |
| `sh -n scripts/ci-critical-path.sh` | Exit 0. |
| `git diff --exit-code c988896a3b776645c57aaa37be30dd8931269c25 -- .github/workflows/ci.yml scripts/ci-critical-path.sh tests/cmake/quality_controls.cmake tests/cmake/workflows.cmake` | Exit 0; exact four-file candidate patch. |
| `git diff --exit-code c5f56e06aaaf00aed5bfd112f9958a446d062f03 b0acf015ab14dce612af0dbed8ff90167c6b22bf -- src tests tools` | Exit 0; product/test/tool source matches the deterministic source used by the control. |
| `git diff --check origin/main` | Exit 0. |
| `act --dryrun --container-architecture linux/arm64 --action-cache-path /private/tmp/schwaystation-phase17-plan15-act-cache-20261129 --platform ubuntu-26.04=catthehacker/ubuntu:act-latest --eventpath /private/tmp/schwaystation-phase17-plan15-preflight-20261129-0320/pull_request.json --workflows .github/workflows/ci.yml --json pull_request` | Exit 0; sanitized `pull_request` routing parsed. |

Act dry-run validates routing only. It does not establish GitHub-hosted image/tool identity, PowerPC/QEMU execution, artifact transport, permissions, RetroArch, rehearsal/cleanup, or timing; those remain hosted gates for the candidate run.

The exact control measured 4,170 seconds with fingerprint `2a9cc84acba2877641259091dd859ddb646cc4e8a93bcb3d53d92eb54d5461fe`, above the unchanged 3,293-second ceiling. This control qualifies as the complete input reference but does not support a bound change or topology decision. Candidate retention remains conditional on byte/tool equality, complete preserved coverage, a strictly shorter full DAG, and a candidate producer result inside the unchanged 2,249–3,293-second interval.

## Measured disposition

The frozen candidate passed its exact hosted comparison on [PR CI run 46406715785](https://github.com/szTheory/schwaystation/actions/runs/46406715785): all 24 required jobs succeeded and the original media, OpenBIOS, 694 test cases, hash manifests, and hosted image/tools matched the control. The complete-DAG producer measured 2,128 seconds against the control's 4,170 seconds, but the unchanged quality comparator rejected 2,128 as 121 seconds below the 2,249-second floor. The source reviewer found no issue; the split is rejected solely because it is outside the required interval. The monolithic topology is restored, TODO-052 stays pending, and `quality.json` remains unchanged.
