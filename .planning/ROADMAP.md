# Roadmap: schwaystation

## Milestones

- ✅ **v1.0 — PlayStation games play with sound in RetroArch** — Phases 1–6; shipped 2026-11-18. [Archived roadmap](milestones/v1.0-ROADMAP.md) · [requirements](milestones/v1.0-REQUIREMENTS.md) · [audit](milestones/v1.0-MILESTONE-AUDIT.md)
- ✅ **v2.0 — The whole library** — Phases 7–16; shipped 2026-11-26 as package v0.16.0. [Archived roadmap](milestones/v2.0-ROADMAP.md) · [requirements](milestones/v2.0-REQUIREMENTS.md) · [audit](milestones/v2.0-MILESTONE-AUDIT.md)
- ✅ **v3.0 — Prove a game plays** — Phases 17–19; shipped 2026-12-10 as package v0.19.0. [Archived roadmap](milestones/v3.0-ROADMAP.md) · [requirements](milestones/v3.0-REQUIREMENTS.md) · [audit](milestones/v3.0-MILESTONE-AUDIT.md)
- 🚧 **v4.0 — States and movies** — Phases 20–23; requirements defined, roadmap ready for planning.

## v4.0 — States and movies

A player or TAS author can save, restore, rewind and replay a session deterministically, and Playstead can
continue a session from a saved state. The state is one fixed-size, fully validated, integer-only walk of the
whole machine under the 4,194,304-byte ceiling, with memory cards outside it by default and an explicit
cards-included mode for TAS use. libretro serialization, RetroArch rewind and run-ahead, the runner's movie
record/replay and imports, and the Playstead continuation adapter all consume that same state and the same
behaviour revision. Nothing speed-changing enters the hashed path; the native frame remains the product.

Each phase is one branch, one pull request and one automated release. Plan 1 of every phase lands the CMake
skeleton and the per-directory test inventories; later plans run in parallel waves where they share no
inventory or header. Real-host checks stay under `tests/retroarch/`, integration and end-to-end checks shift
left into CI only where they catch a recurring regression, and every remaining check runs once as a recorded
command and exit status.

## Phases

- [x] **Phase 20: Deterministic save state format and visitor** - A fixed-size, fully validated state round-trips the whole machine, with cards outside by default and a public field walk. (completed 2026-12-12)
- [x] **Phase 21: Hosts save, rewind and continue** - libretro serialization, measured RetroArch rewind and run-ahead, and Playstead continuation from a saved state. (completed 2026-12-14)
- [x] **Phase 22: Movies record, replay and runner display** - An own frame-exact text movie with lag frames, exact replay hashes, and emulated time and input display. (completed 2026-12-14)
- [x] **Phase 23: BK2 and PJM import** - BizHawk BK2 and PSXjin PJM movies re-timed against our frame boundaries and synced. (completed 2026-12-15)

## Phase Details

### Phase 20: Deterministic save state format and visitor

**Goal**: A player or host can save the whole machine to a fixed-size, validated byte buffer and restore it so the run continues exactly as an uninterrupted run, with memory cards outside the ordinary state.
**Depends on**: Phase 19 (v3.0 shipped); first phase of v4.0
**Requirements**: STATE-01, STATE-02, STATE-03, STATE-04, STATE-05, STATE-06
**Success Criteria** (what must be TRUE):
  1. A player can save the whole machine state to a byte buffer and restore it, and the restored instance continues exactly as an uninterrupted run: frame, audio and state hashes match at every frame of the fork test.
  2. A truncated, corrupted, wrong-format or out-of-range state is refused before any byte applies, with the failing field named; loading validates every field without allocating.
  3. A state carries the loaded profile and the host-supplied disc identity; loading it with a different disc returns `ERR_STATE_DISC` before any byte applies unless the host explicitly overrides.
  4. Ordinary states exclude both 128 KiB cards while an explicit cards-included mode saves and restores both for TAS use, and the state stays under the 4,194,304-byte ceiling with its measured size recorded in `quality.json` by the hosted producer.
  5. The public `schway_state_visit` walk exposes every field with a dotted path in WRITE order, and the core's save, load, size and hash paths use that same walk, so a field cannot exist in one path and not another.
**Plans**: 5/5 plans complete
**Wave 1**
- [x] 20-01-PLAN.md — 24-byte header and full-state visitor

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 20-02-PLAN.md — fork continuation cases and inventories

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 20-03-PLAN.md — behaviour status, API 12, options API and disc override

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 20-04-PLAN.md — cards-included mode, cross-mode refusal and cards fork

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 20-05-PLAN.md — measured ratchets, guide and decision records, phase gate

### Phase 21: Hosts save, rewind and continue

**Goal**: RetroArch can serialize, rewind and run ahead with the core, and Playstead can continue a session from a saved state.
**Depends on**: Phase 20
**Requirements**: SERIAL-01, SERIAL-02, REWIND-01, REWIND-02, CONTINUE-01
**Success Criteria** (what must be TRUE):
  1. `retro_serialize`, `retro_unserialize` and `retro_serialize_size` round-trip the state with a constant size for a session, and a rejected state leaves the running instance and its media unchanged.
  2. The `.info` `deterministic` serialization claim is enabled only behind tests that prove byte-identical states across the native lanes and a load path that validates without allocating.
  3. A player can use RetroArch's rewind with the core, and the measured per-frame save/load cost and state size are recorded as the supported claim.
  4. A player can use RetroArch's run-ahead with the core under the same measured claim, with the real-host checks kept under `tests/retroarch/` within the existing end-to-end budget.
  5. A host can qualify a session, run the initial segment and continue from a saved state through the runner, with the visible-state hash as the oracle and the save directory holding the two card files.
**Plans**: 7/7 plans complete
**Wave 1**
- [x] 21-01-PLAN.md — deterministic in-process proof, test skeleton and stale claim comment

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 21-03-PLAN.md — load validates without allocating
- [x] 21-04-PLAN.md — runner save-at-frame and continuation

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 21-02-PLAN.md — deterministic .info claim, gate, docs and repository-check ceiling

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 21-05-PLAN.md — run-ahead and measured save/load cost

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 21-06-PLAN.md — rewind evidence, fingerprint and phase gate

**Wave 6** *(gap closure)*
- [x] 21-07-PLAN.md — REWIND-01 rewind evidence, status correction and docs gaps

### Phase 22: Movies record, replay and runner display

**Goal**: A TAS author can record a frame-exact movie in an own text format, replay it to the same hashes, and see emulated time and input.
**Depends on**: Phase 20
**Requirements**: MOVIE-01, MOVIE-02, MOVIE-05
**Success Criteria** (what must be TRUE):
  1. The runner records a frame-exact movie in an own versioned text format that carries the input schedule, lag frames, BIOS identity, disc identity, profile and behaviour revision.
  2. The runner replays a recorded movie and reaches the same frame, audio and state hashes as the original run; a mismatched BIOS, disc or behaviour revision is refused with a specific reason.
  3. The runner prints emulated time and an input display for a recorded or replayed session and reports the lag-frame count.
**Plans:** 6/6 plans complete

**Wave 1**
- [x] 22-01-PLAN.md — Movie text module, shared input grammar, test skeleton and exit status 9

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 22-02-PLAN.md — Record a movie: identity, consumed events, lag and hashes

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 22-03-PLAN.md — Replay: refusals, identity gate, prefix and trailer comparison

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 22-04-PLAN.md — Emulated time, summary and input display

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 22-05-PLAN.md — Publish the movie format and CLI in the docs
- [x] 22-06-PLAN.md — Signal and disc movie integration and the phase gate

### Phase 23: BK2 and PJM import

**Goal**: A TAS author can import a BizHawk BK2 or PSXjin PJM movie, re-time its inputs against our frame boundaries, and sync a reference run.
**Depends on**: Phase 22
**Requirements**: MOVIE-03, MOVIE-04
**Success Criteria** (what must be TRUE):
  1. The runner imports a BK2 movie, re-times its inputs against our frame boundaries, and syncs a whole-game reference run.
  2. The runner imports a PJM movie with the same re-timing, refuses a movie that starts from a savestate, and names the reason.
**Plans:** 4/4 plans complete
**Wave 1**
- [x] 23-01-PLAN.md — PJM import end-to-end, build wiring and test inventories

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 23-02-PLAN.md — BK2 import end-to-end

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 23-03-PLAN.md — Named refusals, CLI exclusivity and edge coverage

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 23-04-PLAN.md — Publish the import contract and run the phase gate

## Progress

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 20. Deterministic save state format and visitor | 5/5 | Complete    | 2026-12-12 |
| 21. Hosts save, rewind and continue | 7/7 | Complete    | 2026-12-14 |
| 22. Movies record, replay and runner display | 6/6 | Complete    | 2026-12-14 |
| 23. BK2 and PJM import | 4/4 | Complete    | 2026-12-15 |

## Completed milestones

<details>
<summary>✅ v1.0 — Phases 1–6 (shipped 2026-11-18)</summary>

- [x] Phase 1: A test frame in RetroArch — 15 plans
- [x] Phase 2: The CPU matches the public vectors — 27 plans
- [x] Phase 3: The GTE matches the hardware cases; DMA and timers — 26 plans
- [x] Phase 4: Games play in RetroArch — 58 plans
- [x] Phase 5: The sound matches the console — 24 plans
- [x] Phase 6: Discs and FMV — 45 plans

</details>

<details>
<summary>✅ v2.0 — The whole library, Phases 7–16 (shipped 2026-11-26)</summary>

- [x] Phase 7: Faster and more trustworthy CI — 10 plans; 2026-11-19
- [x] Phase 8: Per-game card saves — 10 plans; 2026-11-19
- [x] Phase 9: CHD disc images — 15 plans; 2026-11-20
- [x] Phase 10: PBP disc images — 13 plans; 2026-11-22
- [x] Phase 11: ECM and CloneCD images — 15 plans; 2026-11-22
- [x] Phase 12: SBI and LibCrypt — 7 plans; 2026-11-23
- [x] Phase 13: Regions, console revisions and playback — 9 plans; 2026-11-23
- [x] Phase 14: Multitap and special controllers — 16 plans; 2026-11-24
- [x] Phase 15: GunCon and Justifier — 12 plans; 2026-11-25
- [x] Phase 16: Patches, cheats and compatibility evidence — 18 plans; 2026-11-26

</details>

<details>
<summary>✅ v3.0 — Prove a game plays, Phases 17–19 (shipped 2026-12-10)</summary>

- [x] Phase 17: A measured and trustworthy playability baseline — 22 plans; released v0.17.0; 2026-11-30
- [x] Phase 18: An owned game plays in RetroArch CI — 9 plans; released v0.18.0; 2026-12-04
- [x] Phase 19: One retail game plays locally — 42 plans; released v0.19.0; 2026-12-10

</details>
