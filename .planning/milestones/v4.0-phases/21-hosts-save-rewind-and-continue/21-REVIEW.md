---
phase: 21-hosts-save-rewind-and-continue
reviewed: 2026-12-14T00:00:00Z
depth: standard
files_reviewed: 26
files_reviewed_list:
  - docs/embedding.md
  - docs/libretro.md
  - docs/runner.md
  - docs/saves.md
  - docs/testing.md
  - host/cards.c
  - host/cards.h
  - libretro/libretro.c
  - libretro/schwaystation_libretro.info.in
  - quality.json
  - runner/exit_status.h
  - runner/main.c
  - tests/cmake/info_claims.cmake
  - tests/cmake/info_claims_self_test.cmake
  - tests/cmake/workflows.cmake
  - tests/core/inventory.txt
  - tests/core/test_state.c
  - tests/core/tests.cmake
  - tests/hygiene/tests.cmake
  - tests/libretro/host.c
  - tests/libretro/inventory.txt
  - tests/libretro/tests.cmake
  - tests/retroarch/action.yml
  - tests/retroarch/run_retroarch.cmake
  - tests/runner/inventory.txt
  - tests/runner/tests.cmake
findings:
  critical: 0
  warning: 2
  info: 7
  total: 9
  necessity: 0
status: issues_found
---

# Phase 21: Code Review Report

**Reviewed:** 2026-12-14
**Depth:** standard
**Files Reviewed:** 26
**Status:** issues_found

## Summary

The phase delivers three concrete mechanisms: `--state-at-frame`/`--load-state` continuation in
`schwaystation-run` with a new exit status 5, a generic atomic file writer built on the memory-card
temp/fsync/rename path, and turning the libretro `.info` `savestate`/`savestate_features="deterministic"`
claim on behind three new host tests. I traced the continuation loop, the state writer/loader, the
disc-identity computation, the exit-status table vs. `docs/runner.md`, the `.info` claim checker and its
self-test, and the libretro no-alloc/deterministic/cost tests.

The code itself is largely correct: the atomic writer leaves the previous destination intact on every
failure path, the continuation loop reaches the same frame/state hashes as the baseline (proved by
`runner.continue`), the exit-5 table matches the document, and the no-alloc counters stay zero on both the
valid and rejected load paths. I found no correctness, determinism, host-endian, security or asset-policy
defect in the changed C.

Two quality/documentation defects are worth fixing before ship, and the run-ahead/rewind evidence deserves
an explicit honesty note. On run-ahead: the gating check does support the claim it makes (visual
equivalence at a one-frame offset plus absence of RetroArch's `[Run-Ahead]` determinism warning), so the
criterion is supported as a *correctness* proof. The docs are also honest that the measured p50
(serialize 26,168 µs, unserialize 26,506 µs) exceeds the 16.6 ms frame budget. What the criterion does not
show — and does not claim — is practical throughput: a run-ahead frame pays roughly two state passes
(~52 ms), so a player should expect run-ahead to run far below 60 fps. That limitation is a documentation
opportunity, not a false claim. On rewind: the recorded probe is an explicit failure, so REWIND-01's rewind
half is not demonstrated; the docs state the gap but the requirement/summary status overstates it.

## Warnings

### WR-01: `docs/testing.md` documents a stale gate-budget ceiling

**File:** `docs/testing.md:604-611`
**Issue:** The phase raised the repository-check ceiling to 5,500 lines everywhere it is enforced
(`tests/hygiene/tests.cmake:9`, `tests/cmake/workflows.cmake:68,80`, and
`.planning/REQUIREMENTS.md:62`), but the maintainer page still says the active ceiling is "4,714 measured
lines" and prints a preflight command with `-DLIMIT=4714`. A contributor following `docs/testing.md`
either fails the preflight (the counted total grew with this phase's claim-gate and workflow-assertion
additions) or sizes a new gate against the wrong budget. This violates the "tested and documented
together" rule (`CLAUDE.md` rule 5) and the ratcheted-budget rule (rule 7).
**Fix:** Update the paragraph and the example command to the current absolute ceiling (5,500 until ship
ratchets it), matching `tests/hygiene/tests.cmake`:
```sh
cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=5500 -P tests/cmake/line_budget.cmake
```

### WR-02: REWIND-01 is marked complete on a failed rewind probe, and the rewind buffer requirement is undocumented

**File:** `docs/libretro.md:90-100` (claim); `.planning/phases/21-hosts-save-rewind-and-continue/21-06-SUMMARY.md:40,47`
and `.planning/REQUIREMENTS.md:38,97` (status)
**Issue:** `REWIND-01` states "A player can use RetroArch's rewind with the core…". The only recorded rewind
evidence is the one-shot NCI probe, which exited 1 and wrote
`NCI unavailable: SCREENSHOT: no screenshot flushed for capture c after a bounded 10 s poll while paused`
(`build/frames/rewind-gap.txt`). No capture after a `REWIND` was ever compared, and the gating
`tests/retroarch/` run-ahead check exercises no rewind path and no rewind buffer sizing. The prose in
`docs/libretro.md` is honest about the gap, but `REQUIREMENTS.md` checks REWIND-01 `[x]` and the summary
declares `requirements-completed: [REWIND-01]`, which reads as proof of the requirement's first clause.
Separately, the phase CONTEXT (`21-CONTEXT.md:30`) establishes that the default 20 MiB RetroArch rewind
buffer is too small for the ~3.77 MB per-state envelope (it needs ≥8 states, ~40 MiB), yet no user-facing
doc tells a player this, so at defaults rewind holds only a handful of frames.
**Fix:** Record the rewind half of REWIND-01 as an explicit open verification limit (or a follow-up todo
bound to the phase that first needs it) rather than "Complete" based on the failed probe, and add to
`docs/libretro.md` §"Rewind and run-ahead" that rewind needs a `rewind_buffer_size` of at least eight
envelopes (~40 MiB) because the 20 MiB default is smaller than the state.

## Info

### IN-01: Run-ahead criterion proves correctness, not viability; docs should say so

**File:** `docs/libretro.md:90-100,102-112`; `tests/retroarch/run_retroarch.cmake:117-228`
**Issue:** The gating check proves a real one-frame offset (enabled capture == runner frame 60, disabled ==
59 and != 60) and no `[Run-Ahead]` determinism warning, which is a sound correctness proof. But the
documented p50 save/load cost (~52 ms for a save plus a load per presented frame) means run-ahead cannot
approach the NTSC frame budget; the measured claim and the criterion are separately honest, yet a reader
can over-read "Run-ahead is proven on the real host" as "run-ahead is usable at speed". `REWIND-02`'s "a
player can use…" is therefore satisfied only in the correctness sense.
**Fix:** Add one sentence to `docs/libretro.md` §"Rewind and run-ahead" stating that run-ahead is proven
for correctness and determinism, and that its measured save/load cost makes it a low-frame-rate option on
this producer.

### IN-02: The no-alloc claim covers `schway_load_state_with`, but only `schway_load_state` is counted

**File:** `docs/embedding.md:687-689`; `tests/core/test_state.c:759-826`
**Issue:** The new doc paragraph says "`schway_load_state` and `schway_load_state_with` validate … and each
allocates nothing on either the valid or the refused path". `core.state.load_no_alloc` exercises only
`schway_load_state` on an ordinary state; nothing counts allocations for `schway_load_state_with` with
`SCHWAY_STATE_INCLUDE_CARDS` (the 262 KB card path). The claim is probably true (the cards body is copied
into existing instance bytes), but it is broader than the evidence.
**Fix:** Either extend `test_load_no_alloc` with a cards-included `schway_load_state_with` case using the
same counting allocator, or narrow the doc to the entry points that are actually counted.

### IN-03: `quality.json` retains a stale workload-fingerprint assertion

**File:** `quality.json:21`
**Issue:** The 2026-11-18 reason still says "the 2249-3293-second critical-path interval remains bound to
the documented push/main workload fingerprint 316f867…", while the stored
`ci.critical_path_s.workload_sha256` is now `a6a4e57f…` (reason at `quality.json:57`). The dated history is
append-only by design, but this earlier line now reads as a live claim and contradicts the stored value.
**Fix:** Leave the historical reason but phrase it as superseded, or add the 2026-12-14 reason that
explicitly states the fingerprint moved from `316f…` to `a6a4…`.

### IN-04: A continuation saved after a mid-run disc swap records an identity the loader will not use

**File:** `runner/main.c:2427-2433,1876-1936`
**Issue:** `runner_disc_identity` computes the disc identity from `schway_disc_image_disc(disc_image)` (the
*initial* image) before the frame loop. `--state-at-frame` saves a state whose recorded identity is the
disc current at frame N; if an `--inputs` script swapped to another playlist member before N, the
continuation computes the initial member's identity, attaches it, and `schway_load_state` refuses with
`SCHWAY_STATUS_ERR_STATE_DISC` (exit 5). Single-disc and non-swapping playlists (the tested paths) are
unaffected.
**Fix:** Compute or refresh the identity from the provider's currently selected image when writing/loading,
or document the single-disc continuation limit in `docs/runner.md` §"Saving and continuing a session".

### IN-05: The state writer has no upper bound matching the loader's 4 MiB cap

**File:** `runner/main.c:1845-1867` (writer) vs `runner/main.c:1802-1806` (loader)
**Issue:** `--load-state` refuses a file larger than `RUNNER_STATE_MAX_BYTES` (4,194,304), but
`runner_write_state` writes `schway_state_size(inst)` with no cap through `schway_host_file_save_atomic`.
The current ordinary state is 3,757,758 bytes, so this is latent; a future state format that exceeds 4 MiB
would produce a file the same runner then refuses to load, with no early error at write time.
**Fix:** Apply the same `RUNNER_STATE_MAX_BYTES` check in `runner_write_state` and emit a clear error (or
raise the loader cap) so the two bounds cannot drift.

### IN-06: `--load-state` does not require the run's content to match the state's

**File:** `runner/main.c:2484-2486`, `runner/main.c:1096-1134`
**Issue:** The core validates the state's region, BIOS identity and disc identity, but not the identified
PS-EXE: the state restores `instance.exe_loaded` and RAM, so a `--load-state` run given a *different*
`--exe` silently runs the state's program (the supplied EXE is validated and then overwritten by the
state's RAM). Card filenames can also be derived from the wrong basename. The continued run is not wrong
per se, but a host that qualifies a session and continues with the wrong executable receives no refusal.
**Fix:** Either document that `--exe` is only used for validation/card naming on a continuation, or refuse
a continuation whose `--exe` bytes differ from the content the state was made from (a content hash would
need to be stored).

### IN-07: `savestate = "true"` is advertised, but serial-less homebrew discs cannot serialize through libretro

**File:** `libretro/schwaystation_libretro.info.in:18-19`; `libretro/libretro.c:310-318`
**Issue:** `lr_disc_make_identity` bails (`probe.serial[0] == '\0'`) so a disc whose only boot metadata
falls back to `PSX.EXE` gets no disc identity; `retro_serialize` then fails because
`schway_save_state` refuses an attached disc without an identity. The `.info` now advertises
`savestate = "true"` for all content, and the runner explicitly accepts serial-less homebrew discs
(`runner/main.c:1870-1873`) while the adapter refuses their states. The docs say disc states need an
identity but do not name this adapter/runner asymmetry.
**Fix:** Note in `docs/libretro.md` §"Serialized state" that a serial-less homebrew disc has no adapter
save state (the runner's state path does accept it), or relax the adapter's serial requirement to match the
runner.

---

_Reviewed: 2026-12-14_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
