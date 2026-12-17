# Cross-project lessons — dispositions (2026-12-17)

Source: `CROSS-PROJECT-LESSONS.md`, a 2026-12-16 read-only snapshot of the owner's sibling emulators. Every
claim was re-checked against this repository's code on 2026-12-17 by four independent audits (compatibility and
accuracy; performance, input and device; CI and release; process and structure) plus one adversarial pass. The
snapshot was wrong or stale in several places; those are marked.

Verdicts: **adopted** (a check or change exists or is now planned), **declined** (dated, with the reason),
**not applicable**.

## Adopted — the real gaps

| # | Item | What closes it | Where |
|---|---|---|---|
| 1, 2 | Sweep many programs; diagnose in a fix-free step | A local-only `scripts/compat-sweep.sh`: one process per program, timeout, throwaway save dir, a ladder `refused(reason) > admitted > video > non-uniform > audio > input > playable` and a first-fault histogram. Counts only, never in CI | todo 071 |
| 7, 8 | Audio properties, not just PCM equality | One `spu.audio.properties` case: DC offset bounded, clipped-sample fraction at a documented bound, exactly zero at zero volume, peak non-decreasing across the volume range | todo 072 |
| 9 | A layout change without a version bump must fail | Pin a SHA-256 of the ordered visitor field list `(name, width, count)` to the state format; changing it without moving `SCHWAY__STATE_FORMAT` fails | todo 072 |
| 11 | Gate on a real-time multiple | Nothing asserts the core runs at 60 Hz on any named host. The nightly bench reports `p50_us` with no threshold | todo 073 |
| 16 | Pull-request CI is Linux only | Owner decision; the eight edits are enumerated in todo 074 | todo 074 |
| 22 | Track the test-to-source share | Measured **1.26x** over the real v4.0 range (`v0.19.0..HEAD`: 4,209 source, 5,314 test). Add one measured line to each milestone closeout | todo 075 |
| 24 | A failed device run creates scheduled work and a failing test | Three real Steam Deck failures sit as dormant seeds (`SEED-261211-deck-cd-stalls`, `-frogger-black-audio`, `-ridge-racer-pacing`); each needs a trigger phase and one failing fixture-based regression | todo 075 |
| 28 | A remote for planning | `.planning/` is tracked in the **public** repo on all six branches; it moves to a private nested repo (STEP 0) | in flight |

## Adopted because already true — nothing to change

| # | Item | Evidence |
|---|---|---|
| 3 | Suspect your own strictness | Unbuilt accesses read 0 and writes drop without faulting, counted per device with the last PC (`src/bus.c:375-388`, `:632-646`) |
| 4 | External pinned conformance suite with a no-lost-pass ratchet | Three pinned suites (R3000 vectors, GTE hardware cases, GPU captures) plus `scripts/compat-ratchet.sh:11-45` |
| 5 | The judge cannot weaken its own gate | The ratchet verifies the protected base SHA and copies the base's own judge (`ci.yml:429-435`) |
| 13 | Press-to-frame in the same call | Cross returned at poll 60, expected at frame 60 and not 59, plus a run-ahead offset control (`tests/libretro/host.c:6657-6675`, `tests/retroarch/run_retroarch.cmake:196-223`) |
| 14 | A real frontend, judged from capture | Pinned RetroArch 1.22.2 plays the packaged core; A/V judged from capture with negative controls (`tests/retroarch/`) |
| 15 | Test the artifact a user installs | Archive members, packaged `.info`, install line with a byte-flipped refusal, 18-archive release gate (`tests/cmake/archive_contents.cmake`, `scripts/publish.sh:24-47`) |
| 17 | Time per test before caches | Measured; `be32` rebalanced from 85 to 44 minutes this milestone |
| 18 | Fail-closed classifier, one always-run required job | `scripts/classify-changes.sh`; `ci-required` has `if: always()`; no trigger-level `paths:` anywhere |
| 21 | Timeouts from measured runs | Every `timeout-minutes` carries `2 x <measured> (N samples)` and a run URL, enforced by `workflows.cmake:125-130` |
| 26 | Reproduce locally before asking the owner | `AGENTS.md` rule 6; `.planning/AUTONOMOUS.md` requires local producers first |
| 27 | Gates independent of machine load | Scaled timeouts (3/8/5) and an instruction-count perf gate with a same-run base; `ci.critical_path_s` is the exception and is tracked by todo 053 |

## Declined

| # | Item | Why |
|---|---|---|
| 6 | Diff a black title against a working control | **2026-12-17** — no black title exists. The counting half (`--trace iohist`) is built and ready; re-adopt the moment a title fails to boot |
| 7 (oracle half) | Compare audio once against an independent source | **2026-12-17** — no permitted source has a silicon PCM capture; self-authored regression is the honest ceiling here, and the properties in todo 072 are the substitute |
| 12 (power proxy) | Core CPU time per guest second on a handheld | **2026-12-17** — no named target device class exists; a proxy measured on hosted runners would be invented evidence. The hot-path half is already true: hashing is after the loop and `--bench` times only `schway_run_frame` |
| 25 (residual) | No evidence machinery needing its own evidence | **2026-12-17** — mostly landed: exact pins became bands on 2026-12-15 and `quality_controls.cmake:482` rejects exact pairs. The workload fingerprint is still hand-refreshed and every bound change still appends prose to `reasons`; folded into todo 053 rather than duplicated |

## Not applicable

| # | Item | Why |
|---|---|---|
| 10 (one exception) | A planted failure for every checker | 48 self-tests exist and `noTestsAction: error` is set on every preset. The one exception, `apply-repo-settings.sh --check`, needs live admin credentials — identity-bound, so it stays an owner-run one-shot |
| 13 (frontend half) | Hotkey chords and quit in the frontend | Host-owned; rule 2 forbids input-device code in the deliverables |

## The finding that matters most, and it is not in the file

The snapshot's first "check this" item is right, and worse than stated: **the main-push duplicate-proof reuse has
never fired.** `scripts/main-ci-proof.sh:159` selects candidate runs through `.pull_requests[]`, and after a merge
GitHub returns an empty array, so the lookup fails `run_ambiguous` every time. Verified live on two merges; the
control fixture models a populated array, so it cannot catch this.

The cost: every push to `main` runs the full matrix even when the pull request already proved the same tree — and
tonight alone that was several 70-minute runs. Fixing it is the cheapest large win available and is todo 076.
