# schwaystation

## What This Is

A Sony PlayStation (PS1) emulator core written in C17: a small MIT-licensed library, a headless runner
(`schwaystation-run`) for tests, automation and frontends such as Playstead, and a libretro core for RetroArch. One
core covers every console revision from the SCPH-1000 to the SCPH-102 PS one and the NTSC-J, NTSC-U/C and PAL
regions as machine profiles. The v1.0 milestone delivers a deterministic CPU, GPU, SPU and CD path, host-supplied
disc sectors, the runner and libretro host, and an owned disc that boots through OpenBIOS in RetroArch. The v2.0
milestone extends those same deliverables with bounded CHD/PBP/ECM/CloneCD readers, SBI protection data, card and
controller support, PAL/revision profiles, host-side patches and cheats, and evidence-gated compatibility claims.

## Core Value

PlayStation games behave as they do on the console, identically on every platform, from a small MIT-licensed C
library that any host can embed.

## Current State

The v1.0 GSD milestone completed on 2026-11-18 across six phases and 195 plans; the automatic release workflow
published v0.6.0. Exact 8-bit MDEC output and complete external frame/movie output remain unproven under the
accepted v1.0 scope; the [v1.0 audit](.planning/milestones/v1.0-MILESTONE-AUDIT.md) preserves that boundary.

The v2.0 milestone, “The whole library,” completed across phases 7–16 and 125 plans. All phase and release pull
requests are merged, v0.16.0 was published with 19 assets, and exact-release Main CI and Release checks passed.
The release adds bounded CHD/PBP/ECM/CloneCD support, SBI/LibCrypt behavior, save lifecycle and special
controllers, PAL/revision profiles, host-side PPF/BPS patches and GameShark support, and a required-capability
matrix. The Redump inventory is not playability evidence: untested titles and combinations remain unknown, and
libretro remains experimental while required capabilities are incomplete. The accepted MDEC hardware and full
frame/movie conformance limits remain explicit in the [v2.0 audit](milestones/v2.0-MILESTONE-AUDIT.md).

The v3.0 milestone, “Prove a game plays,” completed across phases 17–19 and 73 plans. A self-authored homebrew
disc plays in hosted RetroArch with input-driven motion, audio and exact runner parity; one owner-selected retail
title (Point Blank 3, Europe) reached interactive gameplay in a local RetroArch session and is recorded as one
exact-scope compatibility row. Commercial bytes and paths stayed on the owner's machine. v0.19.0 was published,
and the [v3.0 audit](milestones/v3.0-MILESTONE-AUDIT.md) records the quality-gate debt it deferred. A pass for one
game does not imply broad library compatibility; the required-capability matrix still governs public compatibility
claims and libretro remains experimental.

The v4.0 milestone, “States and movies,” completed across phases 20–23 and 22 plans, released as v0.23.0. The core
now owns one fixed-size validated state that backs libretro serialization, RetroArch rewind and run-ahead, runner
continuation and the movie format's identity check; the runner records, replays and imports frame-exact movies.
The [v4.0 audit](milestones/v4.0-MILESTONE-AUDIT.md) records no blockers and carries its tech debt forward. No next
milestone is active; the directions that remain are seeds and horizons in `.planning/seeds/` and
`.planning/PRODUCT-ROADMAP.md`.

## Completed Milestone: v4.0 States and movies

**Goal (met):** A player or TAS author can save, restore, rewind and replay a session deterministically, and
Playstead can continue a session from a saved state. Shipped 2026-12-16 as v0.23.0; no next milestone is planned
yet.

**Delivered:**
- A fixed-size format-22 state with a 24-byte header, CRC-32, disc identity and a behaviour-revision word, under
  the 4 MiB ceiling, with memory cards outside it by default and an explicit cards-included mode for TAS use.
- libretro serialization with the `deterministic` claim staged behind its tests, plus measured rewind and
  run-ahead in RetroArch.
- An own frame-exact version-1 movie format with lag frames and BK2/PJM import; emulated-time and input display in
  the runner.
- Runner continuation from a saved state with the visible-state hash as the oracle.

The [v4.0 audit](milestones/v4.0-MILESTONE-AUDIT.md) records 16/16 requirements satisfied, 16/16 cross-phase
edges wired and 6/6 flows complete, with tech debt carried rather than resolved: the cards-included API has no
in-tree consumer yet, the runner copies the 24-byte header bound that `src/state.h` owns, and continuation
combined with an input source is untested.

## Completed Milestone: v3.0 Prove a game plays

**Goal (met):** Demonstrate a title reaches input-driven gameplay in RetroArch with visible and audible output,
first through an automated owned fixture and then with one locally owned retail game. Shipped 2026-12-10 as
v0.19.0; no next milestone is planned yet.

**Target features:**
- One bootable self-authored homebrew fixture exercises BIOS handoff, disc access, input-driven visible change,
  motion, audio and deterministic replay parity through RetroArch.
- One owner-selected retail game reaches playable gameplay in a local RetroArch session using the owner's BIOS
  and disc; only privacy-safe title-specific evidence is retained.
- Compatibility claims stay scoped to measured titles and predicates, and libretro remains experimental until
  the complete required-capability matrix passes.

## Requirements

### Validated

- ✓ Phase 1: release pipeline, deterministic test frame, library API, runner and RetroArch integration — v1.0.
- ✓ Phase 2: R3000A, COP0, bus, memory, I-cache, interrupts, PS-EXE loading and diagnostics — v1.0.
- ✓ Phase 3: GTE public hardware cases, DMA channels and root counters — v1.0.
- ✓ Phase 4: GPU, display modes, pads, memory cards, OpenBIOS and compatibility ledger — v1.0.
- ✓ Phase 5: deterministic SPU audio, pinned memory-transfer logs and runner/libretro PCM parity — v1.0.
- ✓ Phase 6: CD-ROM images, XA, CD-DA, MDEC within the approved evidence scope, owned disc boot and disk control — v1.0.
- ✓ Phase 7: weekly triage, measured CI/quality controls and maintainer guidance — v2.0; hosted ship evidence is recorded in the phase report.
- ✓ Phase 8: SAVE-01–05 — per-game card identity, supported card formats, persistence and storage-only PocketStation — v2.0.
- ✓ Phase 9: MEDIA-01–02, CHD-01, COMPAT-02 — bounded CHD reading, shared media checks and evidence ledger — v2.0.
- ✓ Phase 10: PBP-01 — the documented unencrypted PSISO subset and unsupported-layout handling — v2.0.
- ✓ Phase 11: ECM-01 and CCD-01 — bounded ECM and CloneCD/IMG/SUB readers, consumer integration and automated checks; hosted gates passed — v2.0.
- ✓ Phase 12: CRYPT-01 — SBI loading and LibCrypt subchannel protection behavior — v2.0.
- ✓ Phase 13: PROFILE-01–02, BOOT-01 and MDEC-01 — region/board profiles, BIOS-shell fast boot and bounded MDEC behavior — v2.0.
- ✓ Phase 14: SIO-01–04 — multitap, mouse, neGcon, Jogcon and flight-mode controls — v2.0.
- ✓ Phase 15: GUN-01–02 and SIO-05 — GunCon/Justifier input and supported special-controller behavior — v2.0.
- ✓ Phase 16: PATCH-01, CHEAT-01, COMPAT-01 and COMPAT-03 — host-side PPF/BPS overlays, bounded GameShark support and evidence-gated compatibility claims — v2.0; released as v0.16.0.
- ✓ Phase 17: TUNE-07–11 — current CI and workload evidence, scoped quality and timeout decisions, one measured improvement, and refreshed maintainer guidance — v3.0 verification.
- ✓ Phase 18: PLAY-01–02 — an owned homebrew disc boots, responds to input, moves and sounds in hosted RetroArch with deterministic runner parity — v3.0; released as v0.18.0.
- ✓ Phase 19: RETAIL-01 and COMPAT-04 — one retail title reaches interactive gameplay locally, recorded as one exact-scope compatibility row with libretro still experimental — v3.0; released as v0.19.0.
- ✓ Phase 20: STATE-01–06 — a fixed-size format-22 state with a 24-byte header, behaviour revision, one visitor walk behind save/load/size/hash, and cards outside it by default with an explicit cards-included mode — v4.0; released as v0.20.0.
- ✓ Phase 21: SERIAL-01–02, REWIND-01–02, CONTINUE-01 — libretro serialization with the `deterministic` claim behind its tests, measured rewind and run-ahead, and runner continuation from a saved state — v4.0; released as v0.21.0.
- ✓ Phase 22: MOVIE-01–02, MOVIE-05 — a frame-exact version-1 movie that records and replays to the same hashes, with lag markers, emulated time and an input display — v4.0; released as v0.22.0.
- ✓ Phase 23: MOVIE-03–04 — BizHawk BK2 and PSXjin PJM import re-timed to our frame boundaries, with every unsupported, malformed or savestate-anchored movie refused by name — v4.0; released as v0.23.0.

### Active

- (none — no active milestone; the next one is defined by `/gsd-new-milestone`)

### Out of Scope

- A window, audio device or input device; hosts own presentation; RetroArch is the frontend.
- Shaders, menus, netplay UI; frontend features; the core exposes what they need.
- Any Sony BIOS or game bytes; copyright; the user's own dumps stay on the user's machine (`ASSET_POLICY.md`).
- GPL, LGPL, non-commercial or unlicensed code; MIT licence (`PROVENANCE.md`).
- Enhancement modes in the hashed path (internal resolution, PGXP, widescreen, texture filtering, true colour) and any overclock or CD-speed hack that changes timing; the native frame is the product.
- Signed macOS builds; a Developer ID certificate puts a legal name in artifacts.
- Later milestones: states and movies, measured accuracy, tools, ports with a cached interpreter and JIT, enhancements and the browser page remain seeds in `.planning/seeds/` and horizons in `.planning/PRODUCT-ROADMAP.md`.

## Context

- **Ecosystem.** DuckStation (CC BY-NC-ND 4.0, forks and packaging not permitted) sits under Steam Deck
  distributions; SwanStation (GPL-3), Mednafen and Beetle PSX (GPL-2) and PCSX-ReARMed (GPL-2) are the libretro
  and handheld defaults; PCSX-Redux's core is GPL-2 while its nugget submodule with OpenBIOS is MIT; ares (ISC) is
  the permissive reference but a whole-system emulator with an experimental PS1 core; MAME's BSD-3 device files sit
  inside a GPL driver. No permissive, embeddable, integer-only, deterministic PS1 core with a measured ledger and
  first-class tooling exists (`.planning/preparation/PSX-ECOSYSTEM-AND-USERS.md`).
- **Sibling projects.** cogmaster (Master System and Game Gear) and muhtari (Atari 7800) are the direct template
  and seed for the delivery skeleton: runner, libretro adapter, state visitor, tests scaffolding, CI, hygiene and
  release pipeline; nesturbator (NES), gabbaboy (Game Boy), glueyneo (Neo Geo), genewhip (Genesis) and Playstead
  (frontend) supplied the lessons in `.planning/LESSONS.md`.
- **How releases are tried.** The owner installs the libretro core into RetroArch (Metal build) on an Apple
  Silicon Mac with the README's one line and plays a disc dump from their own collection with their own BIOS.
- **Reference material** (`.planning/preparation/`): `PSX-SYSTEM.md` (clocks, CPU, memory map, DMA, timers,
  interrupts, BIOS, regions, power-on), `PSX-GPU-AND-GTE.md` (GPU commands, rasterisation, timing, GTE, frame
  format, enhancement seams), `PSX-SPU-CDROM-AND-MDEC.md` (SPU, CD-ROM controller, disc interface, MDEC, audio
  contract), `PSX-PERIPHERALS-AND-SAVES.md` (SIO0, pads, memory cards, states, identity, hostile bounds),
  `PSX-ECOSYSTEM-AND-USERS.md` (emulators, complaints, personas, budgets, library counts), `PSXDEV-EXTRACTS.md`
  (test suites, toolchain pins, OpenBIOS, stub kernel), `ARCHITECTURE.md`, `CONFORMANCE.md`,
  `HOSTS-AND-INTEGRATION.md`, `ENGINEERING.md`, `DECISIONS.md`, `BRIEF.md`; plus `PROVENANCE.md` and
  `ASSET_POLICY.md` at the root.

## Constraints

- **Deliverables**: library, runner, libretro core; nothing else in this repository (an `examples/sdl2/` host is an example, never a deliverable).
- **Language**: C17 without extensions; the core links only the C memory functions; the header is valid C++.
- **Reuse**: permissive seeds only, through `PROVENANCE.md`; GPL, LGPL, non-commercial and unlicensed source is never opened; reference emulators run only as released binaries.
- **Determinism**: integer-only, no `float` or `double` anywhere, no mutable globals, no host clock, files or environment; identical frame and audio hashes on six platforms plus the `be32` and `wasm32` lanes.
- **Efficiency**: handhelds and wasm32 are targets; a Cachegrind instructions-per-frame ratchet from phase 1; zero allocations after load; no busy loops.
- **Legal**: no Sony BIOS, HLE kernel, licence file or game bytes; fixtures are own armips assembly and mkpsxiso discs, or MIT/MPL-noticed builds; OpenBIOS is the CI stand-in and a retail BIOS runs only on the owner's machine.
- **Privacy**: public repository; no personal paths, names, disc names or e-mail addresses; noreply commit identity; hygiene checks every commit.
- **Verification**: automation-first; the owner is asked only for identity-bound consent or a run on their own hardware.
- **Delivery**: each phase is one branch and one pull request into a green `main`, released automatically; the release pull request is never held.
- **Process**: autonomous milestone work is authorized. Run remaining phases through verification one at a time with `$gsd-autonomous --from N --to N`, then `$gsd-ship N` and confirm merge, green main CI and the automatic release before advancing. After the final phase release, audit, complete and clean up the milestone. Do not start `$gsd-new-milestone` until the release is published, main CI is green and the working tree is clean. See `.planning/AUTONOMOUS.md`; no invented ceremony (`AGENTS.md` rules 8 and 9).

## Key Decisions

| Decision | Rationale | Outcome |
|---|---|---|
| One core; console revisions and regions as machine profiles (`region`, `board` with derived GPU, SPU and CD firmware); v2 GPU and vC2 CD firmware default | Hardware differs by board; tests need fixed values; the region decides the video clock and the SCEx answer | ✓ v1.0: region and board profiles are implemented and exercised. Phase 13 verifies PAL timing and board tuples through the hosts, serialized state and hashes. |
| The tick is one CPU cycle at 33,868,800 Hz; the GPU clock comes from an exact ratio accumulator; the SPU steps every 768 ticks; a CD sector every 451,584 ticks; no floating point anywhere | Every documented edge is an integer on this lattice; no small LCM with the GPU clock exists | ✓ v1.0: integer timing, regional sample cadence and cross-platform hashes pass. |
| A frame runs from vsync to vsync; `schway_run_frame` and `schway_run` return a stop reason and never sleep | Lowest input latency; bounded calls; handheld and browser hosts drive pacing | ✓ v1.0: bounded frame/run calls and stop-reason contracts pass. |
| The R3000A and the GTE are finished against vectors before any game: the SingleStepTests/r3000 sample per PR, the full set nightly, the 1150 ps1-tests GTE cases transcoded into an own vector file | Siblings that grew CPUs from game traces stalled; the GTE cases are hardware-captured | ✓ Phases 2–3: public CPU vectors and hardware GTE cases pass. |
| v1 is an interpreter written to the fast-path constraints; the cached interpreter and JIT are seeds behind `core.exec_mode_equivalence` | A faster core must hash identically on all eight lanes before it ships | ✓ v1.0 interpreter shipped; cached interpreter/JIT remain deferred. |
| Self-authored armips PS-EXE fixtures and one mkpsxiso disc with a RAM mailbox judged by `expected.csv` are the primary evidence | Licence-clear, byte-identical builds, oracles that cannot be fooled | ✓ v1.0: PS-EXE and owned disc fixtures, RAM mailboxes and host runs are integrated. |
| ares (ISC), MAME's BSD-3 device files, nugget with OpenBIOS (MIT), ps1-tests and the r3000 set (MIT) may be read; DuckStation, Mednafen, Beetle, ReARMed, Redux core, Avocado and Rustation never | MIT licence protection; two names the brief called MIT were GPL at the pin | ✓ Provenance and policy gates enforce permissive reuse and the prohibited-source rule. |
| A retail BIOS is user-supplied only, recognised by digest; OpenBIOS is built in CI as the stand-in; an own stub kernel boots every PS-EXE fixture; no HLE | Firmware copyright; HLE is the top compatibility complaint | ✓ v1.0: BIOS digest recognition, CI OpenBIOS and own stub paths pass; no proprietary bytes committed. |
| Video is the native display frame in GPU encoding with a metadata tuple plus a read-only VRAM view; conversion, borders and deinterlacing are host helpers outside the hash | Lossless and host-independent; ps1-tests compare whole VRAM | ✓ v1.0: native frames and host conversion are deterministic; GPU references pass. |
| Audio is int16 stereo at 44,100 Hz with exactly `frame_cycles / 768` samples per frame; the hash is over that stream before any host resampling | Mixer-independent determinism | ✓ v1.0: hardware transfer logs, cross-platform hashes and runner/libretro PCM parity pass. |
| The core never opens files: the host supplies `schway_disc` sector callbacks; host-side readers parse cue/bin, iso, m3u, CHD, PBP, bounded ECM and CloneCD/IMG/SUB through the shared contract | Hostile parsing stays out of the deterministic core; browser hosts serve sectors themselves | ✓ Phases 9–11: CHD/PBP/ECM/CCD readers and automated checks pass; Phase 11 hosted evidence passed at ship. |
| PPF and BPS patches are validated host-side sector overlays; the source image stays unchanged | Patch inputs are untrusted, and patched reads must reuse the common disc boundary | ✓ Phase 16: PPF/BPS identity, bounds, source immutability and deterministic overlay tests passed. |
| GameShark strings use one bounded host parser and an explicit checked RAM write; canonical cheat state participates in hashes and libretro serialization | Keep cheat parsing and mutation outside the deterministic core while preserving reproducible state | ✓ Phase 16: runner and libretro paths, invalid-input behavior, hashing and serialization passed. |
| DAT occurrence accounting is not playability evidence; libretro stays experimental until every required capability row passes | Compatibility claims must follow measured boot-to-play evidence, not inventory counts | ✓ Phase 16: all 13,407 DAT occurrences remain accounted, the 51-row matrix retains unknowns, and experimental metadata remains true. |
| v3.0 playability requires both an automated self-authored RetroArch game session and one local retail-game pass | The fixture makes recurring CI deterministic; a real title proves the user-visible commercial path without distributing its BIOS or disc | ✓ v3.0: PLAY-01/02 and RETAIL-01/COMPAT-04 verified; v0.19.0 published with one exact-scope retail row; broad compatibility remains unknown. |
| A host call always presents one frame except on a fault; the recording and input accounting follow the guest's call sequence | RetroArch counts delivered fields, so withholding a budget stop's frame desynchronized replay from the runner | ✓ v3.0 ship fix (`08b1bef4`): budget stops deliver the scanout and queued audio; only a fault returns early. |
| The frozen media baseline is re-pinned only from a successful producer whose log shows the pinned encoder and generator | A changed first-party fixture cannot pass against an old baseline; the producer proves which tools built the bytes | ✓ v3.0: run 48622795972 imported; only `exc_matrix.exe` changed; the gate was restored immediately after. |
| Card bytes stay instance-owned and file access stays in hosts. Runner save names use normalized serials when valid and content-derived fallbacks otherwise; libretro card 1 belongs to frontend SAVE_RAM and card 2 persists separately. PocketStation support is storage-only over the card port. | Preserve deterministic host boundaries, portable card files and frontend ownership without claiming a PocketStation handheld emulator | ✓ Phase 8 verification: SAVE-01–05 passed local and hosted behavior checks; v0.8.0 was published. |
| Nothing speed-changing exists: no CPU, GTE or GPU clock scale, no CD speedup; enhancements never enter the hashed path | rcheevos restricts such options; speedrun boards forbid them; accuracy complaints about PGXP and overclock | ✓ v1.0: no speed-changing option or enhancement enters the hashed path. |
| Every phase ends in an automated release; phase 1 is the content-free walking skeleton ported from cogmaster and muhtari at public pins | Sibling velocity evidence | ✓ Six phase PRs merged; the automatic release workflow published v0.6.0. |
| Cachegrind Ir/frame on three fixtures as the only per-PR speed gate; proportional gates; real-host e2e scoped and reviewed; pins public and fetched with `gh api`; pre-seeded GSD bootstrap, interactive, one step per session | Wall-clock tails are noise on shared runners; two siblings stalled on their own machinery; a sibling lost six plans to an unpushed pin | ✓ v1.0: performance/policy checks passed, the then-current real-host cap was met, and source pins remained public. v3.0 dropped the unsupported fixed LOC cap while retaining scoped maintainability review. |
| v2.0 expands playable library breadth while keeping the deterministic core, permissive reuse policy and host-owned I/O boundaries | The owner approved the whole-library direction; the browser and save-state directions remain later milestones | ✓ All ten phases shipped; v0.16.0, the v2.0 audit and phase archive are complete. Untested compatibility combinations remain unknown. |
| Special controller input is latched by the host at a frame boundary and modeled by deterministic core protocols; host device identifiers and mappings stay public | Keep host device I/O outside the core while allowing new controller classes without changing existing callers | ✓ Phases 14–15 verify multitap, mouse, neGcon, Jogcon, Dual Analog, GunCon and Justifier protocols, mappings and compatibility. |
| Preserve every required CI case and platform; use measured critical paths, cheap preflights and local routing checks before expensive hosted runs | Avoid repeated work while keeping release and regression coverage intact | ✓ Phase 17: the exact matched broad/media route measured 2,485 seconds within the unchanged 2,249–3,293-second interval; all 23 required jobs and preserved-input checks passed, and TODO-052 closed. This result is scoped to its recorded workload fingerprint. |

The full list with sources is `.planning/preparation/DECISIONS.md`.

## Evolution

After each phase transition:
1. Validated requirements move from Active to Validated with the phase number and a ✓ outcome.
2. Key Decisions get their outcome column filled from the phase's verification.
3. New constraints or scope changes are recorded with the date.

After each milestone:
1. The Active list is rewritten from the next milestone's requirements.
2. `.planning/PRODUCT-ROADMAP.md` and `.planning/preparation/PROMPT-COVERAGE.md` are refreshed and snapshotted.
3. Lessons are exported to `.planning/LESSONS.md`.

---
*Last updated: 2026-12-16 after v4.0 milestone completion*
