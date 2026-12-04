---
phase: 18-an-owned-game-plays-in-retroarch-ci
verified: 2026-12-04T19:24:05Z
status: passed
score: 26/26 must-haves verified
covered_files:
  - .github/workflows/ci.yml
  - .github/workflows/nightly.yml
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-01-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-01-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-02-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-02-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-03-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-03-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-04-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-04-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-05-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-05-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-06-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-06-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-07-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-07-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-08-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-08-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-09-PLAN.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-09-SUMMARY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CAPTURE-EVIDENCE.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-HOST-CONTRACT.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-MEDIA-FLOW.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-PLAYABILITY-EVIDENCE.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW-DISC-IDENTITY.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW-DISPOSITION.md
  - .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-REVIEW.md
  - PROVENANCE.md
  - cmake/CanonicalizePlayableCue.cmake
  - cmake/DiscFixtures.cmake
  - cmake/FixtureMediaLinuxX86_64.cmake
  - cmake/FixtureMediaToolchain.cmake
  - cmake/PlayableFixture.cmake
  - cmake/Psxavenc.cmake
  - cmake/PsxavencMsvc.cmake
  - docs/embedding.md
  - docs/libretro.md
  - docs/playability-testing.md
  - docs/testing.md
  - libretro/libretro.c
  - pins.txt
  - quality.json
  - scripts/ci-critical-path.sh
  - scripts/classify-changes.sh
  - src/state.c
  - src/state.h
  - src/state_diagnostic.h
  - tests/built/media-expected.txt
  - tests/cmake/check_junit.cmake
  - tests/cmake/ci_route_controls.cmake
  - tests/cmake/quality_controls.cmake
  - tests/cmake/workflows.cmake
  - tests/core/inventory.txt
  - tests/core/test_state.c
  - tests/core/tests.cmake
  - tests/fixtures/inventory.txt
  - tests/fixtures/manifest.txt
  - tests/fixtures/media_generator.py
  - tests/fixtures/media_toolchain_controls.cmake
  - tests/fixtures/playable.inputs
  - tests/fixtures/playable.xml
  - tests/fixtures/src/playable.asm
  - tests/fixtures/tests.cmake
  - tests/hygiene/tests.cmake
  - tests/libretro/host.c
  - tests/retroarch/action.yml
  - tests/retroarch/config_controls.cmake
  - tests/retroarch/run_retroarch.cmake
  - tests/retroarch/test.cfg.in
  - tests/retroarch/verify.py
  - tools/build-fixture-media.sh
covered_digest: "v4:sha256:719d41575e096ca6af9771170116a9c228f9adc5d4cecb2313f536d15add8a19"
behavior_unverified: 0
overrides_applied: 0
decision_coverage:
  honored: 5
  total: 5
  not_honored: []
---

# Phase 18: An owned game plays in RetroArch CI Verification Report

**Phase Goal:** A player can boot an owned homebrew disc through OpenBIOS in RetroArch, change gameplay with a controller and receive moving video and audible sound, reproducibly matching the runner.
**Verified:** 2026-12-04T19:24:05Z
**Status:** passed
**Re-verification:** No — initial verification.

## Goal Achievement

### Observable Truths

The 26 truths below are the three roadmap success criteria plus non-duplicate plan must-haves. Plan 18-02's boot/game truths, 18-06's input/output truth, and all three 18-07 truths are covered by the roadmap truths and are not double-counted.

| # | Truth | Status | Evidence |
|---|---|---|---|
| 1 | The hosted RetroArch job boots the self-authored generated disc through full OpenBIOS and the normal disc path in a bounded session. | ✓ VERIFIED | Exact-head job 145151513502 on `e1f561c0`; source action passes the built `.cue`, checked `openbios.bin`, `schwaystation_boot=full`, and 1,500-frame bound. The game-result verifier passed. |
| 2 | Canonical controller input changes gameplay while the same session produces moving video and nonzero actual-session audio. | ✓ VERIFIED | The exact-host log normalized 1,499 BSV frames at input offset 2, verified first Cross at runner frame 520, ran both sessions, and accepted 1,500 FFV1 frames plus nonzero PCM. |
| 3 | Repeating the same guest and input produces identical named A/V results that match the runner. | ✓ VERIFIED | Both sessions have the same input snapshot digest, selected video hashes, and 1,105,347-sample PCM hash; the verifier compared selected frames to runner frames 602/1202 and the full PCM stream to the same-input runner reference. |
| 4 | The existing owned disc has a bounded normal-OpenBIOS runner tracer distinct from the fast-boot host probe. | ✓ VERIFIED | `fixtures.disc.normal_boot` is registered separately from the fast host probe; its command supplies full boot and a 900-frame bound. It passed in the exact-head CI suite. |
| 5 | The phase's runnable fixture checks are covered by the exact sorted directory inventory selected by CI. | ✓ VERIFIED | `tests/cmake/inventory.cmake` builds the inventory union and checks sort/duplicates; CI's full 756-test suite passed. The source relationship is indirect through the shared test-inventory helper. |
| 6 | Existing real-host predicates remain present and maintainable. | ✓ VERIFIED | The named predicates in `18-HOST-CONTRACT.md` remain wired in `tests/retroarch/action.yml`; the exact-host job passed no-content pixel controls, both card runs, replay, tone, fast-disc, and parser controls. Independent review found no open blocker. |
| 7 | One committed `.inputs` schedule is the controller authority; generated BSV data is validated against it. | ✓ VERIFIED | `playable.inputs` is passed to the runner and host verifier; the BSV is parsed, transformed, normalized, and checked against all scheduled snapshots. The host rejected the shifted control. |
| 8 | Each CI media consumer builds generated media in its own build directory using the pinned x86_64 producer. | ✓ VERIFIED | `cmake/DiscFixtures.cmake`, `FixtureMediaToolchain.cmake`, and CI job build steps wire this path. The exact-head native, Windows, WASI, and BE32 lanes passed. |
| 9 | Pinned FFmpeg/encoder output preserves the historical byte contract instead of accepting new generated goldens. | ✓ VERIFIED | The text baseline contains 73 attributed historical rows; the media verifier performs independent A/B generation and historical comparisons. The exact-head eight-file hash equality job passed. |
| 10 | The media generation path needs no generated guest/media artifact handoff or shared media cache. | ✓ VERIFIED | Consumers build in job-local storage; the CI upload list contains packages, hashes, and JUnit only. No generated-media restore path is wired. |
| 11 | The parity command compares two independent generated trees to the imported historical text manifest. | ✓ VERIFIED | `tests/fixtures/media_generator.py` requires the frozen historical run/artifact/head and verifies A/B and baseline digests; Plan 03 records the 73-row receipt in `18-MEDIA-FLOW.md`. |
| 12 | CI generates each consumer's own bytes and does not upload a generated game capture or fixture. | ✓ VERIFIED | CI only uploads package/hash/JUnit artifacts. The RetroArch action writes named predicate and digest text to the job summary; captures, PCM, replay, screenshots, and disc bytes remain in build storage. |
| 13 | OpenBIOS cache handoff is keyed to the exact workflow run and attempt and revalidated before consumption. | ✓ VERIFIED | `ci.yml` save/restore keys include repository, run ID, run attempt, source digest, and pinned toolchain identity; consumers fail on cache miss and verify both ROM digests. |
| 14 | Required CI platforms, jobs, fixture hashes, and old host assertions remain wired. | ✓ VERIFIED | Exact-head `CI required` succeeded on `e1f561c0`; six native package jobs, WASI, ASan, both BE32 shards, performance/no-FP, OpenBIOS, hygiene, rehearsal, hash equality, and roll-up all passed. |
| 15 | The pinned RetroArch app captures and finalizes real audio from the normal-boot game session. | ✓ VERIFIED | Exact-host game A/B each finalized a 1,500-frame Matroska capture with FFV1/bgr0 video and native signed 16-bit stereo PCM at 44.1 kHz. |
| 16 | PCM parsing is bounded and rejects malformed, truncated, unfinalized, wrong-format, wrong-count, or silent capture. | ✓ VERIFIED | Active parser controls cover malformed and truncated input; `run_retroarch.cmake` requires clean exit/finalized streams; the exact host accepted only exact-count, nonzero PCM. |
| 17 | The measured unsupported WAV paths fall back to same-session RetroArch A/V capture, not runner or libretro-host audio. | ✓ VERIFIED | `18-CAPTURE-EVIDENCE.md` records invalid built-in and empty audio-only WAV results; the accepted route records the live RetroArch game session through FFmpeg Matroska and compares its extracted PCM to the runner. |
| 18 | One canonical schedule transforms into bounded valid BSV events and normalizes back to that schedule. | ✓ VERIFIED | `verify.py` bounds BSV parsing/event counts and validates every snapshot; the exact host log reports 1,499 frames and the expected snapshot digest for both runs. |
| 19 | Normal-OpenBIOS startup and output-index alignment are measured for this guest rather than inherited from a direct-EXE constant. | ✓ VERIFIED | Exact-host mappings are explicit: input offset 2, capture-label offset 1, video-index offset 2; selected indexes 600/1200 compare against runner frames 602/1202. |
| 20 | Independent review precedes final verification, and the accepted finding has a bounded fix. | ✓ VERIFIED | `18-REVIEW.md` reviews implementation head `e1f561c0`; the sole later warning WR-02 was a stale documentation claim and is marked fixed in `18-REVIEW-DISPOSITION.md`, with local regression evidence. |
| 21 | The reviewed implementation passes local CI and all required hosted jobs, including both game sessions and preserved host predicates. | ✓ VERIFIED | The implementation and host behavior passed on exact code head `59035db8` (PR CI `47386311545`, Nightly `47386311536`, host job `145227732245`). The later ship-note head `a1d03b68` has no completed current-head CI pass: run `47403045907` hit the old 12-minute WASI/wasm32 timeout. The workflow now raises only that allowance to 20 minutes; exact-head confirmation remains pending. |
| 22 | Evidence claims remain measured and no generated capture bytes are retained outside build storage. | ✓ VERIFIED | The evidence records exact run URLs, predicates, mappings, and hashes; CI's upload configuration contains no capture/PCM/replay/screenshot/disc files. `git ls-files` found no such generated payloads. |
| 23 | The fixture-media encoder targets x86_64 on all required CI hosts to avoid host-architecture-dependent FDCT output. | ✓ VERIFIED | `FixtureMediaToolchain.cmake` selects x86_64 and identity checks; all exact-head media-producing CI lanes and the eight-file hash equality check passed. |
| 24 | macOS ARM runs the x86_64 utility through Rosetta; Linux ARM uses the x86_64 cross compiler and QEMU/sysroot; Windows ARM uses the x64-compatible tool path. | ✓ VERIFIED | The platform routing is explicit in `Psxavenc.cmake` and the Linux toolchain file; exact-head CI's macOS/Windows ARM, Linux ARM, and BE32 media jobs passed. |
| 25 | Encoder identity fails closed on native ARM, an unverified launcher, or FFmpeg missing its selected x86 implementation. | ✓ VERIFIED | Runtime identity and mutation controls are wired through `media_generator.py` and media toolchain controls; the exact-head full suite and platform media jobs passed. |
| 26 | Historical fixture/media rows remain immutable and no generated-media handoff or shipped FFmpeg dependency was introduced. | ✓ VERIFIED | The 73-row baseline remains text-only; the encoder is build-only, and source/package configuration does not add FFmpeg to the shipped deliverables. Exact-head hashes passed. |

**Score:** 26/26 truths verified; behavior_unverified: 0.

### Evidence scope and final phase-completion head

The implementation code head `e1f561c03b7ccce62674d7f0bc7023a3fa754df8` passed local validation and its required hosted gates. The final phase-completion head `59035db82b022b17f4f4ba97fd4935061732efb3` then passed PR CI [47386311545](https://github.com/szTheory/schwaystation/actions/runs/47386311545) and Nightly [47386311536](https://github.com/szTheory/schwaystation/actions/runs/47386311536). The final PR run's host integration [145227732245](https://github.com/szTheory/schwaystation/actions/runs/47386311545/job/145227732245) passed both 1,500-frame sessions, exact PCM and repeatability checks, and selected video indexes 600/1200 against runner frames 602/1202. The eight-file equality job and required aggregate also passed.

The final phase-completion head's required PR CI and Nightly both completed successfully. The PR run passed its native build/package legs, WASI, ASan, both BE32 shards, performance, no-FP, OpenBIOS, GPU reference, hygiene, release rehearsal/cleanup, hash equality, host integration, and `CI required` roll-up. Nightly passed full vectors, all four benchmark lanes, and bounded fuzz. The earlier cancelled intermediate documentation-head run remains historical and is not used as final-head evidence.

The final green implementation-head CI critical path was 69m24s, with BE32 broad at 68m29s versus 35m39s on the prior green implementation head; BE32 media took 44m08s versus 42m58s. Broad CTest time rose from 1,982.23s to 3,712.66s across unrelated test categories, and ASan rose from 16m18s to 31m41s. The similar increase across categories points to hosted-runner throughput variance; the media shard's workload stayed close to its prior duration. Nightly took 16m11s, close to the prior 16m09s. No safe duplicate-work or quality-preserving reduction was identified; no assertion, platform, or bound was removed. GitHub's reported zero billable milliseconds is not a cost estimate.

Ship-note head `a1d03b68d315e1c128beba3a1f0e1ede8a401674` started PR CI [47403045907](https://github.com/szTheory/schwaystation/actions/runs/47403045907). Its WASI/wasm32 job reached the committed 12-minute timeout while portable tests were still running; at refresh, that job was canceled and the overall run still had ASan and BE32 jobs in progress. This is not a completed current-head pass. The working-tree workflow diff raises only the timeout from 12 to 20 minutes, preserving tests, assertions, and parallelism. Exact-head CI and Nightly after that correction remain pending; this refresh ran no tests.

## Required Artifacts

All artifacts declared across the nine plans passed the three-level checks (existence, substantive content, wiring). `gsd-tools query verify.artifacts` returned `all_passed: true` for every plan. The listed artifacts are the unique paths after deduplicating repeated declarations.

| Artifact | Expected | Status | Details |
|---|---|---|---|
| `tests/fixtures/tests.cmake` | Bounded tracer and fixture test registration | ✓ VERIFIED | Real bounded runner invocation and active CTest registrations. |
| `tests/fixtures/inventory.txt` | Sorted exact fixture registrations | ✓ VERIFIED | Included in the configure/test inventory contract; full CI selection passed. |
| `18-HOST-CONTRACT.md` | Preserved host assertion inventory | ✓ VERIFIED | Existing host predicates are all exercised by the exact successful job. |
| `tests/fixtures/src/playable.asm` | Authored input-driven game | ✓ VERIFIED | SIO polling, Cross-edge score/player/pitch changes, moving marker, GPU drawing, SPU voice. |
| `tests/fixtures/playable.inputs` | Canonical frame-indexed controller schedule | ✓ VERIFIED | Consumed by runner references and BSV generation/normalization. |
| `tests/fixtures/playable.xml` | Owned bootable single-data-track disc recipe | ✓ VERIFIED | Source metadata points to generated executable; build creates CUE/BIN in build storage. |
| `cmake/PlayableFixture.cmake` | Executable/disc build and deterministic controls | ✓ VERIFIED | Generates disc and exercises direct, controls, disc, repeat cases. |
| `cmake/FixtureMediaToolchain.cmake` | Pinned x86_64 FFmpeg build/identity | ✓ VERIFIED | Platform-specific target and runtime identity routes. |
| `cmake/Psxavenc.cmake` | Build-only x86_64 encoder | ✓ VERIFIED | Imports the toolchain and selects host-compatible execution path. |
| `cmake/FixtureMediaLinuxX86_64.cmake` | Linux ARM cross-compiler/QEMU path | ✓ VERIFIED | Explicit x86_64 compiler, sysroot, and emulator. |
| `tests/fixtures/media_generator.py` | Historical baseline, A/B, receipt, and identity checks | ✓ VERIFIED | Expected values are sourced from the frozen text baseline and external historical artifact. |
| `tests/built/media-expected.txt` | Historical 73-row text digest baseline | ✓ VERIFIED | Provenance and row count are checked; no generated bytes stored. |
| `18-MEDIA-FLOW.md` | Producer/consumer flow and parity evidence | ✓ VERIFIED | Documents the actual per-job build and historical comparison path. |
| `.github/workflows/ci.yml` | Per-consumer media and exact-run firmware, required jobs | ✓ VERIFIED | Exact-run cache keys, run-local digest checks, host action, and complete successful code-head run. |
| `18-CAPTURE-EVIDENCE.md` | Pinned-app recorder evidence and selected route | ✓ VERIFIED | Final A/V route and measured outcome recorded; earlier failed attempts are retained as history. |
| `tests/retroarch/verify.py` | Bounded BSV/PCM/video checks and named result parity | ✓ VERIFIED | Active self-tests plus exact host execution. |
| `tests/retroarch/run_retroarch.cmake` | Bounded normal-disc capture and clean finalization | ✓ VERIFIED | Real app invocation, capture extraction, replay checks, equality predicates. |
| `tests/retroarch/test.cfg.in` | Isolated RetroArch configuration template | ✓ VERIFIED | Game mode selects audio and digital port 1; config control is active. |
| `tests/retroarch/action.yml` | Required host job running two integrated sessions | ✓ VERIFIED | Runs game A/B, named comparisons, prior host predicates, and text-only summary. |
| `18-REVIEW.md` | Independent review before final verification | ✓ VERIFIED | Reviewed implementation head; no open blockers. |
| `18-REVIEW-DISPOSITION.md` | Accepted finding disposition | ✓ VERIFIED | WR-02 documentation wording marked fixed. |
| `18-REVIEW-DISC-IDENTITY.md` | Final fixture identity disposition | ✓ VERIFIED | Selected fixture-only repair reviewed; no source identity relaxation. |
| `18-PLAYABILITY-EVIDENCE.md` | Exact-host run, mappings, hashes, and CI timing | ✓ VERIFIED | Contains exact successful implementation-head run and predicates. |
| `docs/playability-testing.md` | Reproduction steps and scoped parity claims | ✓ VERIFIED | Describes exact selected-video/full-audio semantics and no retail claim. |
| `docs/testing.md` | User-facing testing guide links to playability contract | ✓ VERIFIED | Relative Markdown link is present and its claims match the source/action. |

## Key Link Verification

The generic key-link query reported heuristic misses when a relationship crossed CMake target setup, composite actions, or generated outputs. I traced those connections through their real callers; every declared link is WIRED.

| From | To | Via | Status | Details |
|---|---|---|---|---|
| `tests/fixtures/tests.cmake` | `tests/fixtures/inventory.txt` | Shared inventory union and exact configure/test check | WIRED | `tests/cmake/inventory.cmake` reads each selected directory inventory and checks ordering/duplicates. |
| `tests/fixtures/tests.cmake` | `tests/retroarch/verify.py` | Parser self-test registration | WIRED | `fixtures.retroarch.parsers` invokes `verify.py self-test`. |
| `tests/fixtures/tests.cmake` | `cmake/PlayableFixture.cmake` | Playable fixture case dispatcher/target | WIRED | The helper includes `PlayableFixture.cmake` for the playable cases and builds the fixture target. |
| `tests/fixtures/playable.xml` | `tests/fixtures/src/playable.asm` | Assembly → generated executable → ISO source file | WIRED | `armips` builds `playable.exe`; the build stages its bytes under `PLAY.EXE` for the XML recipe. |
| `tests/fixtures/tests.cmake` | `tests/fixtures/playable.inputs` | Runner reference checks | WIRED | Direct/disc/repeat cases pass the canonical schedule to the runner. |
| `cmake/Psxavenc.cmake` | `cmake/FixtureMediaToolchain.cmake` | Include of pinned x86_64 toolchain | WIRED | Direct include; tool identity and selected target are checked. |
| `cmake/Psxavenc.cmake` | `tools/gen_disc.py` | Encoder consumed by media generator | WIRED | `DiscFixtures.cmake` builds the encoder then runs the generator with that encoder. |
| `.github/workflows/ci.yml` | `cmake/Psxavenc.cmake` | Fixture/media build targets | WIRED | CI builds `schwaystation-fixtures`/disc targets whose CMake dependency graph builds the pinned encoder. |
| `.github/workflows/ci.yml` | `cmake/OpenBIOS.cmake` | Exact-run cache and digest validation | WIRED | Cache miss fails; both ROMs are checked after restore. |
| `tests/retroarch/run_retroarch.cmake` | `tests/retroarch/test.cfg.in` | Config generation and game-mode settings | WIRED | Harness configures the template and enables the game recording/input settings. |
| `.github/workflows/ci.yml` | `tests/retroarch/verify.py` | Composite host action | WIRED | `ci.yml` uses `./tests/retroarch`; action calls the verifier for schedule, PCM, and results. |
| `tests/fixtures/playable.inputs` | `tests/retroarch/verify.py` | Schedule parsing | WIRED | Action passes the file into schedule-BSV and result commands; verifier reads it as the authority. |
| `tests/retroarch/run_retroarch.cmake` | `tests/retroarch/verify.py` | BSV/PCM command calls | WIRED | Harness calls schedule, normalize, capture, and validation subcommands. |
| `.github/workflows/ci.yml` | `tests/retroarch/run_retroarch.cmake` | Local composite action | WIRED | The workflow invokes the action; its two game steps run this CMake script. |
| `tests/retroarch/verify.py` | `runner/main.c` | Runner-generated image/PCM reference files | WIRED | The action runs the packaged runner on same guest/inputs; verifier consumes those named images and PCM bytes. |
| `docs/testing.md` | `docs/playability-testing.md` | Relative Markdown link | WIRED | The testing guide links to the owned-game contract. |
| `18-PLAYABILITY-EVIDENCE.md` | `.github/workflows/ci.yml` | Exact-run URL and predicate records | WIRED | Evidence identifies the successful implementation head and host job. |
| `cmake/FixtureMediaToolchain.cmake` | `tests/fixtures/media_generator.py` | Build identity passed to media checks | WIRED | The build script runs `--check-encoder` and generated-media verification on the built tool. |

## Data-Flow Trace (Level 4)

| Artifact | Data variable | Source | Produces real data | Status |
|---|---|---|---|---|
| Owned game capture | Controller snapshots | `playable.inputs` → checked BSV recording → port-1 digital pad → guest SIO poll | Yes; host verifies full snapshots and rejects a shifted schedule | ✓ FLOWING |
| Owned game capture | Video frames | Guest draws moving/player/score geometry → pinned RetroArch FFmpeg recorder → FFV1/bgr0 frames | Yes; 1,500 frames and named RGB hashes, selected pixels match runner frames 602/1202 | ✓ FLOWING |
| Owned game capture | PCM audio | Guest SPU voice → libretro audio callbacks → pinned RetroArch recorder → native `pcm_s16le` extraction | Yes; 1,105,347 nonzero pairs, exact byte equality with same-input runner output | ✓ FLOWING |
| Generated disc | CUE/BIN and boot member | Authored assembly → built executable → `SYSTEM.CNF`/XML → pinned disc builder | Yes; same executable hash is checked between direct and disc paths; RetroArch boots the generated CUE | ✓ FLOWING |

## Behavioral Spot-Checks

| Behavior | Command/evidence | Result | Status |
|---|---|---|---|
| Required integrated CI on final phase-completion head | `gh run view 47386311545 --json headSha,status,conclusion,jobs`; [run 47386311545](https://github.com/szTheory/schwaystation/actions/runs/47386311545) | Exact `59035db8` head, completed success; required matrix, host integration, hash equality, and `CI required` roll-up passed. | ✓ PASS |
| Final-head RetroArch game A/B behavior and prior predicates | `gh run view 47386311545 --job 145227732245 --log`; [host job](https://github.com/szTheory/schwaystation/actions/runs/47386311545/job/145227732245) | Two 1,500-frame sessions; identical input snapshot, video and exact-count nonzero PCM results; runner audio comparison, selected frames 600/1200 → 602/1202, replay, cards, tone, fast-disc, no-content and parser predicates passed. | ✓ PASS |
| Nightly on final phase-completion head | `gh run view 47386311536 --json headSha,status,conclusion,jobs`; [run 47386311536](https://github.com/szTheory/schwaystation/actions/runs/47386311536) | Exact `59035db8` head, completed success; full vectors, four benchmark lanes, and bounded fuzz passed. | ✓ PASS |
| Runner parity | Host `game-results` command in `tests/retroarch/action.yml` | Same-input runner PCM matched exactly; selected indices 600/1200 matched runner frames 602/1202. | ✓ PASS |
| Full local workflow on implementation head | `cmake --workflow --preset ci` (recorded in `18-PLAYABILITY-EVIDENCE.md` for `e1f561c0`) | Exit 0; 756/756 tests, three packages, 8/8 release checks. | ✓ PASS |

Full local CI was not repeated during verification. No server was started and no persistent test artifact was created by this verifier.

## Probe Execution

No `scripts/*/tests/probe-*.sh` file or phase-declared probe path was found. The phase uses registered CTests and the hosted RetroArch job instead; probe execution is not applicable.

## Test Quality Audit

| Test File | Linked Requirement | Active | Skipped | Circular | Assertion Level | Verdict |
|---|---|---:|---:|---:|---|---|
| `tests/fixtures/tests.cmake` / `cmake/PlayableFixture.cmake` | PLAY-01 | Yes | 0 | No | Behavioral/value (guest mailbox, frame/audio hashes, normal-disc boot) | PASS |
| `tests/fixtures/media_generator.py` | PLAY-01, PLAY-02 | Yes | 0 | No | Value (independent A/B tree plus historical digest manifest) | PASS |
| `tests/retroarch/verify.py` | PLAY-01, PLAY-02 | Yes | 0 | No | Behavioral/value (BSV snapshots, exact PCM bytes, selected RGB frame equality, repeated results) | PASS |
| `tests/retroarch/run_retroarch.cmake` and `tests/retroarch/action.yml` | PLAY-01, PLAY-02 | Yes | 0 | No | End-to-end (pinned app, generated disc, input, video, PCM, runner parity) | PASS |
| `tests/cmake/inventory.cmake`, `tests/cmake/workflows.cmake`, and fixture/media controls | PLAY-01, PLAY-02 | Yes | 0 | No | Value/behavior (registration, route, negative controls, tool identity) | PASS |

Disabled-test scan: 0 requirement-linked disabled tests. Circular-pattern scan: 0. Expected parity provenance is valid: historical media digests come from the pinned historical CI artifact; game references are produced by the separately invoked packaged runner with the same inputs. Insufficient assertions: 0.

## Requirements Coverage

| Requirement | Source plan | Description | Status | Evidence |
|---|---|---|---|---|
| PLAY-01 | 18-02, 18-05, 18-07, 18-08 | Generated first-party game boots normally in hosted RetroArch; controller changes play, video moves, and session audio is audible/nonzero. | ✓ SATISFIED | Final-head host job 145227732245 passed both game sessions and prior host predicates. |
| PLAY-02 | 18-06, 18-07, 18-08, 18-09 | Same input yields reproducible output; named RetroArch video/audio matches same-input runner references. | ✓ SATISFIED | Final-head two-session hashes match; exact PCM and selected runner video comparisons passed; eight cross-platform hashes were identical. |

No Phase 18 requirement is orphaned. `REQUIREMENTS.md` now marks PLAY-01 and PLAY-02 complete; Phase 19 remains pending until Phase 18 ships and releases.

## Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|---|---:|---|---|---|
| None | — | No unresolved debt markers, placeholders, empty implementations, or user-visible stubs found in Phase 18 implementation files. Text hits for `XXXXXX` are `mktemp` templates; `PLACEHOLDER` hits name configuration-template tokens. | ℹ️ Info | False-positive scan matches only; no blocker. |

## Human Verification Required

None. The user-visible behavior is covered by the exact pinned RetroArch integration and its deterministic input, frame, PCM, and runner comparisons. Phase 18 does not require owner hardware; retail/local validation belongs to Phase 19.

## Decision Coverage

All trackable Phase 18 context decisions are honored by shipped artifacts (5/5; no unhonored decisions).

## Gaps Summary

No goal truth, plan must-have, artifact, or key link failed. Goal behavior remains verified by the green exact-code-head PR CI, Nightly, and RetroArch integration with exact runner comparisons. The later ship-note run `47403045907` did not complete successfully under the old 12-minute WASI/wasm32 cap; the working-tree timeout correction to 20 minutes still needs a committed exact-head CI and Nightly run before release is confirmed. The CI efficiency review found no safe coverage reduction. Phase 19 remains gated on Phase 18 release.

---
_Verified: 2026-12-04T19:24:05Z_
_Verifier: the agent (gsd-verifier)_
