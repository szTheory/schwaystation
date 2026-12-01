# Phase 18 execution coverage and dependencies

Planning runtime: Codex / OpenGSD 1.23.0; typed gsd-planner, actual model ID not exposed. Calibration returned factor 1, no samples, confidence low. Discovery uses the current Phase 18 research and existing CMake/runner/host patterns; implementation probes resolve the explicitly unmeasured shipped-app and native-tool details. No implementation or product tests ran during planning. Security enforcement and Nyquist validation are disabled by project configuration; no threat model, validation scaffolding or new repository checker is added.

| Plan | Wave | Needs | Creates | Checkpoint | Active estimate |
|---|---:|---|---|---|---:|
| 18-01 | 1 | Existing built normal OpenBIOS/disc path | CMake/inventory tracer, counted parser controls, old-host assertion inventory | No | 27 min |
| 18-02 | 2 | 18-01 registrations/contracts | Dedicated playable guest/disc and canonical runner references | No | 29 min |
| 18-03 | 2 | 18-01 preservation contract | Native media dependency closure and reproducible local generation commands | No | 29 min |
| 18-04 | 3 | 18-02 guest target, 18-03 native generation | Policy-compliant full consumer workflow and evidence routing | No | 28 min |
| 18-05 | 4 | 18-04 permitted host inputs | Early actual-app capture/finalization proof and strict native-PCM route | No | 29 min |
| 18-06 | 5 | 18-05 proven capture, 18-02 schedule | Canonical BSV transform/normalization and shift-sensitive timeline mapping | No | 28 min |
| 18-07 | 6 | 18-06 mapped replay | Two unified game sessions, video motion, native PCM and exact runner parity | No | 28 min |
| 18-08 | 7 | 18-07 complete implementation | Independent source review, final local/hosted evidence and testing docs | No | 28 min |

Plans 02 and 03 share neither source files, inventories nor headers. Both frontmatters explicitly declare their intentional build/ci verification coupling with coupling_justified and shared_verification_resource. Plan 03 native tool work uses isolated build/phase18-media-tools; the orchestrator waits until both Wave 2 writers finish source edits, then gives exactly one executor at a time the shared build/ci configure/build/test tree. Independent source and isolated tool work can proceed concurrently; shared verification cannot. All later counted-harness/workflow/inventory edits are sequential. No plan switches branch. Existing config, prompt/stash files and user services are outside ownership. The estimates are active work; an attributable hosted wait is preserved and resumed, never duplicated or converted into an owner approval. Split materially larger implementation from fresh evidence.

## Multi-source coverage audit

| Source | ID | Feature or constraint | Plans | Status |
|---|---|---|---|---|
| GOAL | — | Normal-OpenBIOS owned-disc gameplay, input response, moving picture, sound and reproducible runner match | 02, 05–08 | COVERED |
| GOAL | criterion 1 | Hosted normal ROM/disc-access path reaches real dedicated gameplay within finite bounds | 01–02, 04–08 | COVERED |
| GOAL | criterion 2 | Each accepted session has input-driven gameplay, changing captured video and actual nonzero audio together | 05–08 | COVERED |
| GOAL | criterion 3 | Same guest/schedule repeats identical named video/audio results and equals runner references | 02, 06–08 | COVERED |
| REQ | PLAY-01 | Integrated self-authored hosted game session | 01–08 | COVERED |
| REQ | PLAY-02 | Deterministic replay and named actual-host/runner video/audio parity | 02–08 | COVERED |
| CONTEXT | D-01 | Dedicated authored game/disc; preserve disc_boot CD-ROM/MDEC coverage | 01–02, 04, 08 | COVERED |
| CONTEXT | D-02 | One canonical .inputs; normalize actual host records and measure startup offset | 02, 06–08 | COVERED |
| CONTEXT | D-03 | Complete predicates per bounded run; repeat and compare named runner results | 02, 05–08 | COVERED |
| CONTEXT | D-04 | Prefer actual pinned-app WAV; prove availability/finalization; bounded PCM parsing, nonzero samples, payload hashes only | 05, 07–08 | COVERED |
| CONTEXT | D-05 | Source-only fixtures, build-storage outputs, no uploads, OpenBIOS only, 300-line cap and conditional repository ceiling | 01–08 | COVERED |
| RESEARCH | guest | Small deterministic vblank game reuses authored pad/GPU/SPU patterns and mailbox judgement | 02 | COVERED |
| RESEARCH | tools | Pinned armips/mkpsxiso/OpenBIOS/RetroArch; no game engine, parser package or shipped dependency | 02–05 | COVERED |
| RESEARCH | native media parity | Exact FFmpeg 7.1.1 LGPL source/config on every native producer, unchanged-baseline parity blocks Plan 04 and historical hashes remain frozen | 03–04, 08 | COVERED |
| RESEARCH | media flow | Replace all guest/media/capture Actions artifacts with local production; exact-run OpenBIOS cache alone | 03–04, 08 | COVERED |
| RESEARCH | capture uncertainty | Source registration is insufficient; early actual DMG capture, strict RIFF checks and explicit exact-format/lossless-recorder fallback | 05 | COVERED |
| RESEARCH | captured motion | Final-only screenshots cannot establish within-session motion; unified lossless actual-app video/PCM capture supplies multiple frames | 07 | COVERED |
| RESEARCH | startup | Disc boot is distinct from direct-EXE 59/60 mapping; assert frame/sample mapping and shifted controls | 06–08 | COVERED |
| RESEARCH | PCM | Native integer signed-16 stereo 44,100 Hz, exact sample counts, no silence trimming/resampling/tolerance/container hashes | 02, 05–08 | COVERED |
| RESEARCH | parsing | Preserve bounded BMP decode and strict BSV structure; keep new host logic/controls in counted directory | 01, 05–08 | COVERED |
| RESEARCH | budgets | Exact inventories, scaled finite tests, fixture/image caps, 300 total host lines, unchanged repository-check inventory | 01–08 | COVERED |
| RESEARCH | CI | All prior jobs/platforms/predicates, cheap preflight, act routing caveats, measured five-minute host timeout | 03–08 | COVERED |
| RESEARCH | evidence | Named digest/predicate text only; command/status/URL; no committed logs or owner manual checks | 04–08 | COVERED |
| RESEARCH | review | Independent source review and accepted repairs precede final local/hosted phase verification | 05, 08 | COVERED |

Exclusions: the 28 reviewed unrelated todos, Phase 19 retail identity/BIOS/disc/hardware work, broad accuracy/compatibility campaigns and all explicitly deferred ideas. No omitted phase requirement or decision is treated as deferred.

## Artifacts this phase produces

New committed implementation paths: `tests/fixtures/src/playable.asm`, `tests/fixtures/playable.inputs`, `tests/fixtures/playable.xml`, `cmake/PlayableFixture.cmake`, `cmake/FixtureMediaToolchain.cmake`, `docs/playability-testing.md`. Existing modified paths are exhaustively declared in each plan frontmatter. No `scripts/*.sh`, `tests/cmake/*.cmake` or `.githooks/*` modification is planned; therefore no Phase 18 repository-check ceiling is added. If a necessary checker edit is discovered, declare an absolute ceiling in REQUIREMENTS before Plan 01 resumes and amend the plan with its named recurring fault; no incidental gate work is authorized.

New target: `schwaystation-playable-fixture`. New CMake function: `schway__fixture_media_dependencies`. New pin key: `ffmpeg-fixture-7.1.1`, with its official archive/source digest measured by Plan 03 and one common LGPL-only option list; arbitrary installed libav versions/configurations are rejected. New guest labels: `playable_entry`, `playable_frame`, `playable_poll`, `playable_draw`, `playable_sound`, `playable_mailbox`. New fixture script cases: `disc_normal_boot`, `playable_direct`, `playable_controls`, `playable_disc`, `playable_repeat`; parser/mapping/output cases call counted Python self-tests. New CTest names: `fixtures.disc.normal_boot`, `fixtures.retroarch.parsers`, `fixtures.playable.direct`, `fixtures.playable.controls`, `fixtures.playable.disc`, `fixtures.playable.repeat`, `fixtures.playable.input_mapping`, `fixtures.playable.output_controls`. These enter the existing fixtures per-directory inventory, already selected by ci.

New counted Python functions: `pcm_capture`, conditionally `pinned_pcm_capture` only after measured exact-layout evidence, `schedule_bsv`, `normalize_bsv`, `game_results`. New counted CLI modes: `self-test`, `capture-audio`, `schedule-bsv`, `normalize-bsv`, `game-results`. New counted CMake modes: `game-capture`, `game`. Keep any additional private implementation helper names enumerated in the producing summary; no public C symbol or format changes are planned.

Build-only outputs: native pinned encoders/dependency closure; `fixtures/playable/PLAY.EXE`, `SYSTEM.CNF`, `playable.bin`, `playable.cue`; locally regenerated `cdda.wav`, `movie.str`, `xa.xa`, `media.sha256`; OpenBIOS normal/fast ROMs in the sole exact-run cache; neutral seed/canonical BSVs and checkpoints, PNG/BMP/RGB frames, WAV/PCM/lossless game-session captures, cards/states/logs under task-owned run directories. None is an Actions artifact or release member. Product archives remain allowed product inputs. Retained hosted text outputs are only `game-results.sha256` and `game-predicates.txt`, plus existing permitted named hashes/required summaries. The exact-run firmware cache is never reused outside the producing run/attempt and expires through service-managed retention/eviction; no deletion API, cleanup job or actions:write permission is added.

New planning/evidence paths: `18-PLAN-AUDIT.md`, `18-HOST-CONTRACT.md`, `18-MEDIA-FLOW.md`, `18-CAPTURE-EVIDENCE.md`, `18-REVIEW.md`, `18-PLAYABILITY-EVIDENCE.md`, numbered plans and summaries. Evidence is command/status/run URL and named facts, never committed logs or captures. Source review precedes final phase verification. Existing orchestration owns STATE runtime/model records, independent plan checking, phase verification and authorized ship/release.

## Feasibility probes and stop conditions

The four research questions are marked RESOLVED only for their planning routes. Runtime evidence is still absent: Plan 03's fixed source/config must match the unchanged producer/historical baseline before Plan 04; Plan 05 must prove actual audio finalization and unified lossless video/PCM before it completes; Plan 06's actual frame/sample mapping and shifted-control probe must pass in the joint Plan 06/07 hosted run before accepted game results; every counted-harness edit must pass the unchanged 300-line gate with all old assertions. The released RetroArch app's bundled recorder is measured separately and is not assumed to use the pinned native extraction-tool libav. A failed actual probe triggers a diagnosed bounded repair with new evidence; it never authorizes a media artifact/cache exception, dropping an old check, increasing 300 lines, using another audio host, weakening equality or silently omitting within-session motion. If the released pinned app cannot supply validated unified video/audio capture, report that precise measured external blocker. No routine owner question or risk acceptance is planned.

## Checker revision validation

The revision changes planning/research only. Every one of the 17 runnable automated command bodies carries a validate-only shell-syntax marker produced after bash -n succeeds on that exact body. These markers establish shell syntax only; they do not claim builds, CTest, hosted CI, capture availability, alignment, byte parity or budgets have passed. Plan frontmatter/structure and all five locked-decision coverage checks are rerun before committing the revision. Runtime: Codex / OpenGSD 1.23.0, typed gsd-planner; exact model ID unavailable. No STATE/config/prompt file is modified by this revision.
