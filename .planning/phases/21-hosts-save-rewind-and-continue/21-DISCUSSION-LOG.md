# Phase 21: Hosts save, rewind and continue - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-13
**Phase:** 21-hosts-save-rewind-and-continue
**Areas discussed:** libretro `.info` claim and gates, real-host run-ahead and rewind evidence, measured save/load claim, runner continuation, load-validates-without-allocating, documentation and CI bookkeeping

---

## libretro `.info` claim and gates

| Option | Description | Selected |
|--------|-------------|----------|
| `savestate = "true"`, `savestate_features = "deterministic"` | Enables rewind, run-ahead and the derived netplay capability; matches SERIAL-02 and REWIND-02 | ✓ |
| `savestate = "true"`, `savestate_features = "serialized"` | Enables rewind but disables run-ahead and netplay; fails REWIND-02 | |
| Leave `savestate = "false"` | No host claim; fails SERIAL-02 | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** The exact literal is required because RetroArch treats any nonempty value other than `basic` or
`serialized` as deterministic, so a typo would still enable run-ahead. The claim is gated by the existing
`libretro.cheats.state` coverage plus new `libretro.state.deterministic` and `libretro.state.no_alloc` cases.
The cross-lane half is the existing `state sha256` comparison in the eight native lanes; no per-lane envelope
hash is added. Deterministic also derives netplay capability, which this phase does not test; the docs say so.

---

## Real-host run-ahead and rewind evidence

| Option | Description | Selected |
|--------|-------------|----------|
| Run-ahead hosted; rewind one-shot local probe | Cheap EXE run-ahead check in `tests/retroarch/`; rewind proven once locally with a recorded command and exit status | ✓ |
| Both hosted through the Network Command Interface | Stronger CI coverage, but NCI coalesces UDP packets, needs a concurrent client, and adds harness machinery for a check REWIND-01 does not require | |
| Run-ahead only; rewind by inspection | Cheaper, but leaves REWIND-01 without host evidence | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** The run-ahead check must assert that no `[Run-Ahead]` warning appears at all and must account for the
one-frame future display by comparing captured frame F+1 with the runner's frame F+1. A disabled control proves
the check can fail. The rewind probe enables a buffer of at least eight states because the 20 MiB default holds
only about five of the ~3.77 MB envelopes. If NCI is unavailable in the pinned DMG, the exact failure is recorded
as the evidence gap rather than replaced by an invented harness.

---

## Measured save/load claim

| Option | Description | Selected |
|--------|-------------|----------|
| Docs claim plus a one-shot producer | `libretro.state.cost` measures the real envelope path; values recorded in `docs/libretro.md` with host, date, command and exit status | ✓ |
| A `quality.json` timing metric | Exact floor/ceiling metrics would fail on shared-runner jitter and add gate code with no recurring value | |
| A hosted job-summary trend line | Nothing reads it, so it is build-what-nothing-reads | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** `state.bytes` remains the only CI-enforced half. The envelope is 3,774,446 bytes = 32-byte header +
16,656-byte cheat table + 3,757,758-byte core body; the composition is documented so an envelope-only change is
visibly stale. The measured cost is compared with the 16.6 ms NTSC frame budget.

---

## Runner continuation

| Option | Description | Selected |
|--------|-------------|----------|
| `--state-at-frame N:FILE` plus `--load-state FILE` | Two options; ordinary states; cards persist through `--save-dir`; absolute frame numbering | ✓ |
| The preparation doc's three options | Adds `--hash-state N`, which duplicates the visible `--hash` oracle | |
| A single `--continue` mode | Hides the two-process save/load and the card pair, and cannot create the state in the same protocol | |
| Cards-included states | Self-contained but violates STATE-04/DEC.62/DEC.67 and the save-dir criterion | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** After N frames `instance.frame == N`, so a state saved at frame N has K == N; a new `--frames N` must
be greater than K, and the loop starts at K+1. The state write is atomic through the existing temp-to-fsync-to-
rename pattern. Exit 5 is added for a rejected state or a file above 4,194,304 bytes, because DEC.71 already
names it and the runner's table admits a status at its first caller. The EXE case compares frame and state hashes;
a disc case compares the visible frame hash only.

---

## Load validates without allocating

| Option | Description | Selected |
|--------|-------------|----------|
| Core counting-allocator test plus a test-only module counter | Proves both the library load path and the libretro envelope path allocate nothing | ✓ |
| Core test only | Simpler, but leaves the libretro seam uninstrumented | |
| Module counter only | Misses the library's own allocator contract | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** The library load path has no allocation by construction; the counting allocator turns that into a
test. The module's static `lr_alloc`/`lr_free` gain test-only counters under `SCHWAYSTATION_LIBRETRO_TESTING`,
reset before `retro_unserialize` and kept out of release builds.

---

## Documentation and CI bookkeeping

| Option | Description | Selected |
|--------|-------------|----------|
| Update the owning docs and refresh the CI workload fingerprint | Claim, envelope, cost, options and exit table in their existing docs; measure the changed-head job before refreshing the fingerprint | ✓ |
| Add a new performance document | Splits the claim from the serialized-state section that owns it | |
| Skip the fingerprint refresh | Leaves the critical-path gate silently deferred | |

**User's choice:** Autonomous — followed the best-supported recommendation.
**Notes:** `tests/cmake/workflows.cmake` asserts the exact hosted step sequence and `timeout-minutes`, so any
step change updates it. The added hosted work stays cheap; the job's 9-minute timeout is raised only from a
measured changed-head run.

---

## Decided autonomously

[auto] [Run-ahead] — Q: "Which fixture should the hosted check use?" → Selected: "a cheap EXE with changing output at 59/60 frames" (reversible technical — decided autonomously: a test-local choice is cheap to swap)
[auto] [Rewind] — Q: "Hosted gate or one-shot probe?" → Selected: "one-shot local NCI probe recorded as evidence" (reversible technical — decided autonomously: no repository gate is added)
[auto] [Measurement] — Q: "Should save/load cost become a quality.json metric?" → Selected: "no; a docs claim plus a one-shot producer" (reversible technical — decided autonomously: a docs edit is local and reversible)
[auto] [Measurement] — Q: "Where should the cost producer live?" → Selected: "tests/libretro/host.c, the real envelope path" (reversible technical — decided autonomously: a test case is local)
[auto] [Continuation] — Q: "How should the runner read the saved frame number?" → Selected: "the public visitor field instance.frame" (reversible technical — decided autonomously: no new parser or private header)
[auto] [Continuation] — Q: "How should the state file be written?" → Selected: "reuse the card temp-to-fsync-to-rename pattern" (reversible technical — decided autonomously: an internal helper reuse)
[auto] [No-alloc] — Q: "Core test, libretro counter, or both?" → Selected: "both, with the module counter test-only" (reversible technical — decided autonomously: test-only code is cheap to remove)
[auto] [Cross-lane] — Q: "Add an envelope hash to hashes.txt?" → Selected: "no; the core body hashes already compare, and the envelope is documented as deterministic" (reversible technical — decided autonomously: avoids per-lane module runs)

## Claude's Discretion

- Exact fixture frames, the p50 sample count, the rewind buffer size above the eight-state minimum, and the
  wording of the docs.
- Whether the disc continuation case runs inside `runner.continue` or as a sibling case, within the plan budget.

## Deferred Ideas

- Netplay qualification: the deterministic claim derives netplay capability, but no netplay session is tested.
- A hosted rewind gate: add one only if rewind regresses in the field.
- Movies and `--record`: phase 22.
