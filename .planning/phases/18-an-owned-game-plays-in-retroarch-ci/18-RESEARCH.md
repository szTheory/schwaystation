# Phase 18: An owned game plays in RetroArch CI - Research

**Researched:** 2026-11-30
**Domain:** Self-authored PS-EXE/disc fixtures, OpenBIOS boot, deterministic runner inputs, RetroArch BSV replay and A/V comparison
**Confidence:** MEDIUM

**Budget update (2026-12-01):** The owner reviewed the line cap after the Plan 05 route was measured. The baseline
is 300 lines, Plan 05 alone is estimated at 341–346 after in-place consolidation, and Plans 05–07 are estimated
at 400–480. Keep the sibling-derived guard against unbounded host-test growth, but use a 600-line ceiling
(480 lines plus 25% iteration headroom). Retain all assertions and keep all host logic counted under
`tests/retroarch/`; do not minify or relocate it. This supersedes the original D-05 300-line/no-increase clause.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

#### Integrated game fixture
- **D-01:** Add a dedicated, self-authored playable guest and generated bootable disc. Keep `disc_boot` as its existing CD-ROM/MDEC probe so game behavior does not weaken or replace its focused coverage.

#### Input and deterministic replay
- **D-02:** Use one canonical frame-indexed runner `.inputs` schedule as the authority for both runner and RetroArch runs. Verify that the recorded RetroArch BSV input events normalize to this schedule, including the startup/frame offset, rather than treating a binary movie or independently authored schedule as the source of truth.
- **D-03:** Prove integrated behavior in each bounded RetroArch run: normal disc boot, input-driven gameplay, changing video, and non-silent audio must all occur together. Run the same guest and schedule again to establish repeatability; compare named RetroArch video and audio outputs against the runner's results. Separate subsystem probes do not satisfy this phase.

#### Audio evidence
- **D-04:** Prefer RetroArch 1.22.2's built-in WAV recording path for audio captured from the actual integrated game session. Verify recorder availability and clean finalization; parse WAV chunks and compare/hash the raw PCM payload, not container metadata, and require nonzero audio samples. Retain only the digest and predicate result; generated recordings stay in build storage.

#### Asset, CI, and test budgets
- **D-05 (revised 2026-12-01):** Commit self-authored source and manifest entries only. Build the disc and other binary outputs in CI build storage, never upload them as artifacts, and use OpenBIOS without a Sony BIOS. Keep all real-host RetroArch test code under `tests/retroarch/` and within the 600-line ceiling derived from the estimated Phase 18 scope plus 25% iteration headroom; retain all checks and do not minify or relocate logic. Review and ratchet the measured total at milestone ship. Avoid repository-check changes unless they prevent a named recurring fault; if a change under `scripts/*.sh`, `tests/cmake/*.cmake`, or `.githooks/*` is required, declare Phase 18's absolute line ceiling in `REQUIREMENTS.md` before Plan 1.

### the agent's Discretion
- Choose the smallest game loop, graphics, sound, and thresholds that visibly and audibly demonstrate the acceptance criteria; keep all claims tied to measured predicates.
- Reuse the pinned fixture tools and established runner/RetroArch paths. Research exact frame alignment, BSV decoding, WAV parsing, guest startup bounds, and CI wiring before implementation.
- Split plans so each is estimated at no more than 30 minutes. Plan 1 establishes the CMake skeleton and per-directory test inventories; later plans can run in parallel only when they share neither an inventory nor a header.

### Reviewed Todos
- Reviewed all 28 results from `todo.match-phase 18`; none belongs in this phase. The closest match, TODO-028 (exception-loop progress heuristic), is explicitly bound to a Phase 4 COP0 edit or a compatibility-ledger status-7 game that is still running; this self-authored Phase 18 fixture does not meet that trigger. The remaining matches concern unrelated core semantics, test infrastructure, release policy, or workflow maintenance and are deferred to their first-caller phases.

### Deferred Ideas (OUT OF SCOPE)
- TODO-028 remains bound to its specified Phase 4 COP0 or compatibility-ledger trigger; it is not activated by this homebrew fixture.
- The other 27 lexical todo matches remain with their own first-caller phases; no unrelated core, policy, or workflow task is pulled into Phase 18.
- Phase 19 retail title selection and owner-machine testing remain a later owner-only boundary.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| PLAY-01 | A self-authored, generated bootable disc reaches an interactive homebrew game through the normal OpenBIOS handoff in the hosted RetroArch job; within one session, scripted controller input changes gameplay, the picture changes over time, and audible output is present. | Existing armips fixture and mkpsxiso disc path; normal OpenBIOS boot; integrated bounded RetroArch session with schedule-driven gameplay, video and captured PCM predicates. |
| PLAY-02 | Replaying the same homebrew input sequence produces deterministic output, and named RetroArch video/audio results agree with the runner's reference for the same guest and inputs. | Canonical `.inputs` runner references, BSV normalization/replay, named screenshot/PCM outputs, repeat-run and runner comparisons. |
</phase_requirements>

## Summary

Build a new assembly guest and bootable disc through the existing fixture pipeline; do not repurpose `disc_boot`, whose current role is a focused CD-ROM/MDEC test. The smallest credible game should combine patterns already present in the repository: digital-pad polling and input-triggered pixel changes from `pad_counter.asm`, per-vblank moving pixels from `gpu_motion.asm`, and the authored SPU setup/sample pattern from `spu_tone.asm`. Keep its guest, `SYSTEM.CNF`, XML and media sources owned and listed; the assembler, OpenBIOS and generated disc outputs remain build products. [VERIFIED: tests/fixtures/src/pad_counter.asm:1-5,46-100; tests/fixtures/src/gpu_motion.asm:1-5,57-73; tests/fixtures/src/spu_tone.asm:1-4,23-100; ASSET_POLICY.md:38-44,65-71]

The hard integration work is host orchestration, not another emulator dependency. `schwaystation-run` already accepts a disc and frame-indexed `.inputs` file and exposes frame/audio outputs, while the current RetroArch harness records and edits BSV for a direct-EXE probe and separately boots `disc_boot`. The new proof must join these paths in one bounded, repeatable, normal OpenBIOS disc run, derive host input from the canonical schedule, account for the BSV startup offset, and compare named video and raw PCM outputs. The current three files under `tests/retroarch/` consume the full 300-line baseline; the revised 600-line ceiling accommodates the measured additions while preserving all checks in the counted files. [VERIFIED: runner/main.c:159-179,2254-2311; tests/retroarch/run_retroarch.cmake:24-64; revised docs/testing.md:585-598,739-760]

One research risk remains open: the pinned RetroArch source contains a built-in `record_wav` driver and a finalization path, but source presence alone does not establish that the shipped macOS app has usable recording enabled or that the emitted file is valid RIFF/WAVE. Source review also exposes a suspicious header-width implementation. The first implementation check should be a bounded capture/finalization/parser proof in the hosted job, with the D-04 fallback decision left explicit if that evidence fails. Separately, D-05's no-artifact rule conflicts with current cross-job Actions artifact handoffs for OpenBIOS/media and fixture executables; planning must reconcile the flow without uploading this phase's guest/disc/recording. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c] [VERIFIED: .github/workflows/ci.yml:323-331,418-425,505-526,804-831; ASSET_POLICY.md:65-71]

**Primary recommendation:** Add an independent `game` fixture/disc, derive RetroArch replay inputs from one `.inputs` schedule, and make the integrated real-host check produce two identical named A/V results that match runner references; implement within the revised 600-line counted budget and resolve the CI artifact-policy flow.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Guest game loop and PS-EXE | Browser / Client | — | The PS-EXE itself polls emulated controller hardware, updates game state, draws through GP0 and starts the SPU; it owns gameplay behavior. [VERIFIED: tests/fixtures/src/pad_counter.asm:46-100; tests/fixtures/src/spu_tone.asm:23-100] |
| Disc image build and boot handoff | API / Backend | Database / Storage | CMake fixture build produces the disc in build storage; RetroArch/OpenBIOS and the core consume the image through the disc interface. [VERIFIED: cmake/DiscFixtures.cmake:55-83,114-131; .planning/preparation/PSXDEV-EXTRACTS.md:158-165] |
| Canonical input schedule and reference hashes | API / Backend | — | The runner parses `.inputs`, applies each event before the guest frame, and hashes native audio; it is the reference producer. [VERIFIED: runner/inputs.c:172-250,485-509; runner/main.c:2254-2311] |
| BSV recording/replay and A/V capture | Browser / Client | API / Backend | RetroArch drives the libretro core, records BSV and captures screenshot/audio; the test-side parser normalizes and compares artifacts. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/input/bsv/bsvmovie.c; https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c] |

## Standard Stack

### Core

| Library / tool | Version or pin | Purpose | Why standard |
|---|---|---|---|
| armips | commit `62adab4ef30d` | Assemble the self-authored MIPS-I PS-EXE guest. | Existing fixture helper already invokes the digest-pinned build and writes into the build tree. The pin line reads 'armips 62adab4ef30d'. [VERIFIED: pins.txt:87-90; tests/fixtures/tests.cmake:536-551] |
| mkpsxiso | v2.30, commit `54fb1644ed87` | Create a bootable disc image from owned XML and guest content. | It is the pinned tool used by the established `disc_boot` image path. The pin line begins 'mkpsxiso 54fb1644ed87'. [VERIFIED: pins.txt:91-101; cmake/DiscFixtures.cmake:114-131] |
| OpenBIOS | nugget commit `9db6d88d23c4` | Normal BIOS-like disc boot in the hosted RetroArch run. | Project decision identifies this MIT build as the CI stand-in and keeps Sony BIOS out; use normal ROM build rather than `BOOT_MODE=fast`, which skips the shell. The workflow declares 'OPENBIOS_PIN: 9db6d88d23c4da7a39b1a4b9729f1e5fff80dec9'. [VERIFIED: .planning/preparation/DECISIONS.md:106-110; .planning/preparation/PSXDEV-EXTRACTS.md:158-165; .github/workflows/ci.yml:274-276] |
| RetroArch | 1.22.2 pinned macOS universal Metal DMG | Host the built core and run bounded disc sessions, BSV, screenshots and audio capture. | This is the actual tested host pin, not a substitute emulator; the pin line reads 'retroarch-dmg 1.22.2' and the workflow checks the bundle version. [VERIFIED: pins.txt:15-17; .github/workflows/ci.yml:804-852] |
| `schwaystation-run` | current project build | Run the same disc and canonical inputs for frame/audio references. | Existing runner supports `--bios`, `--disc`, `--inputs`, `--frames`, `--png`, `--hash`, and `--hash-audio`. [VERIFIED: runner/main.c:151-180] |
| Python standard library | CI `python3` | Bounded BSV/WAV/image parsing and normalized predicate checks. | `tests/retroarch/verify.py` already uses standard-library `struct`, `pathlib`, `tempfile`; Python's `wave` module can decode PCM WAV chunks without a new package. [VERIFIED: tests/retroarch/verify.py:1-14; CITED: https://docs.python.org/3/library/wave.html] |

### Supporting

| Tool | Purpose | When to use |
|---|---|---|
| CMake fixture helpers | Build guest/disc artifacts into the CI build directory, then register fixture inventories/tests. | Extend the existing fixture target path for a second guest and independently named disc; leave `disc_boot` intact. [VERIFIED: tests/fixtures/tests.cmake:536-551,570-598; cmake/DiscFixtures.cmake:55-83,114-131] |
| `sips` and Python BMP parser | Strip metadata/convert screenshots and compare decoded pixels. | Existing macOS job uses `sips` then the bounded parser to compare exact 256x240 runner/RetroArch images. [VERIFIED: .github/workflows/ci.yml:901-907,928-938; tests/retroarch/verify.py:20-66] |
| RetroArch BSV format v2 | Record/replay the actual host's frame-indexed libretro input events. | Use it only as host evidence/replay input; decode it and compare normalized events against the authoritative `.inputs` schedule. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/input/bsv/bsvmovie.h; https://github.com/libretro/RetroArch/blob/v1.22.2/input/bsv/bsvmovie.c] |

### Alternatives Considered

| Instead of | Could use | Tradeoff |
|---|---|---|
| Another external game engine / package | Hand-authored armips assembly using existing guest patterns | No dependency or embedded runtime/licensing surface, and the guest is small and self-authored; assembly increases low-level fixture authoring effort but matches this repository's fixture path. [VERIFIED: ASSET_POLICY.md:38-44; pins.txt:87-90] |
| Fast OpenBIOS disc boot | Normal OpenBIOS ROM boot from the generated disc | `BOOT_MODE=fast` is documented as skipping the shell and booting CD directly; using it would not prove the requested normal handoff. The ordinary configured ROM path has more startup frames to bound. [VERIFIED: .planning/preparation/PSXDEV-EXTRACTS.md:158-165] |
| Separate input file authored for RetroArch | BSV generated or transformed from canonical `.inputs`, then decoded and normalized back for equality | A second schedule would permit the runner and host to test different inputs; transformation must include and verify the known host startup/frame offset. The current 59/60 direct-content offset is not established for OpenBIOS-disc startup. [VERIFIED: .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CONTEXT.md; docs/testing.md:739-758] |
| New WAV parser package | Python standard-library `wave` plus explicit bounded chunk checks if the built-in output is compatible | Standard library avoids a dependency; however `wave` parsing should only begin after raw RIFF chunk bounds and WAV format predicates pass, since the pinned recorder source has a possible structure-width issue. [CITED: https://docs.python.org/3/library/wave.html; https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c] |

**Installation:** No game engine or input/image/BSV/WAV parser package. The planning resolution for source-based media reconstruction makes the encoder's existing build-only FFmpeg dependency explicit and pins the build-only FFmpeg 8.0.3 source/config closure and targets its x86_64 FDCT path across all consumers; Plan 18-09 establishes the host launchers and Plan 18-03 records the verified archive identity and final unchanged-output parity before Plan 18-04. This closure never links into deliverables. Host availability, build compatibility and parity remain execution checks, not research evidence. [PLANNING DECISION: 18-03-PLAN.md; existing encoder dependency: cmake/Psxavenc.cmake]

## Package Legitimacy Audit

No npm/pip/cargo package installation is planned. Reuse pinned fixture tools and Python standard library. Plan 18-03 pins the existing build-only FFmpeg dependency at the official 8.0.3 source release, with GPL/nonfree/version3/autodetected external components disabled, and verifies its archive/license/configuration before building. Plan 18-09 selects x86_64 across hosts to preserve the frozen FDCT output. The official license guidance supports an LGPL configuration without GPL/nonfree components; this is a configuration choice, not proof of a particular binary's license or output parity. [Official FFmpeg license guidance](https://ffmpeg.org/legal.html), [official release archive](https://ffmpeg.org/releases/ffmpeg-8.0.3.tar.xz). No tool, library or fixture bytes are uploaded or added to product archives.

## Project Constraints (from AGENTS.md)

- Preserve the three deliverables (C library, runner, libretro core); no window, audio-device, or input-device code enters them. This phase's audio recording and input scripting belong in the RetroArch test host. [VERIFIED: AGENTS.md:8-11,26-27]
- Keep the core deterministic, integer-only, per-instance, and bounded; this fixture phase should not weaken emulator behavior or create a special unbounded game path. [VERIFIED: AGENTS.md:32-36]
- Reuse permissively licensed material only; do not open prohibited emulator source. This guest is first-party, and OpenBIOS is the settled MIT CI stand-in. [VERIFIED: AGENTS.md:20-25; .planning/preparation/DECISIONS.md:106-110]
- Commit only owned, manifest-listed fixtures; no Sony BIOS, commercial disc data, generated executable, generated disc image, recording, or screenshot should be committed. [VERIFIED: AGENTS.md:28-31; ASSET_POLICY.md:17-44,65-71]
- Do not include personal paths, e-mail addresses, or names; commits use GitHub noreply identity and the repository hygiene hook. [VERIFIED: AGENTS.md:28-31]
- Every behavior change must have a `cmake --workflow --preset ci` test. Keep the README short and user-facing; test/CI detail belongs in `docs/`. [VERIFIED: AGENTS.md:37-39]
- Original planning constraint (2026-11-30): keep all `tests/retroarch/*` at or under 300 lines and preserve current checks. This was superseded on 2026-12-01 by the measured 600-line ceiling recorded above. Host logic remains counted in this directory and no checks are dropped. [VERIFIED: original AGENTS.md:47-54; docs/testing.md:575-589; revised Phase 18 D-05]
- Avoid adding gates not named by a requirement. Plan 1 creates the CMake skeleton and per-directory inventories; later plans parallelize only when inventories and headers are independent; split work estimated over 30 minutes. [VERIFIED: AGENTS.md:47-54,80-82]
- Keep source style small and plain; authored hardware comments explain what the hardware does and cite a document or preparation section. Do not put planning IDs or other emulator identifiers in source, test names, or user docs. [VERIFIED: AGENTS.md:138-147]
- Use automation for repeatable verification, not owner manual checks. When a one-off check has no recurring value, record its command and exit status; checks valuable for recurring regression belong in CI. [VERIFIED: AGENTS.md:40-46]
- Do not add attempt quotas or ceremonies, and do not turn a harness assertion into a release gate beyond the test itself. [VERIFIED: AGENTS.md:55-59]
- Keep public pins verifiable; use public commit pins rather than sibling working trees. Record phase runtime/model in STATE.md and follow `.planning/AUTONOMOUS.md`; stop at the verify/ship boundary. [VERIFIED: AGENTS.md:60-77,84-85]
- CI changes must preserve all required jobs/platforms/assertions. Before long hosted runs, check inputs, output counts, selectors, inventories and budget totals; use `act --dryrun` for routing if it adds coverage, and record hosted-only conditions. [VERIFIED: AGENTS.md:98-117]
- Capture run evidence as command, exit status and URL, not a committed log. Do not repeat a green full suite just for bookkeeping. [VERIFIED: AGENTS.md:73-74,126-128]
- Work on the phase branch already selected by the orchestrator; phase commit policy requires a Conventional Commit identity and prohibits committing on `main` when a remote exists. [VERIFIED: AGENTS.md:60-72]

## Architecture Patterns

### System Architecture Diagram

```mermaid
flowchart LR
  S[Canonical frame-indexed .inputs] -->|runner parser| R[Runner + same guest/disc]
  S -->|derive host event stream| B[RetroArch BSV replay]
  A[Owned guest assembly] --> E[Build-only PS-EXE]
  X[Owned disc XML and SYSTEM.CNF] --> D[Generated bootable disc]
  E --> D
  O[Normal OpenBIOS ROM] --> H[RetroArch + libretro core]
  D --> H
  B --> H
  H --> V[Named screenshot frames]
  H --> W[WAV capture -> checked raw PCM]
  R --> RV[Runner video/audio references]
  V --> C[Repeat and runner comparisons]
  W --> C
  RV --> C
```

The diagram separates fixture construction, guest execution, host input, and evidence collection. The verification must follow the disc path through OpenBIOS; starting the game as direct content would bypass the phase's boot requirement. [VERIFIED: .planning/ROADMAP.md:91-99; .github/workflows/ci.yml:920-938]

### Recommended Project Structure

```text
tests/fixtures/
├── src/<owned-game>.asm       # authored game executable source
├── <owned-game>.cnf            # boot executable path on the generated disc
└── <owned-game>.xml            # image layout
tests/retroarch/
├── run_retroarch.cmake         # bounded host invocation (within the counted 600-line total)
├── verify.py                   # counted BSV, image, and PCM predicates
└── test.cfg.in                 # host config; enable recording only for integrated run
```

Names above are illustrative; preserve existing directories and add manifest entries for source/XML/CNF under the fixture policy. Build the `.exe`, disc image, captured movie, screenshots and recording under `build/`. [VERIFIED: tests/fixtures/tests.cmake:536-551; ASSET_POLICY.md:38-44,65-71]

### Fixture and inventory integration

`tests/fixtures/tests.cmake` defines the existing `schway__fixture` builder, calls it for `pad_counter.exe`, `spu_tone.exe` and other guests, then includes `cmake/DiscFixtures.cmake`; the per-directory inventory is `tests/fixtures/inventory.txt`, and `tests/inventory/ci.txt` selects the `fixtures` directory. Add the new fixture test name in sorted inventory order if CTest coverage is registered. The hosted `retroarch` job is a standalone workflow job and is not a `tests/inventory/ci.txt` directory; its test code is governed separately by the current 600-line budget. Keep an inventory check as part of the CI validation rather than inventing a second selector. [VERIFIED: tests/fixtures/tests.cmake:536-598; tests/fixtures/inventory.txt:1-5; tests/inventory/ci.txt:1-14; tests/cmake/inventory.cmake:1-34; .github/workflows/ci.yml:797-805]

### Pattern 1: Small authored interactive guest

**What:** Use a deterministic frame loop which initializes the display/SPU, polls digital SIO0 at a consistent vblank, changes a visible primitive or background when a scheduled button edge occurs, and continuously produces a short authored tone. Existing fixtures provide the low-level starting patterns: `pad_counter` demonstrates pad polling and input-caused GP0/DMA drawing; `gpu_motion` draws a new pixel each vblank; `spu_tone` demonstrates authored BRR upload and SPU voice setup. [VERIFIED: tests/fixtures/src/pad_counter.asm:46-100; tests/fixtures/src/gpu_motion.asm:1-5,57-73; tests/fixtures/src/spu_tone.asm:23-100]

**When to use:** This Phase 18 fixture must satisfy input, changing video, and audio in a normal disc session without third-party runtime bytes. Keep game rules and visual/audio predicates simple enough to compare across runner and libretro. [VERIFIED: ASSET_POLICY.md:38-44; .planning/REQUIREMENTS.md:37-40]

**Implementation shape:** Reuse the existing armips fixture function and add a dedicated disc configuration; do not replace or mutate `disc_boot`. [VERIFIED: tests/fixtures/tests.cmake:536-551; cmake/DiscFixtures.cmake:73-83,114-131]

### Pattern 2: One input authority, two execution paths

**What:** The `.inputs` file defines all frame changes. Run it through `schwaystation-run` for references; produce the RetroArch BSV event stream from that source (or generate expected normalized events from it), decode the recorded/replayed movie, map host event groups to runner frame numbers, then fail on any difference. Existing direct-content replay starts with one startup content frame: the synchronous task queue restores checkpoint frame 1 and preloads group 1, so frontend frame limits 59/60 correspond to guest frames 59/60. Do not assume this offset transfers to a disc/OpenBIOS start; measure it with the integrated content. [VERIFIED: docs/testing.md:739-758; .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CONTEXT.md]

**When to use:** Any parity claim between host input and runner input. The runner applies scheduled inputs before each frame and hashes audio after each completed frame. [VERIFIED: runner/main.c:2254-2311]

**Example:**

```text
1 p1=digital:.:128,128,128,128 p2=.
60 p1=digital:X:128,128,128,128 p2=.
```

These lines reproduce the existing `pad_counter` example schedule and illustrate the `.inputs` grammar; they are not the new game's acceptance schedule. The new game's frame choices and release event must be selected from measured behavior. [VERIFIED: .github/workflows/ci.yml:894-895; runner/main.c:179-180; runner/inputs.c:56-104,129-162]

### Pattern 3: WAV is transient; PCM is the evidence

**What:** Prefer the pinned RetroArch built-in recording path for the same actual game run, finalize on normal bounded shutdown, validate bounded RIFF chunks/PCM format, hash only raw PCM bytes, require at least one nonzero PCM sample, and retain only digest and predicate status. Python `wave` supports uncompressed PCM and exposes format/frame metadata and raw `readframes()` bytes. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c; https://github.com/libretro/RetroArch/blob/v1.22.2/record/record_driver.c; https://docs.python.org/3/library/wave.html]

**Source caveat:** Pinned source registers `record_wav`; its writer passes the callback's PCM bytes to the file write path, and its finalizer patches RIFF/data lengths then closes the file. Recording initialization supplies two channels and the core sample rate; recording deinit invokes the finalizer but ignores its boolean result. The WAV header uses 5-byte arrays for tags that are four-character RIFF/WAVE chunk IDs and assigns the u32 `bps` field via a 16-bit swap helper. [ASSUMED] These source details may yield an invalid RIFF container, but that is an inference, not a measured DMG capture result. A real capture, normal-shutdown finalization, and parser check are required before relying on this path. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c; https://github.com/libretro/RetroArch/blob/v1.22.2/record/record_driver.c; https://github.com/libretro/RetroArch/blob/v1.22.2/audio/audio_driver.c]

## Don't Hand-Roll

| Problem | Don't build | Use instead | Why |
|---|---|---|---|
| PS-EXE and disc authoring/build | A new game engine, SDK runtime, or unpinned compiler chain | Existing armips fixture function and mkpsxiso-generated fixture disc | It keeps all game bytes self-authored, reproducible, and on the established own-fixture path. [VERIFIED: tests/fixtures/tests.cmake:536-551; cmake/DiscFixtures.cmake:114-131; ASSET_POLICY.md:38-44] |
| Runner input scheduling | A second independently maintained input schedule | One `.inputs` file interpreted for runner and transformed/validated for RetroArch BSV | It is an explicit locked decision, and runner applies scheduled events before each frame. [VERIFIED: .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CONTEXT.md; runner/main.c:2254-2276] |
| Screenshot/BMP comparison | New image dependency or pixel comparator | Existing bounded `verify.py` BMP decode/compare functions | It already normalizes BMP row order/channel format and requires dimensions/pixels to match. [VERIFIED: tests/retroarch/verify.py:20-66] |
| WAV decoder dependency | Third-party parser package | Python standard-library `wave`, wrapped by explicit file-size, chunk, format, and payload-length bounds | The runtime already uses Python; the standard library exposes PCM frames. The source-derived recorder-format caveat still requires an actual capture before relying on it. [CITED: https://docs.python.org/3/library/wave.html; https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c] |

**Key insight:** Reuse reduces both license and parity risk. The game can be authored from tiny existing hardware patterns; the hard part is proving the exact same input and A/V result across two execution paths, including RetroArch's startup frame and recording finalization. [VERIFIED: tests/fixtures/src/pad_counter.asm:46-100; tests/fixtures/src/spu_tone.asm:23-100; docs/testing.md:739-758]

## Common Pitfalls

### Pitfall 1: Treating the direct-content BSV offset as the disc offset

**What goes wrong:** Input events land one or more game frames early/late after the full OpenBIOS disc startup, so runner and RetroArch see different gameplay. **Why:** Existing 59/60 mapping was reasoned for direct `pad_counter.exe` content and its queued replay startup only. **How to avoid:** Derive a schedule-to-BSV transform from `.inputs`; decode the actual replay and compare normalized frame events; measure and assert the integrated run's startup offset. **Warning signs:** A screenshot changes one frame later than the runner, or BSV parsing passes only hard-coded 59-frame movies. [VERIFIED: docs/testing.md:739-758; tests/retroarch/verify.py:9-14,104-152]

### Pitfall 2: Satisfying each A/V predicate in a different run

**What goes wrong:** A disc boot screenshot, a direct-content audio tone, and a separate controller probe all pass, while the game never emits the requested integrated behavior. **Why:** Current workflow separates those checks. **How to avoid:** Each bounded run of the new disc must independently prove normal OpenBIOS boot, scheduled input changes game state, changing picture, and nonzero PCM; then repeat the same guest/schedule and compare named outputs to runner reference. **Warning signs:** The game guest or `.inputs` file differs between boot, audio, or replay steps. [VERIFIED: .github/workflows/ci.yml:877-938; .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CONTEXT.md]

### Pitfall 3: Assuming built-in recorder means valid finalized WAV

**What goes wrong:** The test hashes a truncated/malformed container, includes header or padding bytes, or reports audio despite silence. **Why:** Registration and callback presence do not prove finalization or correct WAV header bytes. **How to avoid:** Make RetroArch exit normally at the bound; require the recording file, final RIFF/data chunk bounds, PCM codec/channel/bit-depth expectations, exact data length, and nonzero samples; hash only raw PCM. Do not upload the raw recording. **Warning signs:** RIFF sizes exceed EOF, chunks overlap/truncate, WAV parser rejects the file, output file appears before shutdown but is not repaired on exit, PCM is all zero. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c; https://github.com/libretro/RetroArch/blob/v1.22.2/record/record_driver.c] [VERIFIED: .planning/phases/18-an-owned-game-plays-in-retroarch-ci/18-CONTEXT.md]

### Pitfall 4: Moving code to get under the real-host cap

**What goes wrong:** The apparent `tests/retroarch` line count fits while test logic is moved to another path. **Why:** The budget explicitly counts all files under `tests/retroarch/*`, and the project keeps host gate logic in that counted path. **How to avoid:** Keep all real-host test code within its counted files, measure the total before/after, retain every current check, and refactor/fold rather than relocate. **Warning signs:** A new helper outside `tests/retroarch`, or total exceeds the revised 600-line ceiling. [VERIFIED: docs/testing.md:585-598; revised AGENTS.md:47-54]

### Pitfall 5: Uploading generated guest evidence as CI handoff

**What goes wrong:** Generated executables, disc images or recordings escape build storage through workflow artifacts. **Why:** Existing cross-job handoffs upload OpenBIOS binaries, media and fixture executables, while D-05 says generated outputs must never be artifacts. **How to avoid:** Plan an explicit workflow topology/policy reconciliation before wiring the game; keep phase-owned game/disc/movie/WAV/screenshots in the job's build directory and do not add them to upload paths. **Warning signs:** A broad `build/fixtures/**` upload or a new job requiring the generated game/disc from a preceding job. [VERIFIED: .github/workflows/ci.yml:323-331,505-526,815-832,942-962; ASSET_POLICY.md:65-71; D-05 in CONTEXT.md]

## Code Examples

### Run the same disc/input schedule through the runner

```sh
schwaystation-run \
  --bios "$OPENBIOS" --disc "$DISC" --boot full \
  --frames "$FRAME_BOUND" --inputs "$INPUTS" \
  --png "$FRAME_BOUND:$RUNNER_PNG" --hash --hash-audio
```

The runner synopsis contains the exact option text `--bios FILE --disc FILE [--boot full|fast]`, `--frames N`, `--inputs FILE`, `--png N:FILE`, `--hash`, and `--hash-audio`; the example flags are from this declared usage. The uppercase shell variables are placeholders for the existing build outputs and canonical schedule; choose bounds from observed guest startup/loop behavior. [VERIFIED: runner/main.c:151-180]

### Extract PCM after validating the finalized WAV

```python
import wave

with wave.open(str(path), "rb") as wav:
    assert wav.getcomptype() == "NONE"
    pcm = wav.readframes(wav.getnframes())
    expected = wav.getnframes() * wav.getnchannels() * wav.getsampwidth()
    assert len(pcm) == expected
    assert any(pcm)
```

This illustrates the Python standard-library PCM read path; the implementation should additionally bound file and chunk sizes before allocation, check the expected channel/sample format, and hash `pcm` rather than WAV metadata. `wave` handles uncompressed PCM only. [CITED: https://docs.python.org/3/library/wave.html]

## State of the Art

| Old/current approach | Phase 18 approach | When changed | Impact |
|---|---|---|---|
| Direct EXE BSV test validates a one-button event; `disc_boot` separately compares a boot frame | One canonical schedule drives an interactive owned disc through normal OpenBIOS; each repeated integrated session validates input, video and audio | Phase 18 | Covers the end-to-end playability gap, but requires a new frame mapping and bundled A/V evidence. [VERIFIED: .github/workflows/ci.yml:877-938; .planning/ROADMAP.md:91-99] |
| Screenshot-only host output | Named screenshot and WAV raw-PCM output, each compared against same guest/schedule runner references | Phase 18 | Makes audible content and determinism observable; recorder's actual DMG output format is still unverified. [VERIFIED: runner/main.c:1590-1647; D-04 in CONTEXT.md; CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c] |

**Deprecated/outdated:** Do not treat the existing `59/60` direct-content BSV frame offset or separate `spu_tone` session as satisfying the new disc-playability requirement; neither establishes the integrated disc session's input/audio result. [VERIFIED: docs/testing.md:739-760; .planning/REQUIREMENTS.md:37-40]

## Assumptions Log

| # | Claim | Section | Risk if wrong |
|---|---|---|---|
| A1 | [ASSUMED] The built-in recorder in the pinned macOS DMG is enabled and produces a usable WAV when configured through CLI/config in this job. | Summary; Pattern 3 | High: the preferred audio capture path may need a materially different implementation. This must be proven by a bounded capture; source registration alone is not enough. |
| A2 | [ASSUMED] A small assembly guest can start its loop promptly enough after normal OpenBIOS CD boot for two repeat runs inside the current five-minute RetroArch job; the current workflow states `timeout-minutes: 5`. | Pattern 1; Common Pitfalls | Medium: startup frame bound and CI timing might require job-flow adjustments. [VERIFIED: .github/workflows/ci.yml:808-810] |
| A3 | [INVALIDATED 2026-12-01] The original 300-line cap could fit the integrated BSV, WAV and game assertions after refactoring. | Budget update above | The measured 400–480 line scope exceeds that cap; owner-approved ceiling is now 600, with every check retained and counted. |
| A4 | [ASSUMED] The existing cross-job workflow can be reconciled with D-05's artifact restriction without using uploaded binary artifacts for Phase 18 outputs. | Summary; Common Pitfalls | High: current workflow depends on cross-job artifact handoffs. |
| A5 | [ASSUMED] The source-observed WAV header widths/swap may cause malformed RIFF/WAVE structure. | Pattern 3 | High: this would invalidate parsing and hash comparison of the preferred capture path; only a pinned-DMG capture and parser can resolve it. |

## Open Questions (RESOLVED)

All four questions below are resolved as planning decisions, not runtime findings. No RetroArch capture, startup/frame offset, final harness size or native FFmpeg/media parity has been measured in this revision. The named probes remain acceptance-blocking; a failed or absent result cannot be replaced with a report marker.

1. **Does pinned RetroArch 1.22.2's bundled macOS DMG produce a well-formed, finalized WAV for the integrated run?**
   - **RESOLVED — planning route:** Plan 18-05 first measures the actual app's bounded WAV capture, clean exit/final lengths, exact native sample format/count and nonzero PCM. Prefer strict standard WAV decoding; if only the measured pinned nonstandard container is produced, use its separately named strict exact-layout PCM decoder with mutation controls. Otherwise use the same app's lossless FFmpeg recorder. That early run also proves unified lossless video/PCM capture for Plan 18-07. If a validated actual-session audio/unified capture route is absent, Plan 18-05 remains incomplete and downstream acceptance stops. Source registration and this resolution marker prove neither availability nor valid output.
   - What we know: v1.22.2 registers `record_wav`; its driver writes WAV-like headers, raw callback bytes and patches RIFF/data lengths at finalize, and the record-deinit event calls finalize. [CITED: https://github.com/libretro/RetroArch/blob/v1.22.2/record/record_driver.c; https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c]
   - What's unclear: whether that output is enabled in the pinned build, whether a config/CLI switch is required, and whether the header-width behavior yields a valid PCM RIFF file after normal shutdown.
   - Recommendation: first bounded hosted implementation slice must capture and parse a file from the actual integrated session; fail on invalid finalization or silence. If invalid, stop and resolve a supported capture route before claiming D-04.

2. **What is the BSV frame offset after normal OpenBIOS disc startup?**
   - **RESOLVED — planning route:** Plan 18-06 derives replay solely from the canonical .inputs and measures the normal-ROM guest/disc frame and native-sample mapping with actual BSV events, guest progress and a one-frame shifted control. No numeric offset is selected here and the direct-EXE constant is not reused. The joint Plan 18-06/07 hosted probe must establish exact frame/sample offsets and reject the shifted input before any game-results or phase acceptance; missing measurement is blocking.
   - What we know: the direct-content replay has one pre-replay content frame and the known mapping only applies with threaded data runloop disabled. [VERIFIED: docs/testing.md:739-758]
   - What's unclear: disc boot adds OpenBIOS and CD boot frames, and no existing integrated game/BVS measurement establishes event-to-game-frame alignment.
   - Recommendation: have the canonical `.inputs` be the only schedule input, then emit/record and decode BSV against it and assert normalization for the integrated boot path; do not reuse the direct-content constant blindly.

3. **How can the hosted CI graph satisfy D-05 without its current binary artifact handoffs?**
   - **RESOLVED — planning route:** Plans 18-03/04 require each job to rebuild guest/media in its own build storage using pinned psxavenc and the same FFmpeg 8.0.3 LGPL-only source/config closure, with Plan 18-09 selecting x86_64 across host architectures; an installed different libav is rejected. Before Plan 18-04 changes routing, Plan 18-03 must prove unchanged-producer/historical reference parity. Every hosted consumer and the existing eight-lane hash path subsequently remain gating; historical hashes never change to admit a new tool output. OpenBIOS alone uses the existing permitted cache allowance with exact repository/run/attempt/source/pin key, no restore prefix and digest checks. Service-managed retention/eviction handles residual cache bytes; the key prevents cross-run consumption. No deletion API, cleanup job or actions:write permission is required. Product build archives remain allowed; generated guests/media/movies/frames/PCM are never artifact handoffs.
   - What we know: the Linux `openbios` job uploads OpenBIOS and media handoff artifacts; the macOS RetroArch job downloads those plus fixture executable artifacts before running. [VERIFIED: .github/workflows/ci.yml:323-331,815-832; ASSET_POLICY.md:65-71]
   - What's unclear: the lowest-cost permitted topology for cross-OS OpenBIOS/media dependencies when Actions artifact handoffs are prohibited by the phase decision.
   - Recommendation: resolve as an explicit plan dependency before adding game outputs. Keep generated game/disc/audio outputs local to the RetroArch job; don't silently widen the artifact policy or omit the existing required host checks.

4. **Can the real-host implementation fit the total line cap while preserving old checks?**
   - **RESOLVED — owner-approved budget update:** Keep all host code counted under `tests/retroarch/` and retain every assertion. Set the current ceiling to 600 lines, based on the 400–480 line Plans 05–07 estimate plus 25% iteration headroom; the test gate rejects 601 lines. Do not minify or relocate code to satisfy the ceiling. Record the actual count at milestone ship and ratchet to that measured need.
   - What we know: the baseline is 300 lines; measured estimates put Plan 05 at 341–346 and Plans 05–07 at 400–480 lines after available in-place consolidation. [VERIFIED: Plan 05 sizing review, 2026-12-01]
   - What's unclear: the final implementation's exact counted total until Plans 05–07 land.
   - Recommendation: keep all existing assertions under the revised 600-line ceiling, which adds 25% headroom over the high estimate; record the actual count and ratchet at milestone ship. [VERIFIED: owner-approved D-05 update in CONTEXT.md]

## Environment Availability

| Dependency | Required by | Available | Version | Fallback |
|---|---|---|---|---|
| CMake | Fixture configuration and CI workflow | ✓ `[VERIFIED: cmake --version]` | 4.4.3 | CI uses pinned workflow presets. |
| Ninja | Local generator | ✓ `[VERIFIED: ninja --version]` | 1.13.2 | CMake-supported generator in CI. |
| Python 3 | Existing RetroArch parser and fixture generation | ✓ `[VERIFIED: python3 --version]` | 3.15.2 | CI runner `python3`. |
| armips | PS-EXE fixture build | ✗ on current PATH `[VERIFIED: command -v armips]` | — | Existing digest-pinned CMake fetch/build. |
| mkpsxiso | Generated bootable disc | ✗ on current PATH `[VERIFIED: command -v mkpsxiso]` | — | Existing digest-pinned CMake fetch/build. |
| RetroArch | Real-host test | ✗ on current PATH `[VERIFIED: command -v RetroArch]` | — | Hosted macOS job fetches and verifies pinned 1.22.2 DMG. |

**Missing dependencies with no fallback:** None for the planned hosted workflow; armips, mkpsxiso and RetroArch are supplied by existing pinned CI paths. No tests or hosted CI were run during research. [VERIFIED: pins.txt:15-17,87-101; .github/workflows/ci.yml:843-852]

## Security Domain

`security_enforcement` is explicitly `false` in `.planning/config.json` (the JSON source contains the key/value pair `"security_enforcement": false`); per the phase research contract, ASVS mapping is omitted for this phase. Fixture/disc parsers still remain bounded according to existing project policy. [VERIFIED: .planning/config.json:37-42; AGENTS.md:32-36]

## Sources

### Primary (HIGH confidence)

- Repository source of truth: `.planning/ROADMAP.md`, `.planning/REQUIREMENTS.md`, `18-CONTEXT.md`, `AGENTS.md`, `.planning/AUTONOMOUS.md`, `.planning/LESSONS.md`, `.planning/preparation/README.md`, `.planning/preparation/DECISIONS.md`, `.planning/preparation/CONFORMANCE.md`, `.planning/preparation/PSXDEV-EXTRACTS.md`, `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md`, `.planning/preparation/HOSTS-AND-INTEGRATION.md`, `.planning/preparation/ENGINEERING.md`, `ASSET_POLICY.md`, `PROVENANCE.md` — phase contract, settled choices, fixtures, host and asset policies.
- Local implementation: `tests/fixtures/`, `cmake/DiscFixtures.cmake`, `runner/`, `tests/retroarch/`, `.github/workflows/ci.yml`, `pins.txt`, `docs/testing.md` — build, input, replay, comparison, pins, CI and budget behavior.
### Secondary (MEDIUM confidence)

- RetroArch v1.22.2 BSV implementation: https://github.com/libretro/RetroArch/blob/v1.22.2/input/bsv/bsvmovie.h and https://github.com/libretro/RetroArch/blob/v1.22.2/input/bsv/bsvmovie.c — replay header and input event format.
- RetroArch v1.22.2 WAV implementation: https://github.com/libretro/RetroArch/blob/v1.22.2/record/drivers/record_wav.c and https://github.com/libretro/RetroArch/blob/v1.22.2/record/record_driver.c — header, callbacks, registration and finalization paths.
- Python `wave` official documentation: https://docs.python.org/3/library/wave.html — PCM-only parser behavior and frame APIs.
- RetroArch v1.22.2 manual: https://github.com/libretro/RetroArch/blob/v1.22.2/docs/retroarch.6 — command-line movie capture/playback options.

### Tertiary (LOW confidence)

- None relied upon. External behavior claims above were checked against pinned upstream source/docs; unmeasured runtime behavior remains in Assumptions Log.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — tool pins and local build paths were read from repository source of truth.
- Architecture: MEDIUM — local execution paths are verified; the full integrated game run is not implemented or measured.
- Pitfalls: MEDIUM — frame mapping and line/artifact constraints are documented; pinned WAV output validity and full-disc offset remain unmeasured.

**Research date:** 2026-11-30
**Valid until:** 2026-12-30 for repository architecture and pins; recheck before implementation if CI pin or upstream RetroArch version changes.
**Validation Architecture:** skipped because `.planning/config.json` contains the exact JSON pair `"nyquist_validation": false`. [VERIFIED: .planning/config.json:37-42]
