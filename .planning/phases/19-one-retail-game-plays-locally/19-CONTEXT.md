# Phase 19: One retail game plays locally - Context

**Gathered:** 2026-12-04
**Status:** Ready for planning

<domain>
## Phase Boundary

Prove that the owner-selected European Castlevania: Symphony of the Night reaches input-driven gameplay with
visible motion and audible sound in a normal local RetroArch session. Record only the title identity and
asset-policy-approved identity and predicate facts for the exact profile and media measured. Leave untested
titles and combinations unknown and keep libretro experimental until all required capability rows pass.

This phase may fix reproducible core faults needed for that result and may make a small, measured CI efficiency
improvement from the Phase 18 ship evidence. It does not add commercial content to CI or broaden the measured
compatibility claim.
</domain>

<decisions>
## Implementation Decisions

### Retail playability
- **D-01:** Use Castlevania: Symphony of the Night, Europe, as the single retail baseline. The owner chose this
  title and supplied the local retail BIOS and disc. Do not record their local paths or personal identifiers.
- **D-02:** The acceptance signal is one ordinary RetroArch content session in which the title reaches
  interactive gameplay, input changes gameplay, the picture changes over time, and audible output is present.
  A BIOS screen, successful content-load message, video callback, or audio callback alone is insufficient.
- **D-03:** Commercial bytes and captures remain local. Retained evidence may contain only the title identity,
  public identity facts permitted by ASSET_POLICY.md, measured predicates, exact profile/media scope, and date.
  Never retain personal paths, BIOS or disc bytes, private filenames, screenshots, recordings, RAM, saves, or
  traces.

### Boot diagnosis
- **D-04:** Treat the current black-frame observation as a core boot failure to investigate. The local session
  produced repeated 320x240 video callbacks with black pixels; audio callback activity did not establish audible
  game output. The disc probe reported invalid ISO9660 metadata and automatic timing chose NTSC despite the
  European BIOS; forcing PAL did not change the black frame.
- A bounded first-fault trace shows an 8-bit BIOS preboot read at DEV0 address 0x1f000084 before the normal
  exception vector is installed. The current model reports a bus error, after which zeroed RAM exception
  vectors lead execution into empty RAM. This is a strong boot-failure hypothesis, not evidence of the correct
  absent-DEV0 value. Research the hardware behavior and use self-authored fixtures; do not guess an open-bus
  value or use the commercial BIOS/disc in CI.
- The active RetroArch configuration assigns F1 to the menu toggle and Right Control as its hotkey modifier.
  Keep the application configuration untouched during diagnosis; verify whether the modifier or macOS function
  key handling explains menu access before changing any binding.

### CI efficiency
- **D-05:** Phase 18 ship evidence showed a full Main CI matrix repeating after merge even though the PR had
  tested the same source tree: PR #52 required CI run
  [47408290360](https://github.com/szTheory/schwaystation/actions/runs/47408290360) passed for tree
  86881ec018b54d3d9396a75ee1022e998324212a, and post-merge Main run
  [47414796456](https://github.com/szTheory/schwaystation/actions/runs/47414796456) rebuilt that exact tree
  for about 61 minutes before failing only because its Windows ARM64 OpenBIOS cache was absent. The separate
  Release run [47426283826](https://github.com/szTheory/schwaystation/actions/runs/47426283826) passed its full
  matrix and publication checks. Investigate a fail-closed fast path that skips only the proven duplicate on
  main pushes. Keep full PR and Release gates and every required platform, case and assertion; direct or
  unverified pushes continue to run the full matrix. If the workflow cannot prove exact tree identity and a
  successful required PR run, it must not skip.
- **D-06:** Run cheap selector, inventory, artifact and budget checks before any long local or hosted run. Use
  act only where it adds host-reproducible coverage beyond the local suite; retain hosted-only gates.

### Retail baseline substitution (2026-12-09, owner-confirmed)

- **D-01 amendment:** The owner selected Point Blank 3 (Europe) as the measured retail baseline for RETAIL-01
  after Castlevania: Symphony of the Night remained at a black screen at 20,000 frames on the current core (the
  guest spins on a RAM flag with no device I/O, the same class of stall that needed a multi-hour debug for
  R-Type Delta). Point Blank 3 reaches its first shooting stage on the same core. The original D-01 choice and
  the measured SotN stop remain recorded above; the substitution is not a claim that SotN is unsupported or
  broken beyond its measured stop point. Everything else in this context still applies, including D-02 (one
  ordinary RetroArch session, four predicates) and D-03 (local-only bytes and captures).

### the agent's Discretion

Choose the smallest evidence-backed boot fix, the authored regression-test seam, and the safest local RetroArch
diagnostic path. Keep test and workflow changes within existing inventories, preserve every required assertion,
and run relevant local checks before hosted CI. No fixed line ceiling is introduced without evidence that it
prevents a recurring fault.

### Folded Todos

- TODO-001, “Port the CI required roll-up check”: the approved Main fast path will change which CI jobs are
  skipped, so its directly relevant trigger applies. Add the focused synthetic roll-up control with the plan
  that edits the Main workflow, and keep all existing required outcomes covered.

### Reviewed Todos

- TODO-028, exception-loop progress, is not folded in: its condition is a guest returning to an installed
  handler, while this first-fault trace reaches an unmapped DEV0 read before that handler is available.
- TODO-027, I-cache refill errors, is a separate cached-word preservation case, unrelated to the BIOS data read.
- TODO-051, Nightly PR routing, concerns a different workflow and workload; this candidate changes Main push
  routing only. The remaining keyword-only matches are outside Phase 19 scope.
</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Scope, assets and workflow
- .planning/ROADMAP.md § Phase 19 and Execution Constraints — phase goal, acceptance criteria and project gates.
- .planning/REQUIREMENTS.md — RETAIL-01 and COMPAT-04.
- ASSET_POLICY.md §§ 1, 4, 6 — prohibited retail data, local-only setup and enforcement.
- .planning/AUTONOMOUS.md — approved milestone scope, owner-hardware boundary, CI efficiency and cleanup rules.
- .planning/LESSONS.md — prior emulator lessons; read during planning and execution.

### Emulator boot and compatibility
- .planning/preparation/README.md — preparation source index; open the relevant source file before design work.
- .planning/preparation/DECISIONS.md — settled bus, BIOS, region, compatibility and host choices.
- docs/hardware/bus.md — mapped expansion space, bus errors and memory-control behavior.
- docs/compatibility.md and docs/compatibility-inventory.md — public compatibility claims and unknown-row rules.
- src/bus.c — current bus decode and DEV0 read behavior.
- tests/cpu/tests.cmake and tests/cpu/inventory.txt — current DBE/IBE regression inventory.
- runner/probe.c, runner/region.c and libretro/libretro.c — existing local media, region and RetroArch paths.
- tests/compat/ledger.csv and tests/compat/required-capabilities.csv — measured predicates and required rows.
- tests/retroarch/ — existing host-test and capture patterns; retail assets must not enter this path or CI.

### CI routing and evidence
- .github/workflows/ci.yml — Main and PR workflow routing and required checks.
- tests/cmake/workflows.cmake — existing workflow-selector assertions.
- docs/maintaining.md and docs/testing.md — maintainer workflow, local verification and CI expectations.
</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- src/bus.c already centralizes device decoding and the empty-region fault path.
- tests/cpu/tests.cmake and tests/cpu/inventory.txt already register bus-error and instruction-fetch-error
  behavior; extend the nearest seam only if hardware research supports a specific absent-device result.
- runner/probe.c and runner/region.c already expose disc identity and region probing without needing to store
  commercial bytes.
- docs/compatibility.md and tests/compat/ledger.csv already keep measured facts separate from unknown titles.
- tests/retroarch/ contains the pinned host workflow and strict A/V evidence machinery established in Phase 18.

### Established Patterns
- CI uses self-authored fixtures and OpenBIOS; the owner's firmware and retail media stay local.
- Compatibility rows are exact to their profile and media, and untested rows remain unknown.
- Every behavior change needs a CMake CI test; review precedes final verification.
- Before expensive CI, run relevant configure/build/tests, cheap consistency checks, and act only if it adds
  coverage not already supplied locally.

### Integration Points
- A boot repair will likely touch bus/CPU behavior and an existing CPU or fixture test inventory.
- The local result belongs in compatibility evidence only after all same-session predicates are observed.
- Any guarded CI route must preserve the CI required rollup and prove the exact merged tree plus green required
  PR result before skipping duplicated work.
</code_context>

<specifics>
## Specific Ideas

The owner also identified optional local smoke candidates for future feedback: Ape Escape (analog controls),
PaRappa the Rapper (rhythm timing and input latency), Gran Turismo 2 (fast 3D racing; Arcade and Gran Turismo
are separate discs), Final Fantasy VII (three-disc switching and video), Metal Gear Solid (disc switching,
video and audio), R-Type Delta (2D action with 3D effects), Vagrant Story (3D scenes and effects), Silent Hill
(fog, lighting and audio), and Point Blank 3 (light-gun input). The list is recorded in PRODUCT-ROADMAP.md.
These remain owner-local candidate games, not CI fixtures, requirements or compatibility claims.
</specifics>

<deferred>
## Deferred Ideas

Do not test the other candidate games as part of this phase; first establish the single-title baseline.
Broad compatibility completion, states and movies, browser support, JIT, ports, and renderer enhancements remain
outside this phase.
</deferred>

---

*Phase: 19-one-retail-game-plays-locally*
*Context gathered: 2026-12-04*
