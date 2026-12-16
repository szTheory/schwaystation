# Phase 21: Hosts save, rewind and continue - Context

**Gathered:** 2026-12-13
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 21 turns the shipped state walk into a host-visible contract. It stages the libretro `.info`
deterministic save-state claim behind named tests, adds the gating run-ahead real-host check and a one-shot
recorded rewind probe, records the measured save/load cost and state size as the supported claim, and adds the
runner's save-at-frame and load-state options so a host can qualify a session, run an initial segment, and
continue from a saved state with the visible frame hash as the oracle. It does not add movies, BK2/PJM import,
netplay qualification or new state bytes; those are phases 22-23 or later seeds.

</domain>

<decisions>
## Implementation Decisions

### libretro `.info` claim and its gates
- Set `savestate = "true"` and `savestate_features = "deterministic"` as the exact literal; there is no list separator, and a typo still enables run-ahead in RetroArch, so the checker asserts the exact string. — **Reversibility:** costly — published metadata; RetroArch derives rewind, run-ahead and netplay capability from this value, so changing it later changes what every frontend exposes.
- Gate the claim in `tests/cmake/info_claims.cmake`: remove `savestate` from the unsupported list, validate it as a boolean string, require both exact values, and map `savestate` to `libretro.cheats.state` (existing envelope, cheat-table, continuation and 14 rejection controls), the new `libretro.state.deterministic` and the new `libretro.state.no_alloc`. Add matching negative controls to `tests/cmake/info_claims_self_test.cmake`: `savestate=false` fails, `savestate_features=serialized` fails, a missing key fails, an ungrounded state-test row fails, and the base `savestate=true` file passes.
- `libretro.state.deterministic` adds only the behaviour the existing tests do not cover: save and load every frame equals a straight run, repeated saves are byte-identical, the serialized size is constant across a session, and a rejected state leaves the card bytes and the media untouched. Do not duplicate the existing rejection and continuation cases; extend `libretro.cheats.state` where a session-size or post-rejection frame assertion belongs.
- The cross-lane half of SERIAL-02 is the existing `state sha256` lines in the eight lanes' `hashes.txt`: the core state body is byte-identical across the native lanes. The libretro envelope is a deterministic function of that body plus the 32-byte host header and the canonical 16,656-byte cheat table. Do not add a per-lane envelope hash; document the composition instead.
- Deterministic also derives netplay capability in RetroArch. This phase proves serialization determinism, not a netplay session; say so in `docs/libretro.md` rather than inventing a second metadata value.

### Real-host run-ahead and rewind evidence
- Run-ahead is the gating hosted real-host check under `tests/retroarch/`: config `run_ahead_enabled = "true"`, `run_ahead_frames = "1"`, `run_ahead_secondary_instance = "false"`. Use a cheap EXE fixture whose output changes between frames, assert that no `[Run-Ahead]` warning appears at all (the real message is "Run-Ahead unavailable because this core lacks deterministic save state support"), account for the one-frame future display by comparing captured frame F+1 with the runner's frame F+1, and add a run-ahead-disabled negative control that cannot match the same reference offset.
- Rewind is a one-shot local real-host probe, recorded in the phase verification as a command and an exit status. Enable `rewind_enable = "true"`, `rewind_granularity = "1"` and a `rewind_buffer_size` of at least eight states (the ~3.77 MB envelope makes the 20 MiB default too small), then drive pause, frame-advance, rewind and screenshot comparison through the Network Command Interface locally. Do not add NCI to `tests/retroarch/` or CI: UDP packets coalesce between polls, the client needs to run concurrently with RetroArch, and REWIND-01 does not name a hosted check. If NCI is unavailable in the pinned DMG, record the exact failure as the evidence gap and rely on the gating run-ahead check plus the in-process save/load tests; do not invent another harness.
- Keep the added hosted work to cheap EXE runs. The RetroArch job has a 9-minute timeout and a ~4m10s slowest step; measure the changed-head job before raising the timeout, and do not add a 1500-frame playable run to it.

### Measured save/load claim
- No timing metric enters `quality.json`: every existing metric is an exact floor/ceiling, and a microsecond bound would fail on shared-runner jitter. `state.bytes` (3,757,758) remains the only CI-enforced half of the claim.
- Add `libretro.state.cost` in `tests/libretro/host.c` printing `serialize_size=`, `serialize_us=` and `unserialize_us=` (warm p50 over about 100 frames, Release) so the measurement covers the exact path RetroArch calls, including the envelope header, cheat table and CRC-32. Run it once locally; record the measured value, host, date, exact command, exit status and a comparison with the 16.6 ms NTSC frame budget in `docs/libretro.md`. Do not add a hosted job-summary trend line; nothing reads it.
- State the envelope composition so an envelope-only change is visibly stale: 3,774,446 bytes = 32-byte host header + 16,656-byte canonical cheat table + 3,757,758-byte core body. Re-measure when the state format, behaviour revision or envelope changes.
- Do not fold the cards-included size (+262,152 bytes) into the ordinary-state claim.

### Runner continuation
- Add exactly two options: `--state-at-frame N:FILE` writes one ordinary state after frame N completes, and `--load-state FILE` loads one before frame 1. — **Reversibility:** costly — public CLI grammar is a host contract; Playstead's adapter pins the runner's arguments.
- Both require `--save-dir DIR`; they are mutually exclusive; `--load-state` requires an explicit `--frames N` and rejects `--bench`; both reject `--probe`. Frame numbering is absolute. After a load, read K from the state with `schway_state_visit` field `instance.frame` and require K < N; the loop starts at K+1.
- `--state-at-frame` writes after frame N completes, after the frame status and fault check and before the mailbox, hook and signal checks, like `--png`. Write through the existing temp-to-fsync-to-rename card pattern so SIGTERM cannot leave a partial state. A run that ends before frame N writes no state and is not an error.
- Use ordinary states with default flags; never `SCHWAY_STATE_INCLUDE_CARDS` and never `SCHWAY_STATE_LOAD_IGNORE_DISC`. Cards persist through `--save-dir` as `<basename>.srm` and `<basename>.1.mcr`. Save at the end of the initial segment so the state and the card flush share one timeline.
- Exit statuses: 2 for grammar, bounds or exclusions; 1 for a missing or unreadable state or a write failure; 5 for a rejected state or a file above 4,194,304 bytes. Add 5 to `runner/exit_status.h`, `--help` and `docs/runner.md`; DEC.71 already names it, and the header says a status enters the table when the runner first returns it.
- `runner.continue` is portable and runs on the normal runner: seed two card directories with `memcard_roundtrip.exe`; take a baseline `gpu_motion.exe --frames 120 --hash --hash-state`; run the initial segment `--frames 60 --state-at-frame 60:STATE_A`; continue `--frames 120 --load-state STATE_A --hash --hash-state`; assert the frame-120 and state hashes equal the baseline; assert both card files exist and are 131,072 bytes; assert STATE_A and STATE_B from different card directories are byte-identical. Negative controls: truncated state exits 5, missing state exits 1, K equal to N exits 2, both options exit 2, no save-dir exits 2, a state frame above the frame cap exits 2. Add a disc case that uses `--hash` only, because `--hash-state` is rejected with `--disc`, to cover the Playstead-shaped path.

### Load validates without allocating
- `core.state.load_no_alloc` uses the counting allocator in `tests/alloc.h`: snapshot allocation counts after instance creation, then prove a valid load and each rejection class leave allocs, frees and bytes unchanged.
- `libretro.state.no_alloc` adds test-only `SCHWAYSTATION_LIBRETRO_TESTING` allocation counters around `lr_alloc` and `lr_free`, resets them before `retro_unserialize`, and asserts zero module allocations during a valid load and a rejected load. Keep the counters out of release builds.
- Document the load-validates-without-allocating contract in `docs/embedding.md`.

### Documentation and CI bookkeeping
- Update `docs/libretro.md` (claim, envelope, measured cost, rewind and run-ahead), `docs/runner.md` (new options, exit 5), `docs/embedding.md` (no-alloc load), `docs/saves.md` (continuation) and `docs/testing.md` (host checks); remove the `libretro/libretro.c` comment that says the `.info` claim stays disabled.
- Changing `tests/retroarch/action.yml` invalidates `quality.json` `ci.critical_path_s.workload_sha256`: measure the changed-head job, refresh the fingerprint with the run URL, and update `tests/cmake/workflows.cmake` if the step sequence or `timeout-minutes` changes.

### Decided autonomously
- [Run-ahead] Q: "Which fixture should the hosted check use?" → Selected: "a cheap EXE with changing output at 59/60 frames" — a test-local choice is cheap to swap.
- [Rewind] Q: "Hosted gate or one-shot probe?" → Selected: "one-shot local NCI probe recorded as evidence" — no repository gate is added, so the choice is cheap to revisit.
- [Measurement] Q: "Should save/load cost become a quality.json metric?" → Selected: "no; a docs claim plus a one-shot producer" — a docs edit is local and reversible.
- [Measurement] Q: "Where should the cost producer live?" → Selected: "tests/libretro/host.c, the real envelope path" — a test case is local.
- [Continuation] Q: "How should the runner read the saved frame number?" → Selected: "the public visitor field instance.frame" — no new parser or private header.
- [Continuation] Q: "How should the state file be written?" → Selected: "reuse the card temp-to-fsync-to-rename pattern" — an internal helper reuse.
- [No-alloc] Q: "Core test, libretro counter, or both?" → Selected: "both, with the module counter test-only" — test-only code is cheap to remove.
- [Cross-lane] Q: "Add an envelope hash to hashes.txt?" → Selected: "no; the core body hashes already compare, and the envelope is documented as deterministic" — avoids per-lane module runs.

### Claude's Discretion
- Exact fixture frames, the p50 sample count, the rewind buffer size above the eight-state minimum, and the wording of the docs.
- Whether the disc continuation case runs inside `runner.continue` or as a sibling case, within the plan budget.

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets
- `libretro/libretro.c`: `retro_serialize`, `retro_unserialize`, `retro_serialize_size`, the `SCHL` envelope constants, `lr_state_checksum`, `lr_alloc` and `lr_free`.
- `libretro/schwaystation_libretro.info.in` and `tests/cmake/info_claims.cmake`: the claim-to-test mapping and the generated `.info`.
- `tests/libretro/host.c`: the in-process frontend, `save_libretro_state`, the cheat-state continuation and rejection controls, and the module dlopen path.
- `tests/retroarch/action.yml`, `run_retroarch.cmake`, `test.cfg.in` and `verify.py`: the pinned RetroArch 1.22.2 harness, BSV replay and screenshot comparison.
- `runner/main.c`: the `N:FILE` parser, the frame loop, `print_state_hash`, the card import/flush path, and the temp-to-fsync-to-rename writer in `host/cards.c`.
- `include/schwaystation.h`: the state API, `schway_state_options` and the two flags; `src/state.c`: the six-pass walk and `instance.frame`.
- `tests/core/test_state.c` and `tests/alloc.h`: the fork harness and the counting allocator.

### Established Patterns
- One field list drives every state pass; the body CRC covers every byte after the header; the visitor reports fields in host order.
- Size-tagged structs, append-only statuses, caller-owned buffers and validate-then-apply (DEC.75).
- Each test registers a named case in `tests/<dir>/tests.cmake` and a line in `tests/<dir>/inventory.txt`.
- Host checks live under `tests/retroarch/`; in-process host behaviour lives under `tests/libretro/`; the runner's exit table is defined once in `runner/exit_status.h`.

### Integration Points
- `libretro/schwaystation_libretro.info.in`, `tests/cmake/info_claims.cmake`, `tests/cmake/info_claims_self_test.cmake`, `tests/libretro/inventory.txt`, `tests/libretro/host.c`.
- `tests/retroarch/action.yml`, `run_retroarch.cmake`, `test.cfg.in`, `verify.py`.
- `runner/main.c`, `runner/exit_status.h`, `tests/runner/tests.cmake`, `tests/runner/inventory.txt`.
- `tests/core/test_state.c`, `tests/core/inventory.txt`, `tests/core/tests.cmake`, `tests/alloc.h`.
- `quality.json`, `tests/cmake/quality.cmake`, `tests/cmake/workflows.cmake`, `scripts/ci-critical-path.sh`.
- `docs/libretro.md`, `docs/runner.md`, `docs/embedding.md`, `docs/saves.md`, `docs/testing.md`, and the `libretro.c` claim comment.

</code_context>

<specifics>
## Specific Ideas

The state body is already byte-identical across the eight native lanes; this phase stages the claim and proves the host paths, not new state bytes. The libretro envelope is 3,774,446 bytes for the current format, while the core body is 3,757,758. The runner's `--hash-state` is rejected with `--disc`, so disc continuation uses the visible frame hash. The deterministic metadata value also derives netplay capability in RetroArch; the claim covers serialization determinism, and netplay itself is not tested here.

</specifics>

<deferred>
## Deferred Ideas

- Netplay qualification: the deterministic claim derives netplay capability, but no netplay session is tested in this phase; revisit only if a host asks or a recurring defect appears.
- A hosted rewind gate: the one-shot local probe satisfies REWIND-01; add a CI check only if rewind regresses in the field.
- Movies and `--record`: phase 22.

</deferred>
