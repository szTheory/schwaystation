# Phase 18: An owned game plays in RetroArch CI - Context

**Gathered:** 2026-11-30
**Status:** Ready for planning

<domain>
## Phase Boundary

This phase proves one integrated hosted RetroArch session for a self-authored, generated homebrew disc: normal OpenBIOS handoff and disc access reach interactive gameplay; scripted controller input changes the game; video changes over time; and audio is present. A repeated run of the same guest and input schedule must produce deterministic named results that match the headless runner. The guest and generated disc remain owned fixtures with no Sony firmware or commercial content. Phase 19's owner-selected retail title and local hardware session, broad compatibility claims, and unrelated accuracy work remain out of scope.

</domain>

<decisions>
## Implementation Decisions

### Integrated game fixture
- **D-01:** Add a dedicated, self-authored playable guest and generated bootable disc. Keep `disc_boot` as its existing CD-ROM/MDEC probe so game behavior does not weaken or replace its focused coverage.

### Input and deterministic replay
- **D-02:** Use one canonical frame-indexed runner `.inputs` schedule as the authority for both runner and RetroArch runs. Verify that the recorded RetroArch BSV input events normalize to this schedule, including the startup/frame offset, rather than treating a binary movie or independently authored schedule as the source of truth.
- **D-03:** Prove integrated behavior in each bounded RetroArch run: normal disc boot, input-driven gameplay, changing video, and non-silent audio must all occur together. Run the same guest and schedule again to establish repeatability; compare named RetroArch video and audio outputs against the runner's results. Separate subsystem probes do not satisfy this phase.

### Audio evidence
- **D-04 (revised 2026-12-01 on hosted evidence):** Use the pinned RetroArch 1.22.2 FFmpeg A/V recording path for actual-session audio and video: finalized bounded Matroska, FFV1/bgr0 at 320x240, and signed 16-bit 44.1 kHz stereo PCM. Compare the exact captured PCM sequence with the runner reference; permit one additional stereo sample frame only when an edge-aligned reference-sized window is byte-identical. The built-in WAV route finalized with a zero RIFF size and the audio-only FFmpeg WAV route wrote zero bytes; keep these as one-run evidence, not recurring gates. Store no capture bytes outside build storage and retain only predicates and digests.

### Asset, CI, and test budgets
- **D-05 (revised 2026-12-01):** Commit self-authored source and manifest entries only. Build the disc and other binary outputs in CI build storage, never upload them as artifacts, and use OpenBIOS without a Sony BIOS. Keep all host-test logic under `tests/retroarch/`, retain every existing check, and review changes for duplication, cohesion and maintainability. Do not impose a fixed LOC ceiling without evidence that its threshold prevents a recurring fault; do not relocate or minify logic to satisfy a count. Avoid repository-check changes unless they prevent a named recurring fault; if a change under `scripts/*.sh`, `tests/cmake/*.cmake`, or `.githooks/*` is required, declare Phase 18's absolute line ceiling in `REQUIREMENTS.md` before Plan 1.

### the agent's Discretion
- Choose the smallest game loop, graphics, sound, and thresholds that visibly and audibly demonstrate the acceptance criteria; keep all claims tied to measured predicates.
- Reuse the pinned fixture tools and established runner/RetroArch paths. Research exact frame alignment, BSV decoding, WAV parsing, guest startup bounds, and CI wiring before implementation.
- Split plans so each is estimated at no more than 30 minutes. Plan 1 establishes the CMake skeleton and per-directory test inventories; later plans can run in parallel only when they share neither an inventory nor a header.

### Reviewed Todos
- Reviewed all 28 results from `todo.match-phase 18`; none belongs in this phase. The closest match, TODO-028 (exception-loop progress heuristic), is explicitly bound to a Phase 4 COP0 edit or a compatibility-ledger status-7 game that is still running; this self-authored Phase 18 fixture does not meet that trigger. The remaining matches concern unrelated core semantics, test infrastructure, release policy, or workflow maintenance and are deferred to their first-caller phases.

</decisions>

<canonical_refs>
## Canonical References

### Phase contract and project policy
- `.planning/ROADMAP.md` §Phase 18 — goal, success criteria, dependencies, and execution constraints.
- `.planning/REQUIREMENTS.md` — PLAY-01 and PLAY-02, milestone asset policy, and test budgets.
- `.planning/PROJECT.md` — three deliverables, deterministic bounded core, licensing, CI, and style rules.
- `AGENTS.md` — repository constraints, phase/release flow, validation, and real-host test review policy.
- `.planning/AUTONOMOUS.md` — authorized milestone boundary, fan-out/recommendation policy, and automation-first verification.
- `.planning/LESSONS.md` — phase discussion and test/CI lessons; read by each downstream workflow.

### Fixture, media, and provenance rules
- `.planning/preparation/README.md` — index used to locate the project reference documents below.
- `.planning/preparation/DECISIONS.md` — settled fixture, host, and test choices; do not reopen absent new evidence.
- `.planning/preparation/CONFORMANCE.md` §2, §7, §8 — fixture predicates and mailbox conventions, admission rules, generated fixtures, and milestone evidence map.
- `.planning/preparation/PSXDEV-EXTRACTS.md` §4–6 — toolchain pins, BIOS stand-ins, and own-fixture candidates.
- `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md` — existing SPU, CD-ROM, audio, and disc contracts.
- `ASSET_POLICY.md` §1–3, §6–7 — prohibited bytes, manifest rules, CI-only outputs, artifact restrictions, and size limits.
- `PROVENANCE.md` — permitted source/tool provenance and notices.

### Host, build, and current implementation
- `.planning/preparation/HOSTS-AND-INTEGRATION.md` §3–5 — pinned RetroArch CI setup, runner contracts, and input scripting.
- `.planning/preparation/ENGINEERING.md` §2–4 — CMake presets, test tiers, CI, and code-size budgets.
- `docs/testing.md` — current test and fixture workflow.
- `.github/workflows/ci.yml` — the hosted RetroArch job and generated-fixture build path.
- `tests/fixtures/` — existing self-authored guest sources, build rules, and fixture inventory.
- `tests/retroarch/run_retroarch.cmake`, `tests/retroarch/verify.py`, and `tests/retroarch/test.cfg.in` — current real-host runner, predicates, and configuration.
- `runner/` — `schwaystation-run`, including `--disc`, `--inputs`, and named output hashes.
- [RetroArch recording guide](https://docs.libretro.com/guides/recording-and-streaming/) — supported recording configuration; pinned-app output still requires measurement.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `tests/fixtures/src/disc_boot.asm` and its generated disc cover CD-ROM/MDEC behavior; retain their focused purpose.
- `pad_counter.asm`, `gpu_motion.asm`, and `spu_tone.asm` contain reusable input, moving-video, and audio patterns, but do not form an integrated game.
- Existing pinned armips and mkpsxiso paths already assemble own PS-EXEs and create bootable discs in build storage.
- The runner accepts disc content and frame-indexed input schedules and emits frame/audio hashes.

### Established Patterns
- Fixture sources are self-authored, listed in `tests/fixtures/manifest.txt`, rebuilt on each CI leg, and compared through the existing fixture/hash path.
- RetroArch runs headlessly with the pinned macOS build and existing configuration template; the host test invokes bounded frame runs and Python predicates.
- Real-host test logic belongs under `tests/retroarch/`; no fixed line-count CTest is used because its threshold has no demonstrated relationship to a recurring defect.

### Integration Points
- Add the integrated guest and generated disc through the existing fixture build and inventory path, then load that disc in `.github/workflows/ci.yml`'s RetroArch job.
- Reuse the runner's input parser and reference hashes to compare the same schedule and guest with RetroArch.
- Capture and inspect transient screenshots/PCM in the build tree, retaining only named hashes and required pass/fail predicates.

</code_context>

<specifics>
## Specific Ideas

The recommendations from the Phase 18 fixture, audio-capture, and replay reviews are accepted under the owner's instruction to choose the best-supported approach and proceed. No retail bytes, Sony firmware, or owner machine action belongs in Phase 18. The owner does not perform manual verification when automation can establish the criterion.

</specifics>

<deferred>
## Deferred Ideas

- TODO-028 remains bound to its specified Phase 4 COP0 or compatibility-ledger trigger; it is not activated by this homebrew fixture.
- The other 27 lexical todo matches remain with their own first-caller phases; no unrelated core, policy, or workflow task is pulled into Phase 18.
- Phase 19 retail title selection and owner-machine testing remain a later owner-only boundary.

</deferred>

---

*Phase: 18-An owned game plays in RetroArch CI*
*Context gathered: 2026-11-30*
