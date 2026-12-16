# Requirements: schwaystation

**Defined:** 2026-12-11
**Core Value:** PlayStation games behave as they do on the console, identically on every platform, from a small
MIT-licensed C library that any host can embed.

## v4.0 Requirements

Requirements for the States and movies milestone. Each maps to exactly one roadmap phase. Sources: `SEED-002`,
`.planning/preparation/ARCHITECTURE.md` §5–6, `PSX-PERIPHERALS-AND-SAVES.md` §4,
`HOSTS-AND-INTEGRATION.md` §1 and §4, `PSX-ECOSYSTEM-AND-USERS.md` §3.2–3.3.

### Save states

- [x] **STATE-01**: A player can save the whole machine state to a byte buffer and restore it, and the restored
  instance continues exactly as an uninterrupted run: frame, audio and state hashes match at every frame.
- [x] **STATE-02**: The state is a fixed-size format with a versioned header (magic, format version, total size,
  CRC-32) and a behaviour revision; a truncated, corrupted or out-of-range state is refused before any byte
  applies, and loading validates without allocating.
- [x] **STATE-03**: A state carries the loaded profile and the host-supplied disc identity; loading it with a
  different disc returns `ERR_STATE_DISC` before any byte applies unless the host overrides.
- [x] **STATE-04**: Memory cards stay outside the ordinary state; an explicit cards-included mode saves and
  restores both 128 KB cards for TAS use.
- [x] **STATE-05**: The public `schway_state_visit` walk exposes every field with a dotted path, and the core's
  save, load, size and hash paths use the same walk, so a field cannot exist in one and not the other.
- [x] **STATE-06**: The state stays under the 4,194,304-byte ceiling, and its measured size is recorded in
  `quality.json` from the hosted producer.

### libretro serialization

- [x] **SERIAL-01**: `retro_serialize`, `retro_unserialize` and `retro_serialize_size` round-trip the state with a
  constant size for a session, and a rejected state leaves the running instance and its media unchanged.
- [x] **SERIAL-02**: The `.info` `deterministic` serialization claim is staged behind tests that prove byte-identical
  states across the native lanes and a load path that validates without allocating.

### Rewind and run-ahead

- [x] **REWIND-01**: A player can use RetroArch's rewind with the core, and the measured per-frame save/load cost
  and state size are recorded as the supported claim.
- [x] **REWIND-02**: A player can use RetroArch's run-ahead with the core, with the same measured claim and the
  real-host checks kept under `tests/retroarch/`.

### Movies

- [x] **MOVIE-01**: The runner records a frame-exact movie in an own text format that carries the input schedule,
  lag frames, BIOS identity, disc identity, profile and behaviour revision.
- [x] **MOVIE-02**: The runner replays a movie and reaches the same frame, audio and state hashes as the original
  run; a mismatched BIOS, disc or behaviour revision is refused with a specific reason.
- [x] **MOVIE-03**: The runner imports a BK2 movie, re-times its inputs against our frame boundaries, and syncs a
  whole-game reference run.
- [x] **MOVIE-04**: The runner imports a PJM movie with the same re-timing, refuses a movie that starts from a
  savestate, and names the reason.
- [x] **MOVIE-05**: The runner prints emulated time and an input display for a recorded or replayed session, and
  reports the lag-frame count.

### Playstead continuation

- [x] **CONTINUE-01**: A host can qualify a session, run the initial segment, and continue from a saved state,
  with the visible-state hash as the oracle and the save directory holding the two card files.

The repository-check inventory (`scripts/*.sh`, `tests/cmake/*.cmake`, `.githooks/*`) is 5,460 lines at
Phase 21 planning start. Phase 21's absolute ceiling is 5,500 lines, allowing the claim-gate and
workflow-assertion additions, and it ratchets to the measured total at ship. Any later phase that needs a
repository-check change declares its absolute per-phase ceiling here before Plan 1.

## Future Requirements

Deferred to a later milestone; tracked but not in this roadmap.

- Measured accuracy campaigns for documented GPU, CD, MDEC and SPU uncertainties (v6.0).
- Debugger, GDB, scripting, Python bindings and AI hooks (v7.0).
- Browser host and measured browser performance (v5.0).
- Cached interpreter, JIT, additional ports and enhancements (v8.0).

## Out of Scope

| Feature | Reason |
|---------|--------|
| HLE, BIOS or game bytes in the repository | The asset policy keeps firmware and commercial content out of Git and releases. |
| Speed-changing options in the hashed path | Speedrun and TAS rules forbid seek/read speedups; the native frame is the product. |
| Netplay, savestate sharing and cloud saves | Host features; the core provides deterministic serialization only. |
| BK2 as the native format | TASVideos does not accept a standalone runner; the own text format is native, BK2 is an import. |
| In-place state edits or cheats inside the state format | Keep the format one validated blob; cheats stay host-side. |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| STATE-01 | Phase 20 | Complete |
| STATE-02 | Phase 20 | Complete |
| STATE-03 | Phase 20 | Complete |
| STATE-04 | Phase 20 | Complete |
| STATE-05 | Phase 20 | Complete |
| STATE-06 | Phase 20 | Complete |
| SERIAL-01 | Phase 21 | Complete |
| SERIAL-02 | Phase 21 | Complete |
| REWIND-01 | Phase 21 | Complete |
| REWIND-02 | Phase 21 | Complete |
| MOVIE-01 | Phase 22 | Complete |
| MOVIE-02 | Phase 22 | Complete |
| MOVIE-03 | Phase 23 | Complete |
| MOVIE-04 | Phase 23 | Complete |
| MOVIE-05 | Phase 22 | Complete |
| CONTINUE-01 | Phase 21 | Complete |

**Coverage:**
- v4.0 requirements: 16 total
- Mapped to phases: 16
- Unmapped: 0

---
*Requirements defined: 2026-12-11*
*Last updated: 2026-12-11 after milestone v4.0 start*
