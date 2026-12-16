---
gsd_state_version: "1.0"
milestone: v4.0
milestone_name: States and movies
status: Awaiting next milestone
stopped_at: Phase 23 released as v0.23.0 — phases 20-22 need re-verification before the v4.0 audit
last_updated: "2026-12-16T23:00:06.486Z"
last_activity: 2026-12-16
last_activity_desc: Milestone v4.0 completed and archived
state_head: 31089b19ef1dfb75930636f9a7c2fb2eb91c526a
progress:
  total_phases: 4
  completed_phases: 4
  total_plans: 22
  completed_plans: 22
  percent: 100
current_phase: 23
---

# Project State

## Resume here (fresh context)

**Phase 23 is shipped and released.** PR #74 (`09918804`) landed the runner-side importers for BizHawk BK2
and PSXjin PJM movies: `runner/import.c`/`.h` read both formats as pure pre-instance translators and emit
the shared input schedule, `--import-bk2` and `--import-pjm` run the ordinary frame loop, and every refusal
exits 9 before frame one with its reason named. The contract is published in `docs/runner.md` and
`docs/importing-movies.md`. Verification 16/16 `passed`; code review 0 critical, three warnings fixed
(`2dde40ed`, `5c0f14e7`, `ade2455b`), four Info findings open in `23-REVIEW-DISPOSITION.md`.

Ship cost four hosted rounds, because the macOS `ci` preset cannot see the GCC or cross-compiled lanes.
The fixes are in the merge: `1ebb2a5e` (GCC `-Wformat-truncation`), `dc1f5be1` (the import tests split the
emulator list on `;`), `5954b7dd` (import test timeouts), `cf696f1a` (`size.wasm` band 1,055,000–1,077,000
around the hosted measurement 1,066,074). PR #76 then raised the ASan lane's job cap to 60 minutes
(`6f8d62eb`); that lane had cancelled at 38 minutes and blocked the first release attempt.

Release: PR #75 merged as `5eb9c220`; **v0.23.0 is published, immutable and latest** (2026-12-16
08:36:54Z, 19 attested assets). Follow-up CI on `6f8d62eb` passed on its first attempt — `asan` 21m26s,
hash equality green, `CI required` green — and the release follow-up is closed. The owner verified the
published Linux x64 libretro archive against `SHA256SUMS` (core plus `.info`). No Deck smoke was needed for
this gate; a Ridge Racer CHD playtest stays a separate live run for pacing, audio or controller evidence.

Runtime/model for this step: Claude Code / `@preset/ivs-flash-sticky`.

Next: phases 20, 21 and 22 still carry **stale** verification reports — covered source changed after each
verifier ran — so `/gsd-execute-phase 20` (then 21, then 22) must refresh them before the v4.0 milestone
audit. Do not run the milestone lifecycle until all four are shipped and released. The next CI work is the
`be32` rebalance, recorded as todos 053, 056, 061, 062 and 063: `broad` ran 85.5 minutes against `media` 23.6 in run
49749958344, and the two phase-23 import tests are now broad's first and second longest cases at 39.7 and
25.4 minutes of a 272.4-minute test total. `.planning/AUTONOMOUS.md` carries the measured profile.

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-11)

**Core value:** PlayStation games behave as they do on the console, identically on every platform, from a small MIT-licensed C library that any host can embed.
**Current focus:** Phase 23 — BK2 and PJM import

## Current Position

Phase: Milestone v4.0 complete
Plan: —
Status: Awaiting next milestone
Last activity: 2026-12-16 — Milestone v4.0 completed and archived

## Performance Metrics

**Velocity:**
- Total plans completed: 34 in this milestone
- Average duration: —
- Total execution time: —

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 20. Deterministic save state format and visitor | 5 | TBD | — |
| 21. Hosts save, rewind and continue | 7 | 8min | — |
| 22. Movies record, replay and runner display | 0 | TBD | — |
| 23. BK2 and PJM import | 0 | TBD | — |
| 20 | 5 | - | - |
| 21 | 7 | - | - |
| 22 | 6 | - | - |
| 23 | 4 | - | - |

**Recent Trend:** — (new milestone)

*Updated after each plan completion*
**Per-Plan Metrics:**

| Plan | Duration | Tasks | Files |
|------|----------|-------|-------|
| Phase 20 P01 | 22min | 1 tasks | 10 files |
| Phase 20 P02 | 15 | 2 tasks | 6 files |
| Phase 20 P03 | 7min | 3 tasks | 13 files |
| Phase 20 P04 | 5min | 2 tasks | 3 files |
| Phase 20 P05 | 15min | 3 tasks | 8 files |
| Phase 21 P01 | 30min | 3 tasks | 8 files |
| Phase 21 P03 | 13min | 2 tasks | 4 files |
| Phase 21 P04 | 16min | 3 tasks | 7 files |
| Phase 21 P02 | 10min | 1 tasks | 5 files |
| Phase 21 P05 | 3min | 2 tasks | 6 files |
| Phase 21 P06 | 96 | 3 tasks | 4 files |
| Phase 21 P07 | 8min | 3 tasks | 3 files |
| Phase 23 P01 | 25min | 3 tasks | 7 files |
| Phase 23 P02 | 35min | 3 tasks | 6 files |
| Phase 23 P03 | 15min | 3 tasks | 5 files |
| Phase 23 P04 | 5min | 3 tasks | 1 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table. Recent decisions affecting current work:

- v4.0: One fixed-size integer-only state under 4 MiB, validated in full before apply, with cards outside by default and `WITH_CARDS` for TAS.
- v4.0: libretro serialization, rewind and run-ahead, movies and Playstead continuation all consume the same state walk and behaviour revision.
- v4.0: BK2 and PJM are imports; the own text movie format is native. No speed-changing option enters the hashed path.
- [Phase 20]: Behaviour-revision mismatch returns ERR_STATE_VERSION for now; plan 03 introduces ERR_STATE_BEHAVIOUR
- [Phase 20]: VISIT passes header format, behaviour, total and a zero CRC as uint32_t locals; visitor offsets become absolute
- [Phase 20]: Fork tests drain one 887-pair buffer per frame, asserting dropped == 0, so both instances start every compared frame with an empty audio ring
- [Phase 20]: PCM is hashed as four little-endian bytes per pair, never a host-endian integer
- [Phase 20]: A behaviour-revision mismatch returns SCHWAY_STATUS_ERR_STATE_BEHAVIOUR (15) before the total and CRC; format mismatches stay ERR_STATE_VERSION
- [Phase 20]: schway_state_size_with returns 0 for NULL instance, NULL options or any invalid options, while save/load/visit treat NULL options as default flags
- [Phase 20]: SCHWAY_STATE_LOAD_IGNORE_DISC skips both disc refusals but APPLY never writes the saved identity, so the receiver keeps its own identity
- [Phase 20]: Cards mode is one additive section gated by SCHWAY_STATE_INCLUDE_CARDS and selected by SCHWAY__STATE_FORMAT | 0x80000000u, compared exactly; a cross-mode load returns ERR_STATE_VERSION before any byte applies
- [Phase 20]: cards APPLY sets fresh bit 3 with an explicit mask and bumps both primary generation counters; ordinary APPLY leaves generations with the receiver
- [Phase 20]: Plan 20-05 recorded the local state.stable_bytes producer at 3,757,758 (exit 0) but left quality.json to the orchestrator's hosted run, because the hosted preflight overrides a local value.
- [Phase 20]: The embedding guide names body CRC-32 20-23 and states that a corrupted format or behaviour word reports version or behaviour, not CRC.
- [Phase 20]: The visitor walk is documented as header-first with header.crc emitted as zero and the host recomputing it from the body.
- [Phase 20]: DEC.62 and DEC.67 keep ordinary states free of card bytes and generations while naming the explicit SCHWAY_STATE_INCLUDE_CARDS mode.
- [Phase 21]: The deterministic host proof feeds the reference instance the module's default two-dualshock snapshot each frame, so the serialized core bodies compare byte for byte
- [Phase 21]: The no-allocation load proof uses only the receiving instance's counting allocator and keeps the module counters inside SCHWAYSTATION_LIBRETRO_TESTING.
- [Phase 21]: The runner reads the saved frame only from the public visitor instance.frame and starts the continuation at that frame plus one.
- [Phase 21]: A runner disc-backed state gets a bounded 16-sector plus boot-name identity before schway_open_disc, computed only when a state option is present.
- [Phase 21]: The .info savestate=true and savestate_features=deterministic claim is gated by exact-value checks and mapped to libretro.cheats.state, libretro.state.deterministic and libretro.state.no_alloc before publication.
- [Phase 21]: The Phase 21 5,500-line repository-check ceiling and -DLIMIT=5500 sync were already present at HEAD; the producer measured 5,469 lines.
- [Phase 21]: The run-ahead check compares the enabled capture with runner frame N+1 and the disabled control with frame N, requiring distinct runner frames so the one-frame offset cannot pass vacuously.
- [Phase 21]: The measured save/load p50 (about 26 ms each in Release) exceeds the 16.6 ms NTSC budget and is recorded as the claim rather than tuned; no timing metric enters quality.json.
- [Phase 21]: The paused rewind screenshot probe records an exact NCI evidence gap because the pinned RetroArch 1.22.2 does not flush SCREENSHOT while the paused runloop is not iterating; plan 21-07 superseded it with a guest-counter oracle that measured a real decrease.
- [Phase 21]: The CI workload fingerprint is copied from changed-head run 49240420552 (a6a4e57ff1887272d7aa3ec93b6896a417d29fe956e71ee9a33d043e87bde5f4, 3178 s inside 2249-3293 s), and the RetroArch step measured about 4m16s under its 9-minute timeout.
- [Phase 21]: Phase 21's gate budget is enforced at its declared 5,500 lines in tests/hygiene/tests.cmake, and the exact perf and wasm bounds track the run 49238831805 producer measurements.
- [Phase 21]: Plan 21-07 proved a paused RetroArch REWIND with the gpu_motion guest frame counter at 0x80011004 (sequence 7,21,57,60,60,59,57,56; counter A 57 to counter B 56), leaving only build/frames/rewind-proof.txt with exit 0
- [Phase 21]: Plan 21-07 keeps REWIND-01 complete on the measured paused-rewind decrease plus the recorded save/load cost and the gating run-ahead check; the claim is not broadened to an unpaused session, a hosted rewind gate or netplay
- [Phase 21]: docs/libretro.md now tells a player rewind needs at least eight 3,774,446-byte states (about 40 MiB) because the 20 MiB default holds about five, and that run-ahead's ~52 ms save-plus-load cost makes it a low-frame-rate option
- [Phase 23]: PJM import is a pure pre-instance reader that emits canonical input-script lines and re-parses them, so the shared grammar owns glyph validation and the RX,RY,LX,LY reorder
- [Phase 23]: BK2 entries are matched by basename, decoded into a caller-owned buffer of the declared size, and refused by name for savestate, ZIP64, encryption, method or size.
- [Phase 23]: The LogKey maps control names, not column positions; an axis column above 255 is treated as 0..65535 and rescaled by one round-half-up formula.
- [Phase 23]: An empty BK2 port group maps to no device, which keeps the imported digital schedule equal to the native p2=. run.
- [Phase 23]: The importers now prove every savestate, unsupported, malformed, truncated and oversized refusal end to end, and the runner accepts exactly one input source per run with --record-movie outside the count
- [Phase 23]: Published the BK2 and PJM import contract in docs/runner.md and checked it against --help with a two-way sorted-set comparison.

### Pending Todos

None yet.

### Blockers/Concerns

- Phase 20 must freeze the state format and behaviour revision before Phase 21 can stage the `.info` `deterministic` claim; reordering those phases would invalidate the claim evidence.
- The hosted producer must record the measured state size in `quality.json` (STATE-06); a local measurement alone cannot satisfy it.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| todos | 053-ci-critical-path-be32-variance.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 055-pal-bios-display-and-intro-audio.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 056-rebalance-be32-shards-after-run-serial.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 057-cheap-platform-warning-preflight.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 059-multitrack-pbp-support.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 061-be32-broad-timed-test-breakdown.md | (presence-only) | 2026-12-16 | v4.0 |
| todos | 062-fail-fast-compile-preflight.md | (presence-only) | 2026-12-16 | v4.0 |
| seeds | SEED-261211-dec | dormant | 2026-12-16 | v4.0 |
| seeds | SEED-261211-fro | dormant | 2026-12-16 | v4.0 |
| seeds | SEED-261211-pbp | dormant | 2026-12-16 | v4.0 |
| seeds | SEED-261211-rid | dormant | 2026-12-16 | v4.0 |

## Session Continuity

Last session: 2026-12-16T01:46:01.699Z
Stopped at: Phase 23 complete — all phases complete
Resume file: None
Runtime/model: Claude Code / `@preset/ivs-flash-sticky`. Branch `phase/20-deterministic-save-state-format-and-visitor`; hosted code head 32c623e8 green (run 48944922720).

## Operator Next Steps

- Start the next milestone with /gsd-new-milestone
