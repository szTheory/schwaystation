# Phase 21: Hosts save, rewind and continue - Research

**Researched:** 2026-12-14
**Domain:** libretro serialization claim, RetroArch run-ahead/rewind host paths, runner state continuation
**Confidence:** HIGH

## Summary

Phase 21 is a delta over a shipped state format and a shipped libretro envelope. The code already
round-trips states through `retro_serialize` / `retro_unserialize`, already rejects invalid envelopes
before touching the core, already keeps `retro_serialize_size` constant for a session, and already
compares `state sha256` lines across all native lanes. What is missing is (a) the published `.info`
claim and its gate, (b) an in-process proof of determinism and no-allocation load, (c) a measured
save/load cost producer, (d) one hosted run-ahead check plus one local rewind probe, and (e) two runner
options that let a host save after frame N and resume from that state.

The three technical facts that most shape planning:

1. RetroArch maps `savestate = "true"` plus `savestate_features = "deterministic"` to
   `CORE_INFO_SAVESTATE_DETERMINISTIC` (level 3). Run-ahead and netplay require level 3; rewind requires
   only level 2 (`serialized`). A core info file without `savestate_features` is treated as below
   deterministic, so the current file disables run-ahead.
2. With `run_ahead_frames = 1`, RetroArch displays the frame one step in the future: a capture taken at
   frontend `--max-frames=N` matches the runner's frame `N+1`, not `N`. The disabled control must compare
   against the same `N+1` reference and must fail to match.
3. `schway_state_visit` exposes `instance.frame` as one `uint64_t` (count 1, width 8). The runner must read
   8 bytes, not 4, and a state written after frame N has K == N, so a continuation needs `N > K` and
   starts its loop at `K+1`.

**Primary recommendation:** Land the claim and its gates first (tests in place before the metadata
changes), then the runner continuation, then the host checks and the measured claim. Treat the envelope
size `3,774,446 = 32 + 16,656 + 3,757,758` as a documented constant and assert it in the cost producer;
leave `quality.json` `state.bytes` at the core-body value `3,757,758`.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Serialize/unserialize state | API / core library (`libretro/libretro.c` envelope + `src/state.c`) | — | The core owns the bytes; the adapter only wraps them with a header and cheat table |
| `.info` capability claim | Core metadata (`libretro/schwaystation_libretro.info.in`) | Repository gate (`tests/cmake/info_claims.cmake`) | The claim is data; a CMake gate maps it to registered host tests |
| Run-ahead / rewind host behaviour | Frontend (RetroArch) | Core serialization | RetroArch owns the rollback loop; the core supplies deterministic, constant-size states |
| Measured save/load cost | In-process host test (`tests/libretro/host.c`) | Docs claim (`docs/libretro.md`) | The producer must exercise the exact envelope path RetroArch calls |
| Runner continuation | Headless runner (`runner/main.c`) | Host card helper (`host/cards.c`) | The runner owns the CLI and file I/O; the core owns state load/apply |
| Cross-lane determinism | CI hash lanes (`tests/cmake/hashes.cmake`) | `runner/main.c --hash-state` | The existing `state sha256` lines already compare the core body across lanes |

## Project Constraints (from CLAUDE.md)

Actionable directives that constrain this phase:

- **No floating point in the core.** The cost producer's timing belongs to the host test, never the core.
- **Deterministic, bounded core.** Same inputs must give the same frame/audio/state hashes on every
  platform; all state lives in the instance; the core never reads a clock, file or environment.
- **Test and docs together, within budgets.** Every behaviour change lands with a test that
  `cmake --workflow --preset ci` runs. Public header stays terse; behaviour prose lives in `docs/`.
- **Automation-first verification.** The owner verifies nothing by default. A check with no recurring
  value is run once by the agent and recorded as a command and exit status (the rewind probe qualifies).
- **Proportional gates.** Repository-check code is CMake `-P` or POSIX sh with an absolute line budget per
  phase. Keep real-host end-to-end code under `tests/retroarch/`, retain every named predicate, and review
  for duplication. Do not add a fixed LOC ceiling without evidence.
- **Plan shape.** Plan 1 lands the CMake skeleton and per-directory test inventories; later plans run in
  parallel waves where they share no inventory or header, sequentially where they do. A plan past 30
  minutes is split. No test is "non-gating".
- **No invented ceremony.** No attempt quotas, admission ceremonies, lifetime counters or privileged OS
  queries. A session is bounded by time and tokens only.
- **Branch and PR.** Never commit on `main`; phase branch `phase/21-hosts-save-rewind-and-continue`
  already exists. Commits end with the project's attribution line.
- **Evidence is a command, exit status and run URL**, never a committed log.
- **Pins are public.** RetroArch is pinned at 1.22.2 by SHA-256; fetched with `scripts/fetch-pin.sh`.
- **Style.** Small modules, fixed-width types, `schway_` / `schway__<module>_` names; no planning IDs in
  code, test names or user docs. No other emulator's identifiers.
- **CI efficiency.** Inspect critical-path time and cost; run cheap consistency checks first; before
  expensive hosted runs maximize local evidence; name and remove task-owned Docker resources.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

#### libretro `.info` claim and its gates
- Set `savestate = "true"` and `savestate_features = "deterministic"` as the exact literal; there is no list separator, and a typo still enables run-ahead in RetroArch, so the checker asserts the exact string. — **Reversibility:** costly — published metadata; RetroArch derives rewind, run-ahead and netplay capability from this value, so changing it later changes what every frontend exposes.
- Gate the claim in `tests/cmake/info_claims.cmake`: remove `savestate` from the unsupported list, validate it as a boolean string, require both exact values, and map `savestate` to `libretro.cheats.state` (existing envelope, cheat-table, continuation and 14 rejection controls), the new `libretro.state.deterministic` and the new `libretro.state.no_alloc`. Add matching negative controls to `tests/cmake/info_claims_self_test.cmake`: `savestate=false` fails, `savestate_features=serialized` fails, a missing key fails, an ungrounded state-test row fails, and the base `savestate=true` file passes.
- `libretro.state.deterministic` adds only the behaviour the existing tests do not cover: save and load every frame equals a straight run, repeated saves are byte-identical, the serialized size is constant across a session, and a rejected state leaves the card bytes and the media untouched. Do not duplicate the existing rejection and continuation cases; extend `libretro.cheats.state` where a session-size or post-rejection frame assertion belongs.
- The cross-lane half of SERIAL-02 is the existing `state sha256` lines in the eight lanes' `hashes.txt`: the core state body is byte-identical across the native lanes. The libretro envelope is a deterministic function of that body plus the 32-byte host header and the canonical 16,656-byte cheat table. Do not add a per-lane envelope hash; document the composition instead.
- Deterministic also derives netplay capability in RetroArch. This phase proves serialization determinism, not a netplay session; say so in `docs/libretro.md` rather than inventing a second metadata value.

#### Real-host run-ahead and rewind evidence
- Run-ahead is the gating hosted real-host check under `tests/retroarch/`: config `run_ahead_enabled = "true"`, `run_ahead_frames = "1"`, `run_ahead_secondary_instance = "false"`. Use a cheap EXE fixture whose output changes between frames, assert that no `[Run-Ahead]` warning appears at all (the real message is "Run-Ahead unavailable because this core lacks deterministic save state support"), account for the one-frame future display by comparing captured frame F+1 with the runner's frame F+1, and add a run-ahead-disabled negative control that cannot match the same reference offset.
- Rewind is a one-shot local real-host probe, recorded in the phase verification as a command and an exit status. Enable `rewind_enable = "true"`, `rewind_granularity = "1"` and a `rewind_buffer_size` of at least eight states (the ~3.77 MB envelope makes the 20 MiB default too small), then drive pause, frame-advance, rewind and screenshot comparison through the Network Command Interface locally. Do not add NCI to `tests/retroarch/` or CI: UDP packets coalesce between polls, the client needs to run concurrently with RetroArch, and REWIND-01 does not name a hosted check. If NCI is unavailable in the pinned DMG, record the exact failure as the evidence gap and rely on the gating run-ahead check plus the in-process save/load tests; do not invent another harness.
- Keep the added hosted work to cheap EXE runs. The RetroArch job has a 9-minute timeout and a ~4m10s slowest step; measure the changed-head job before raising the timeout, and do not add a 1500-frame playable run to it.

#### Measured save/load claim
- No timing metric enters `quality.json`: every existing metric is an exact floor/ceiling, and a microsecond bound would fail on shared-runner jitter. `state.bytes` (3,757,758) remains the only CI-enforced half of the claim.
- Add `libretro.state.cost` in `tests/libretro/host.c` printing `serialize_size=`, `serialize_us=` and `unserialize_us=` (warm p50 over about 100 frames, Release) so the measurement covers the exact path RetroArch calls, including the envelope header, cheat table and CRC-32. Run it once locally; record the measured value, host, date, exact command, exit status and a comparison with the 16.6 ms NTSC frame budget in `docs/libretro.md`. Do not add a hosted job-summary trend line; nothing reads it.
- State the envelope composition so an envelope-only change is visibly stale: 3,774,446 bytes = 32-byte host header + 16,656-byte canonical cheat table + 3,757,758-byte core body. Re-measure when the state format, behaviour revision or envelope changes.
- Do not fold the cards-included size (+262,152 bytes) into the ordinary-state claim.

#### Runner continuation
- Add exactly two options: `--state-at-frame N:FILE` writes one ordinary state after frame N completes, and `--load-state FILE` loads one before frame 1. — **Reversibility:** costly — public CLI grammar is a host contract; Playstead's adapter pins the runner's arguments.
- Both require `--save-dir DIR`; they are mutually exclusive; `--load-state` requires an explicit `--frames N` and rejects `--bench`; both reject `--probe`. Frame numbering is absolute. After a load, read K from the state with `schway_state_visit` field `instance.frame` and require K < N; the loop starts at K+1.
- `--state-at-frame` writes after frame N completes, after the frame status and fault check and before the mailbox, hook and signal checks, like `--png`. Write through the existing temp-to-fsync-to-rename card pattern so SIGTERM cannot leave a partial state. A run that ends before frame N writes no state and is not an error.
- Use ordinary states with default flags; never `SCHWAY_STATE_INCLUDE_CARDS` and never `SCHWAY_STATE_LOAD_IGNORE_DISC`. Cards persist through `--save-dir` as `<basename>.srm` and `<basename>.1.mcr`. Save at the end of the initial segment so the state and the card flush share one timeline.
- Exit statuses: 2 for grammar, bounds or exclusions; 1 for a missing or unreadable state or a write failure; 5 for a rejected state or a file above 4,194,304 bytes. Add 5 to `runner/exit_status.h`, `--help` and `docs/runner.md`; DEC.71 already names it, and the header says a status enters the table when the runner first returns it.
- `runner.continue` is portable and runs on the normal runner: seed two card directories with `memcard_roundtrip.exe`; take a baseline `gpu_motion.exe --frames 120 --hash --hash-state`; run the initial segment `--frames 60 --state-at-frame 60:STATE_A`; continue `--frames 120 --load-state STATE_A --hash --hash-state`; assert the frame-120 and state hashes equal the baseline; assert both card files exist and are 131,072 bytes; assert STATE_A and STATE_B from different card directories are byte-identical. Negative controls: truncated state exits 5, missing state exits 1, K equal to N exits 2, both options exit 2, no save-dir exits 2, a state frame above the frame cap exits 2. Add a disc case that uses `--hash` only, because `--hash-state` is rejected with `--disc`, to cover the Playstead-shaped path.

#### Load validates without allocating
- `core.state.load_no_alloc` uses the counting allocator in `tests/alloc.h`: snapshot allocation counts after instance creation, then prove a valid load and each rejection class leave allocs, frees and bytes unchanged.
- `libretro.state.no_alloc` adds test-only `SCHWAYSTATION_LIBRETRO_TESTING` allocation counters around `lr_alloc` and `lr_free`, resets them before `retro_unserialize`, and asserts zero module allocations during a valid load and a rejected load. Keep the counters out of release builds.
- Document the load-validates-without-allocating contract in `docs/embedding.md`.

#### Documentation and CI bookkeeping
- Update `docs/libretro.md` (claim, envelope, measured cost, rewind and run-ahead), `docs/runner.md` (new options, exit 5), `docs/embedding.md` (no-alloc load), `docs/saves.md` (continuation) and `docs/testing.md` (host checks); remove the `libretro/libretro.c` comment that says the `.info` claim stays disabled.
- Changing `tests/retroarch/action.yml` invalidates `quality.json` `ci.critical_path_s.workload_sha256`: measure the changed-head job, refresh the fingerprint with the run URL, and update `tests/cmake/workflows.cmake` if the step sequence or `timeout-minutes` changes.

### Claude's Discretion
- Exact fixture frames, the p50 sample count, the rewind buffer size above the eight-state minimum, and the wording of the docs.
- Whether the disc continuation case runs inside `runner.continue` or as a sibling case, within the plan budget.

### Deferred Ideas (OUT OF SCOPE)
- Netplay qualification: the deterministic claim derives netplay capability, but no netplay session is tested in this phase; revisit only if a host asks or a recurring defect appears.
- A hosted rewind gate: the one-shot local probe satisfies REWIND-01; add a CI check only if rewind regresses in the field.
- Movies and `--record`: phase 22.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| SERIAL-01 | `retro_serialize`, `retro_unserialize` and `retro_serialize_size` round-trip the state with a constant size for a session, and a rejected state leaves the running instance and its media unchanged. | Existing envelope path verified in `libretro/libretro.c`; new `libretro.state.deterministic` adds save/load-every-frame, byte-identical repeat saves, constant size, and post-rejection card/media invariance. |
| SERIAL-02 | The `.info` `deterministic` serialization claim is staged behind tests that prove byte-identical states across the native lanes and a load path that validates without allocating. | `.info` gate changes in `tests/cmake/info_claims*.cmake`; new `libretro.state.no_alloc`; new `core.state.load_no_alloc`; existing `state sha256` lines in the eight lane `hashes.txt` files. |
| REWIND-01 | A player can use RetroArch's rewind with the core, and the measured per-frame save/load cost and state size are recorded as the supported claim. | One-shot local NCI probe (pause/frame-advance/rewind/screenshot) recorded as command + exit status; `libretro.state.cost` prints `serialize_size=`, `serialize_us=`, `unserialize_us=`; docs claim in `docs/libretro.md`. |
| REWIND-02 | A player can use RetroArch's run-ahead with the core, with the same measured claim and the real-host checks kept under `tests/retroarch/`. | Hosted run-ahead step using `run_ahead_enabled=true`, `run_ahead_frames=1`, `run_ahead_secondary_instance=false`; no `[Run-Ahead]` warning; capture at N compared to runner frame N+1; disabled negative control. |
| CONTINUE-01 | A host can qualify a session, run the initial segment, and continue from a saved state, with the visible-state hash as the oracle and the save directory holding the two card files. | New `--state-at-frame N:FILE` and `--load-state FILE`; `runner.continue` with baseline/initial/continue hashes, two 131,072-byte cards, deterministic state bytes, and negative controls; disc case with `--hash` only. |
</phase_requirements>

## Standard Stack

This phase adds no external packages, no new runtime dependencies and no new languages. The stack is the
repository's existing one.

### Core

| Library / Tool | Version | Purpose | Why Standard |
|----------------|---------|---------|--------------|
| C17 library | in-repo | State save/load/visit and the libretro envelope | Existing, frozen state format 22 with behaviour revision; no new bytes this phase |
| CMake + CTest | 4.4.3 locally | Test registration and gates | Every behaviour change lands as a `schway_add_test` case |
| libretro core ABI | vendored `libretro.h` | `retro_serialize*`, `retro_unserialize` | Existing adapter; visibility and exports already gated by `abi.symbols` |
| RetroArch | pinned 1.22.2 | Real frontend for run-ahead and rewind | Pinned DMG fetched by `scripts/fetch-pin.sh retroarch-dmg` |
| Python 3 | 3.15.2 locally | `tests/retroarch/verify.py` image/BSV comparisons | Existing harness |

### Supporting

| Library / Tool | Version | Purpose | When to Use |
|----------------|---------|---------|-------------|
| `sips` | macOS system | PNG metadata normalization and BMP conversion | Any real-host screenshot comparison |
| pinned FFmpeg | media-tools build | Scale/normalize captures to 320x240 | Run-ahead screenshot comparison |
| `netcat` / a small concurrent client | host | Network Command Interface for the one-shot rewind probe | Local rewind evidence only |
| `gh` | 2.106.1 locally | Record run URL and refresh the CI fingerprint | Ship bookkeeping |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| `gpu_motion.exe` for run-ahead | `pad_counter.exe` | `pad_counter` needs an input script to change output; `gpu_motion` changes every frame with no input, so the future-frame offset is unambiguous |
| One-shot local rewind probe | Hosted NCI gate | NCI coalesces UDP packets, needs a concurrent client, and adds harness machinery for no recurring value |
| Docs cost claim | `quality.json` timing metric | Microsecond bounds would fail on shared-runner jitter; exact floors/ceilings cannot express this |

**Installation:** none. `npm/pip/cargo install` does not apply.

**Version verification:** the only externally versioned dependency is the pinned RetroArch DMG; `pins.txt`
records `retroarch-dmg 1.22.2` with SHA-256 `81b79121ba26d539064ae13b4d0419a120c3d165afbe656cf5f5412b15fdb434`.

## Package Legitimacy Audit

No external package is installed by this phase. The Package Legitimacy Gate does not apply.

| Package | Registry | Age | Downloads | Source Repo | Verdict | Disposition |
|---------|----------|-----|-----------|-------------|---------|-------------|
| *(none)* | — | — | — | — | — | Not applicable |

**Packages removed due to [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

## Architecture Patterns

### System Architecture Diagram

```
                  ┌──────────────────────────────────────────────┐
   runner CLI ───▶│ options parse / validation (exit 2)          │
                  └───────────────┬──────────────────────────────┘
                                  │
                  ┌───────────────▼──────────────────────────────┐
                  │ load content (BIOS/EXE/disc) + cards from     │
                  │ --save-dir                                    │
                  └───────────────┬──────────────────────────────┘
                                  │  --load-state FILE
                  ┌───────────────▼──────────────────────────────┐
                  │ read ≤4 MiB file → schway_load_state          │
                  │ (validate-then-apply; failure → exit 5)      │
                  │ visitor(instance.frame) → K; require K < N    │
                  └───────────────┬──────────────────────────────┘
                                  │
        ┌─────────────────────────▼─────────────────────────────┐
        │ frame loop  n = K+1 … N                                │
        │   input snapshot → schway_run_frame                    │
        │   status/fault checks                                  │
        │   if n == state_frame: write atomic temp→fsync→rename  │
        │   mailbox / hook / signal checks                       │
        └─────────────────────────┬─────────────────────────────┘
                                  │
       hash outputs (--hash, --hash-state) → card flush → exit
```

The libretro path is parallel and already implemented:

```
RetroArch run-ahead loop
   retro_serialize_size()  ── constant 3,774,446
   retro_serialize(buf)    ── header + cheat table + core body + CRC-32
   retro_run()
   retro_unserialize(buf)  ── envelope validated, core validated, then apply
```

### Recommended Project Structure

No new directories. Edits land in existing owners:

```
libretro/
├── schwaystation_libretro.info.in   # savestate + savestate_features
└── libretro.c                       # remove stale comment; test-only alloc counters
tests/
├── cmake/info_claims.cmake          # claim → test mapping
├── cmake/info_claims_self_test.cmake# negative controls
├── libretro/host.c                  # deterministic, no_alloc, cost cases
├── libretro/tests.cmake             # register new cases
├── libretro/inventory.txt           # add case names
├── core/test_state.c                # core.state.load_no_alloc
├── core/tests.cmake / inventory.txt # register it
├── runner/tests.cmake               # runner.continue
├── runner/inventory.txt             # runner.continue
└── retroarch/                       # run-ahead step + config
runner/
├── main.c                           # two new options, load/save wiring
└── exit_status.h                    # add status 5
```

### Pattern 1: Claim staged behind tests

**What:** Change the `.info` value only after the checker requires the exact value and the tests it maps
to exist.
**When to use:** Any published capability claim.
**Example (current gate to modify):**

```cmake
# tests/cmake/info_claims.cmake:102-104 (verbatim)
foreach(unsupported IN ITEMS savestate load_subsystem)
  require_value(${unsupported} false "unsupported ${unsupported} claim must remain false")
endforeach()
```

After the change: `load_subsystem` stays in the unsupported list; `savestate` moves to a boolean check
and a `require_value(savestate true ...)`; `savestate_features` gets an explicit
`require_value(savestate_features deterministic ...)`; the true-claim mapping loop gains
`savestate` → `libretro.cheats.state;libretro.state.deterministic;libretro.state.no_alloc`.

### Pattern 2: Validate-then-apply envelope (already present)

**What:** Decode the cheat table into a stack candidate, validate the core state with
`schway__state_load_diagnostic`, and only then commit `lr_cheats = candidate`.
**When to use:** Any host state load. Do not restructure this; extend tests around it.

```c
/* libretro/libretro.c:2496-2509 (verbatim) */
    schway__host_cheats candidate;
    if (!schway__host_cheats_decode(&candidate, bytes + cheat_offset, cheat_size)) {
        lr_log_state_rejection("load state", "invalid cheat state");
        return false;
    }
    schway_status status = schway__state_load_diagnostic(
        inst, bytes + core_offset, core_size, &core_diagnostic, 0u);
    if (status != SCHWAY_STATUS_OK) {
        lr_log_state_detail_rejection("load state", schway_status_string(status),
                                      &core_diagnostic);
        return false;
    }
    lr_cheats = candidate;
```

### Pattern 3: Atomic host file replacement (reuse for states)

**What:** Write a sibling temporary, `fsync`, close, then `rename` over the destination. Already used by
cards ([`host/cards.h:59-60`](host/cards.h) declares `schway_host_card_save_atomic(const char *path, const void *bytes, size_t size);`;
`host/cards.c` builds `"%s.schwaystation.tmp.%u"` and renames).

**When to use:** `--state-at-frame` writes. A SIGTERM between frames must never leave a partial state.

### Pattern 4: Reader via the public visitor

**What:** Read `instance.frame` through `schway_state_visit` instead of adding a private parser.
**When to use:** `--load-state` needs K after load.

```c
/* runner/main.c:1865-1878 (verbatim, adapted pattern) */
static void pc_field(void *user, const char *name, const void *data, uint32_t count,
                     uint32_t width)
{
    if (strcmp(name, "cpu.pc") == 0 && count == 1u && width == 4u) {
        memcpy(user, data, 4u);
    }
}
```

For frame, the field is `"instance.frame"` with `count == 1u && width == 8u`:
`src/state.c:35` `static const char name_frame[] = "instance.frame";` and
`src/state.c:136` `(void)schway__state_u64(io, name_frame, &inst->frame, 0u, SCHWAY__STATE_FRAME_MAX);`.

### Anti-Patterns to Avoid

- **Changing the `.info` first and the gate second.** The checker's generic true-claim loop fails any
  unmapped `true` claim, and the claim would be published before its tests exist.
- **Asserting `savestate_features` is merely nonempty.** RetroArch treats anything other than `basic` or
  `serialized` as deterministic, so a typo still enables run-ahead. Assert the exact string.
- **Comparing a run-ahead capture to runner frame N.** With one frame of run-ahead the frontend shows
  N+1.
- **Adding a 1500-frame playable run to the RetroArch job.** The job has a 9-minute timeout and a
  ~4m10s slowest step.
- **Encoding cards into the continuation state.** Ordinary states exclude cards; the save directory owns
  the two card files.
- **Adding a new timing metric to `quality.json`.** Exact floor/ceiling metrics cannot express jitter.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Atomic state file write | New temp/rename code | `schway_host_card_save_atomic` (or a factored helper sharing its temp→fsync→rename) | SIGTERM safety and Windows `MoveFileExA` already handled |
| Frame-number read from a state | A private state parser | `schway_state_visit` with `instance.frame` | One field list drives save/load/visit |
| Cost measurement clock | A core clock | Host-side `clock_gettime(CLOCK_MONOTONIC)` in `tests/libretro/host.c` | The core must never read a wall clock |
| Image comparison | A new image diff | `tests/retroarch/verify.py compare` / `pixel-control` / `dimension-control` | Existing tolerant, named predicates |
| Envelope validation | Duplicate checks in a new test harness | Existing `libretro.cheats.state` helpers (`libretro_state_expect_*`) | 14 rejection controls already proven |
| CI workflow assertion | Hand-parse YAML | `tests/cmake/workflows.cmake` `yaml_job_has` | Existing exact-sequence gate |

**Key insight:** Every primitive this phase needs already exists. The phase is wiring, gates and
evidence, not new machinery.

## Common Pitfalls

### Pitfall 1: The `.info` checker rejects its own new claim
**What goes wrong:** Adding `savestate = "true"` makes the generic loop at
`tests/cmake/info_claims.cmake:105-133` demand a test mapping; without a branch, configure fails with
"no test mapping for true .info claim savestate".
**Why it happens:** The "unsupported" loop and the "true claim mapping" loop are separate.
**How to avoid:** In one change: remove `savestate` from the unsupported loop, add explicit boolean and
exact-value checks, and add the `savestate` branch to the mapping loop.
**Warning signs:** `libretro .info claims guard failed` during configure.

### Pitfall 2: `savestate_features` is silently ungated
**What goes wrong:** The generic loop only inspects lines matching `^([a-z_]+) = "true"$`. A
`savestate_features = "deterministic"` line never enters it.
**Why it happens:** The value is not `true`.
**How to avoid:** Add an explicit `require_value(savestate_features deterministic ...)` plus self-test
controls for `serialized`, a missing key, and a typo.
**Warning signs:** A test edit can change the claim without failing the gate.

### Pitfall 3: Run-ahead off-by-one
**What goes wrong:** The capture at `--max-frames=59` equals the runner's frame 60, so comparing it with
runner frame 59 fails, or a vacuous control passes.
**Why it happens:** RetroArch presents the future frame (N+1) while consuming input for N.
**How to avoid:** Name the reference offset explicitly; compare enabled capture N to runner N+1. The
disabled control compares its capture N to the same runner N+1 and must fail to match.
**Warning signs:** Enabled and disabled captures are byte-identical (fixture does not change per frame).

### Pitfall 4: Rewind buffer smaller than the state population
**What goes wrong:** The 20 MiB default holds about five 3.77 MB envelopes; eight states need ~30.2 MB.
**Why it happens:** The default was sized for smaller states.
**How to avoid:** Set `rewind_buffer_size` above eight envelopes (discretion: e.g. 40 MiB), with
`rewind_granularity = "1"`.
**Warning signs:** Rewind stops earlier than the requested frame count.

### Pitfall 5: Reading `instance.frame` as 32 bits
**What goes wrong:** K is truncated or misread; the continuation loop starts at the wrong frame.
**Why it happens:** The field is `uint64_t`.
**How to avoid:** Match `count == 1u && width == 8u` and `memcpy` 8 bytes; use `uint64_t` throughout.
**Warning signs:** K equals N when it should be smaller, or the first continued frame is wrong.

### Pitfall 6: Inputs re-applied after a load
**What goes wrong:** `schway__inputs_apply_frame` applies every event with `frame <= frame`, so the first
continued iteration (K+1) re-applies events that occurred before K.
**Why it happens:** Continuation starts the cursor at zero.
**How to avoid:** Keep the `runner.continue` fixture input-free; if inputs are used, confirm lid/disc/input
events are idempotent at the loaded state, or advance the cursor to the first event after K without
applying it.
**Warning signs:** A disc-swap or lid event from before K changes the instance or causes a disc-identity
refusal.

### Pitfall 7: `--hash-state` with `--disc`
**What goes wrong:** The disc continuation case exits 2.
**Why it happens:** `runner/main.c:1075-1076` rejects the combination.
**How to avoid:** Use `--hash` only for the disc case.
**Warning signs:** "usage: --hash-state is unavailable with --disc".

### Pitfall 8: Exit 5 missing from the docs table
**What goes wrong:** `tests/cmake/exit_table.cmake` compares every `--help` row against `docs/runner.md`
and counts rows both ways.
**Why it happens:** The status is added to the header but not the doc, or vice versa.
**How to avoid:** Add status 5 to `runner/exit_status.h`, and the exact same line to `docs/runner.md`.
**Warning signs:** `exit_table: docs/runner.md lacks the exit status line ...` or a row-count mismatch.

### Pitfall 9: Envelope size conflated with core-body size
**What goes wrong:** Updating `quality.json` `state.bytes` to 3,774,446 breaks the hosted producer.
**Why it happens:** `state.bytes` is the core body (`3757758`); the envelope is `3774446`.
**How to avoid:** Leave `quality.json` unchanged; assert the envelope composition in the cost producer
and docs.

### Pitfall 10: CI fingerprint and workflow assertions go stale
**What goes wrong:** Adding a step to `tests/retroarch/action.yml` invalidates
`quality.json` `ci.critical_path_s.workload_sha256` and the exact `yaml_job_has` assertions in
`tests/cmake/workflows.cmake`.
**Why it happens:** The workload fingerprint covers the job's step sequence.
**How to avoid:** Update `tests/cmake/workflows.cmake:81` to include the new step name, refresh the
fingerprint from the changed-head run URL, and raise `timeout-minutes` only from a measured run.

### Pitfall 11: The libretro no-alloc counter catches create-time allocations
**What goes wrong:** The counter records the one `schway_create` allocation and the test fails.
**Why it happens:** `lr_alloc`/`lr_free` are also used for instance creation.
**How to avoid:** Load content first, then reset the test-only counters immediately before
`retro_unserialize`; assert zero for valid and rejected loads.
**Warning signs:** Nonzero allocs on the first valid load despite no allocation in the load path.

## Code Examples

### Envelope size composition (verified constants)
```c
/* libretro/libretro.c:67-69 (verbatim) */
#define LR_STATE_HEADER_SIZE 32u
#define LR_STATE_VERSION 1u
#define LR_STATE_CHECKSUM_OFFSET 20u
```
```c
/* libretro/libretro.c:2361-2370 (verbatim) */
static size_t lr_state_serialized_size(void)
{
    const size_t core_size = inst != NULL ? schway_state_size(inst) : 0u;
    const size_t envelope_size = LR_STATE_HEADER_SIZE + SCHWAY_HOST_CHEAT_SERIALIZED_SIZE;
    if (core_size == 0u || core_size > UINT32_MAX ||
        core_size > SIZE_MAX - envelope_size || core_size > UINT32_MAX - envelope_size) {
        return 0u;
    }
    return envelope_size + core_size;
}
```
`SCHWAY_HOST_CHEAT_SERIALIZED_SIZE` is `16u + 32 * (8u + 64u * 8u)` = 16,656
([`host/cheats.h:10-16`](host/cheats.h)). With the hosted core-body size 3,757,758 the envelope is
3,774,446.

### State hash covers the body only
```c
/* runner/main.c:1673-1676 (verbatim) */
/* The state's header: magic, format, behaviour revision, total size and body CRC-32, 24 bytes
   (docs/embedding.md). The hash covers the body only, so it does not depend on the format number,
   the behaviour revision or the checksum. */
#define STATE_HEADER_SIZE 24u
```

### Existing state test registration pattern
```cmake
# tests/libretro/tests.cmake:470-475 (verbatim)
foreach(case apply controls state)
  schway_add_test(NAME libretro.cheats.${case}
    COMMAND ${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:schwaystation-test-libretro-host>
      $<TARGET_FILE:schwaystation-libretro-card-test> cheats-${case}
    LABELS libretro portable TIMEOUT 30)
endforeach()
```
Add `libretro.state.deterministic`, `libretro.state.no_alloc` (and optionally `libretro.state.cost`) in
the same style, with their own `host.c` modes and `tests/libretro/inventory.txt` rows.

### Run-ahead mode in the real-host script
The existing script already supports a `MODE` and per-mode config. Add a `run-ahead` mode that appends:
```
run_ahead_enabled = "true"
run_ahead_frames = "1"
run_ahead_secondary_instance = "false"
```
and a `run-ahead-off` control setting `run_ahead_enabled = "false"`. Invoke RetroArch with
`--max-frames=N --max-frames-ss --max-frames-ss-path=...` as at
`tests/retroarch/run_retroarch.cmake:325-329`; compare the capture to the runner's frame N+1 with
`verify.py compare`. Fail the step if the saved verbose log contains `Run-Ahead` at all.

### Continuation loop start (design)
```c
/* after content and cards are loaded, before the loop */
uint64_t start_frame = 1u;
if (opt->load_state != NULL) {
    /* read ≤ 4,194,304 bytes; missing/unreadable → exit 1; oversize/rejected → exit 5 */
    /* schway_load_state(...) */
    uint64_t k = 0u;
    /* visit "instance.frame" (count 1, width 8); require k < opt->frames else exit 2 */
    start_frame = k + 1u;
}
for (uint32_t n = (uint32_t)start_frame; n <= opt->frames && status == SCHWAY__EXIT_OK; n++) {
    ...
    if (status == SCHWAY__EXIT_OK && n == opt->state_frame) {
        status = write_state_atomic(inst, opt->state_path); /* temp→fsync→rename */
    }
    /* then mailbox / hook / signal checks, exactly like --png */
}
```

### NCI rewind probe command shape (local, one-shot)
```
echo -n 'PAUSE_TOGGLE' | nc -u -w1 127.0.0.1 55355
echo -n 'FRAMEADVANCE' | nc -u -w1 127.0.0.1 55355   # repeat k times
echo -n 'SCREENSHOT'   | nc -u -w1 127.0.0.1 55355   # capture A
echo -n 'REWIND'       | nc -u -w1 127.0.0.1 55355   # repeat k times
echo -n 'SCREENSHOT'   | nc -u -w1 127.0.0.1 55355   # capture B
```
Compare A and B with `verify.py compare`; record the exact command and exit status. The RetroArch
config needs `network_cmd_enable = "true"` and `network_cmd_port = "55355"`.

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `savestate = "false"` | `savestate = "true"` + `savestate_features = "deterministic"` | This phase | RetroArch exposes rewind, run-ahead and derived netplay |
| `savestate_features = "serialized"` (rewind only) | level 3 deterministic requires complete snapshots | RetroArch 1.10+ (PR 13562) | Run-ahead requires level 3, not level 2 |
| Runner stops at frame count | Runner can save at N and resume at K+1 | This phase | Playstead-shaped continuation with card files as the oracle |

**Deprecated/outdated:**
- The comment in `libretro/libretro.c:2435-2437` that says "The .info savestate claim remains disabled
  until release evidence covers RetroArch" must be removed when the claim lands.
- `docs/libretro.md:82` ends with "This envelope does not change the `.info` save-state metadata claim."
  That sentence becomes false and must be rewritten.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | RetroArch treats any nonempty `savestate_features` other than `basic`/`serialized` as deterministic | Pitfall 2, Summary | A typo could enable run-ahead; the exact-string gate still prevents it, so risk is low |
| A2 | The pinned 1.22.2 DMG supports the Network Command Interface commands `PAUSE_TOGGLE`, `FRAMEADVANCE`, `REWIND`, `SCREENSHOT` | Code Examples, REWIND-01 | Rewind probe cannot run; CONTEXT says record the exact failure as the evidence gap |
| A3 | `SCREENSHOT` writes into the configured `screenshot_directory` and can be polled by filename | Code Examples | The rewind probe needs another capture method; use `GET_FRAME` only if the pinned build supports it |
| A4 | `gpu_motion.exe` output changes enough between consecutive frames for a run-ahead match/negative-control pair | Standard Stack, Pitfalls | The control is vacuous; choose another fixture (e.g. `spu_tone.exe`) or a frame pair with a visible difference |
| A5 | `--state-at-frame` with `--bench` is allowed because CONTEXT only bars `--bench` for `--load-state` | Runner continuation | If the intent was to bar both, a negative control is missing; decide in planning and state it |

## Open Questions (RESOLVED)

1. **Does `--state-at-frame` reject `--bench`?**
   - What we know: CONTEXT explicitly says `--load-state` rejects `--bench`; it says only "both reject
     `--probe`".
   - What's unclear: whether a bench run may also write a state.
   - Recommendation: Follow CONTEXT literally (allow it), but add a usage test documenting the choice;
     if uncertain, reject it for symmetry and record the deviation.
   - Resolution (RESOLVED): plan 21-04 allows `--state-at-frame` with `--bench` and advertises it on the
     `--bench` synopsis line; only `--load-state` rejects `--bench`, and the negative controls cover it.

2. **Where should the rewind probe's command sequence live?**
   - What we know: it is one-shot, local, and not a repository gate.
   - What's unclear: whether to commit a small helper script under `tests/retroarch/` or keep the
     sequence in the phase verification only.
   - Recommendation: Record the exact shell commands and exit statuses in `21-VERIFICATION.md`; do not
     add a script unless it earns recurring value. If a script is committed, keep it minimal and under
     `tests/retroarch/`.
   - Resolution (RESOLVED): plan 21-06 records the probe as a one-shot local command and exit status in
     the plan summary and phase verification; no script and no CI test are added.

3. **Should `libretro.state.cost` be a registered CTest?**
   - What we know: "no test is non-gating"; the producer must print measured values and run once locally.
   - What's unclear: whether a timing-printing case should run on every lane.
   - Recommendation: Register it as a real test that asserts the exact envelope size and positive
     timings while printing the p50 values. That keeps it gating without asserting a microsecond bound.
   - Resolution (RESOLVED): plan 21-01 registers `libretro.state.cost` and plan 21-05 implements it as a
     gating test that asserts the exact envelope size and positive p50 values with no microsecond ceiling.

4. **Which frames for the run-ahead check?**
   - What we know: one frame of run-ahead, cheap EXE, capture at N compares to runner N+1.
   - What's unclear: exact N.
   - Recommendation: Use a low N where the fixture visibly differs (discretion), e.g. N=59/60, and keep
     the step under a few seconds.
   - Resolution (RESOLVED): plan 21-05 uses N=59/60, requires the two runner frames to be distinct and
     keeps the check a cheap EXE run.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|-------------|-----------|---------|----------|
| CMake | Build and gates | ✓ | 4.4.3 | — |
| Ninja | Build | ✓ | 1.13.2 | — |
| Python 3 | `verify.py` | ✓ | 3.15.2 | — |
| `sips` | Image normalization | ✓ (macOS) | sips-316 | — |
| pinned RetroArch 1.22.2 | Run-ahead/rewind | ✓ | `build/RetroArch.app` present | Fetch with `scripts/fetch-pin.sh` |
| pinned FFmpeg | Run-ahead scaling | ✗ on PATH | — | Available after the media-tools build; use the pinned path from the action |
| `netcat` | Rewind NCI probe | ✓ (macOS `/usr/bin/nc`) | system | A tiny concurrent client |
| wasmtime | wasm32 lane | ✓ | 50.0.1 (pinned 48) | Laneways use the pinned 48 |
| Docker | Local `act` | ✓ | 29.5.2 | Not required for this phase |
| `gh` | Run URL / fingerprint | ✓ | 2.106.1 | — |

**Missing dependencies with no fallback:** none.
**Missing dependencies with fallback:** pinned FFmpeg is not on `PATH` but is built by the media-tools
target; the run-ahead step in CI already receives its path.

## Validation Architecture

> `workflow.nyquist_validation` is absent from `.planning/config.json`; treated as enabled.

### Test Framework
| Property | Value |
|----------|-------|
| Framework | CTest (CMake `schway_add_test`) |
| Config file | `CMakePresets.json` (`ci` workflow preset) |
| Quick run command | `ctest --preset ci -R 'libretro\.(state|cheats\.state)|core\.state\.load_no_alloc|runner\.continue|runner\.exit_table'` |
| Full suite command | `cmake --workflow --preset ci` (or `ctest --preset ci` after a build) |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| SERIAL-01 | Round-trip, constant size, rejected load preserves instance/media | integration (in-process host) | `ctest --preset ci -R '^libretro\.state\.deterministic$'` | ❌ Wave 1 (extend `tests/libretro/host.c`) |
| SERIAL-01 | Existing envelope, cheat-table and 14 rejection controls | integration | `ctest --preset ci -R '^libretro\.cheats\.state$'` | ✅ |
| SERIAL-02 | `.info` claim requires exact values and mapped tests | unit (CMake `-P`) | `ctest --preset ci -R '^libretro\.info\.claims(\.self_test)?$'` | ✅ (extend) |
| SERIAL-02 | Valid and rejected loads allocate nothing (core) | unit | `ctest --preset ci -R '^core\.state\.load_no_alloc$'` | ❌ Wave 1 |
| SERIAL-02 | Valid and rejected loads allocate nothing (module) | integration | `ctest --preset ci -R '^libretro\.state\.no_alloc$'` | ❌ Wave 1 |
| SERIAL-02 | Cross-lane byte-identical core state | CI hash comparison | `runner.hashes_file` + `hash-equality` job | ✅ |
| REWIND-01 | Rewind works in RetroArch | manual one-shot real-host probe | recorded command + exit status in verification | ❌ one-shot |
| REWIND-01 | Cost and size recorded | producer | `ctest --preset ci -R '^libretro\.state\.cost$'` (prints) + docs claim | ❌ Wave 2 |
| REWIND-02 | Run-ahead works and no warning appears | e2e (hosted) | `tests/retroarch/action.yml` step; `verify.py compare` | ❌ Wave 2 |
| REWIND-02 | Disabled control cannot match N+1 | e2e (hosted) | same step, expected compare failure | ❌ Wave 2 |
| CONTINUE-01 | Baseline == continued frame/state hashes; two cards; state bytes stable | integration | `ctest --preset ci -R '^runner\.continue$'` | ❌ Wave 1 |
| CONTINUE-01 | Negative controls (exit 1/2/5, oversize, missing save-dir) | integration | inside `runner.continue` | ❌ Wave 1 |
| CONTINUE-01 | Disc continuation with `--hash` only | integration | inside/sibling to `runner.continue` | ❌ Wave 1 |

### Sampling Rate
- **Per task commit:** the quick run for the touched suite (libretro, core or runner).
- **Per wave merge:** `ctest --preset ci` (or the affected subset plus `runner.exit_table`).
- **Phase gate:** `cmake --workflow --preset ci` green, then `/gsd-verify-work`.

### Wave 0 Gaps
- No new test framework or shared fixtures are required; all cases extend existing suites and existing
  fixtures (`gpu_motion.exe`, `memcard_roundtrip.exe`).
- Tests must be registered before the claim lands: `tests/libretro/inventory.txt`,
  `tests/libretro/tests.cmake`, `tests/core/inventory.txt`, `tests/core/tests.cmake`,
  `tests/runner/inventory.txt`, `tests/runner/tests.cmake`.
- No framework install needed (CMake/CTest already present).

## Security Domain

> `security_enforcement` is absent from `.planning/config.json`; treated as enabled.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | — |
| V3 Session Management | no | — |
| V4 Access Control | no | — |
| V5 Input Validation | yes | Envelope magic/version/header/length/reserved/CRC checks; cheat-table decode before apply; core state validates all fields before any byte applies; runner caps state files at 4,194,304 bytes |
| V6 Cryptography | no | CRC-32 is corruption detection, explicitly not authentication (`docs/libretro.md`) |

### Known Threat Patterns for this stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Corrupted/truncated state file | Tampering | Length, magic, version, header-size, reserved-byte and CRC checks before apply; exit 5 |
| Oversized state input | Denial of service | Reject files above 4,194,304 bytes before allocating/parsing |
| Malformed cheat table in an envelope | Tampering | `schway__host_cheats_decode` validates the whole table before the core state is considered |
| Path traversal via content/card names | Tampering | Existing card path helpers and basename rules; no new path parsing |
| Partial state after interruption | Tampering / availability | Temp→fsync→rename; a failed write leaves the previous file (and no state) intact |

## Sources

### Primary (HIGH confidence)
- In-repo source read this session (verbatim quotes in the sections above):
  `libretro/libretro.c:67-69,1000-1012,2361-2370,2410-2510,2435-2437`;
  `libretro/schwaystation_libretro.info.in:18`;
  `tests/cmake/info_claims.cmake:102-104`; `tests/cmake/info_claims_self_test.cmake:80-82`;
  `runner/exit_status.h:7-9`; `runner/main.c:393-450,1075-1076,1673-1707,2371-2373`;
  `include/schwaystation.h:345-359`; `src/state.c:35,136,330-359,415-450`;
  `host/cards.h:59-60`; `host/cards.c:662-663,719`; `tests/alloc.h:14-21`;
  `tests/libretro/host.c:8052-8074`; `tests/libretro/tests.cmake:470-475`;
  `tests/retroarch/test.cfg.in:1-32`; `tests/retroarch/run_retroarch.cmake:95,117-140,325-336`;
  `tests/cmake/hashes.cmake:50-65`; `tests/cmake/exit_table.cmake:1-26`;
  `tests/cmake/workflows.cmake:81-84`; `quality.json:9-11`; `pins.txt:16-17`.
- libretro core info fields: `savestate` and `savestate_features` (`basic` / `serialized` /
  `deterministic`) from `libretro/libretro-core-info` `00_example_libretro.info`.
- RetroArch PR #13562 mapping the strings to `CORE_INFO_SAVESTATE_{DISABLED,BASIC,SERIALIZED,DETERMINISTIC}`;
  run-ahead/netplay require level 3, rewind requires level 2.
- RetroArch `runahead.c` warning: `Run-Ahead unavailable because this core lacks deterministic save state support.`

### Secondary (MEDIUM confidence)
- `docs.libretro.com/development/retroarch/network-control-interface/` — NCI enablement, port 55355,
  and the commands `PAUSE_TOGGLE`, `FRAMEADVANCE`, `REWIND`, `SCREENSHOT`.
- RetroArch `config.def.h` at the pinned commit — `DEFAULT_RUN_AHEAD_FRAMES 1`,
  `DEFAULT_RUN_AHEAD_SECONDARY_INSTANCE true`, `DEFAULT_REWIND_ENABLE false`,
  `DEFAULT_REWIND_BUFFER_SIZE (20 << 20)`, `DEFAULT_REWIND_GRANULARITY 1`.
- `docs.libretro.com/guides/runahead/` — single-instance vs two-instance modes and the future-frame
  display behaviour.

### Tertiary (LOW confidence)
- Community reports that a typo in `savestate_features` still enables deterministic behaviour in
  RetroArch. Treated as a reason for the exact-string gate, not as a verified parser contract.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — no new dependencies; the only external version is the pinned RetroArch DMG.
- Architecture: HIGH — every integration point was read in this repository and quoted.
- Pitfalls: HIGH — most pitfalls are derived from the code paths and the locked CONTEXT decisions;
  A1/A2/A3/A4 carry the only material uncertainty.

**Research date:** 2026-12-14
**Valid until:** 2027-01-13 (30 days; the pinned RetroArch and state format are stable).
