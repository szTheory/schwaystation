---
phase: 19-one-retail-game-plays-locally
plan: "31"
updated: 2026-12-06
confidence: high
---

# Phase 19 Plan 31 research: post-RFE CPU and bus liveness

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- **D-01:** Use Castlevania: Symphony of the Night, Europe, as the single retail baseline. The owner chose this
  title and supplied the local retail BIOS and disc. Do not record their local paths or personal identifiers.
- **D-02:** The acceptance signal is one ordinary RetroArch content session in which the title reaches
  interactive gameplay, input changes gameplay, the picture changes over time, and audible output is present.
  A BIOS screen, successful content-load message, video callback, or audio callback alone is insufficient.
- **D-03:** Commercial bytes and captures remain local. Retained evidence may contain only the title identity,
  public identity facts permitted by ASSET_POLICY.md, measured predicates, exact profile/media scope, and date.
  Never retain personal paths, BIOS or disc bytes, private filenames, screenshots, recordings, RAM, saves, or
  traces.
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

### Deferred Ideas (OUT OF SCOPE)

Do not test the other candidate games as part of this phase; first establish the single-title baseline.
Broad compatibility completion, states and movies, browser support, JIT, ports, and renderer enhancements remain
outside this phase.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| RETAIL-01 | The selected retail title must reach interactive gameplay with responsive input, changing picture, and audible output in one local RetroArch session. | The proposed probe only narrows the cause of the observed boot stall. It cannot satisfy gameplay acceptance. |
| COMPAT-04 | Report only measured title/profile/media predicates; keep untested combinations unknown and libretro experimental until all required rows pass. | No compatibility row or claim should change from this diagnostic. |
</phase_requirements>

## Summary

Plan 19-30 provides a clear new boundary: the tagged CD interrupt was acknowledged, the modeled I_STAT bit cleared before RFE, and the following 1,200-frame window ended without a CD-ROM register read or command write. The earlier bounded trace did not isolate a subsystem. The owner's latest image still shows the Sony logo; further image capture cannot distinguish CPU execution from a wait on another device. [VERIFIED: .planning/phases/19-one-retail-game-plays-locally/19-30-SUMMARY.md:82-96]

One more local diagnostic is worthwhile because it tests a new, exact post-RFE interval. Use temporary instrumentation on an isolated committed-source snapshot. During the existing post-RFE window, retain only booleans for completed CPU-step activity, the run loop entering its DMA-freeze path, repeated control-flow behavior, and repeated accesses grouped by non-CD I/O device. Emit no PC, opcode, address, register value, memory content, filenames, or raw trace. If the signal does not point to a specific, reproducible source contradiction, stop and leave the boot cause unresolved. [VERIFIED: src/cpu.c:217-290; src/cpu_exec.inc:682-696, 980-1007; src/bus.c:517-629]

**Primary recommendation:** Run one frame-bounded, aggregate-only probe after a cheap runner build and synthetic observer controls. Do not modify production code, expand the retained trace API, add CI, or repeat the prior trace.

## Architectural Responsibility Map

| Capability | Primary owner | Secondary owner | Rationale |
|------------|---------------|-----------------|-----------|
| Post-RFE instruction-step activity | CPU executor | CPU run loop | The instruction step returns a cycle count; the run loop can advance device time without executing a step during a DMA hold. [VERIFIED: src/cpu_exec.inc:682-696, 994-1007; src/cpu.c:243-268] |
| DMA-freeze observation | CPU run loop | DMA scheduler | The run loop has an explicit branch for a held CPU and advances ticks without running the CPU block. [VERIFIED: src/cpu.c:243-268] |
| Non-CD device classification | Bus I/O decode | Device modules | The I/O decoder routes reads and writes to named device implementations before charging the access. [VERIFIED: src/bus.c:517-629] |
| Aggregate result and lifecycle | Temporary runner harness | Process wrapper | The existing Plan 30 diagnostic uses an isolated build, bounded runner, allowlisted predicates, process reaping, and exact scratch cleanup. [VERIFIED: .planning/phases/19-one-retail-game-plays-locally/19-30-SUMMARY.md:98-104] |

## Standard Stack

### Core

| Tool or pattern | Use | Guidance |
|-----------------|-----|----------|
| Existing C runner and core | One-off instrumented local run | Keep instrumentation in a temporary source snapshot. Do not add a production diagnostic API. |
| Existing CMake runner-only configuration | Cheap build check | Reuse the warning-as-error and offline build approach from Plan 19-30. |
| Standard library and POSIX shell | Bounded wrapper and strict output parser | Add no dependency for a small fixed set of booleans. |

No external package or CI dependency is needed.

## Architecture Patterns

### Observe the same post-RFE window

Keep Plan 30's matched RFE as the single start boundary and the fixed frame cap as the end. This avoids mixing startup behavior before the selected interrupt with later execution. The code's CPU run loop executes scheduled device events and can separately advance ticks while DMA holds the bus; therefore a zero step count is meaningful only alongside the DMA-freeze predicate. [VERIFIED: src/cpu.c:226-268; docs/hardware/cpu.md:429-439]

### Keep the observation aggregate-only

At the completed CPU-step boundary, set a presence flag. In the run loop, set a DMA-freeze flag when the existing held-bus branch executes. At the bus/device seam, set fixed non-CD device flags and a repeated-access flag for each category. A transient comparator may detect repeated branch behavior, but its internal branch identity must never be serialized or emitted. The existing I/O decoder distinguishes SIO, interrupt, DMA, timers, GPU, MDEC, SPU, and CD-ROM routes. [VERIFIED: src/cpu_exec.inc:682-696, 994-1007; src/cpu.c:243-268; src/bus.c:517-629]

Only emit a fixed schema of yes/no predicates. Do not print counters, trace tails, PCs, instruction words, data values, register addresses, or local paths. Keep all diagnostic instrumentation and transient comparator state in the task scratch copy. [VERIFIED: AGENTS.md Rules 3-4; ASSET_POLICY.md:17-34; .planning/phases/19-one-retail-game-plays-locally/19-30-PLAN.md, Tasks 1-2]

## Interpretation

| Aggregate outcome | What it supports | What it does not prove |
|-------------------|------------------|-----------------------|
| No completed CPU step; DMA-freeze observed | The emulator's modeled DMA hold explains a period without CPU instructions. | That the modeled transfer is itself a hardware-accurate cause of the retail stall. |
| Repeated non-CD I/O group observed with CPU steps | The guest accessed that subsystem after RFE; repeated access supports a polling-like wait. | Which returned bit or guest condition controlled the wait, or that the device model is wrong. |
| Repeated control flow observed without repeated non-CD I/O | The guest revisited a branch path during the measured window. | A defect: ordinary BIOS work can loop, and a repeated path alone does not establish a bad condition. |
| CPU steps observed, with no repeat predicate or non-CD I/O | Guest execution continued without a detected external-device poll. | A tight loop or a specific fault. This outcome is inconclusive. |
| No CPU steps and no DMA-freeze predicate | CPU execution did not advance for another reason in the observed window. | The responsible subsystem. Retain a fault-present boolean only if the source can provide it without exposing fault details. |

The core increments its CPU cycle count at the end of each completed step, including a step that takes an exception. Name the observation “completed CPU step,” not “gameplay progress.” [VERIFIED: src/cpu_exec.inc:980-1007]

## Common Pitfalls

- **Calling an idle step count proof of a guest halt:** DMA can hold the CPU while ticks continue. Observe the run-loop freeze branch separately. [VERIFIED: docs/hardware/cpu.md:429-439; src/cpu.c:243-268]
- **Calling any repeated branch a bug:** Normal firmware code can revisit control flow. Treat repetition as a classifier only; require a specific authored reproduction before proposing a source fix. [VERIFIED: docs/hardware/cpu.md:405-406]
- **Equating non-CD I/O with a wait condition:** Device access shows the bus route used, not the value or branch result. Preserve that limit in the result. [VERIFIED: src/bus.c:517-629]
- **Re-running a trace with the same information boundary:** Plan 19-14 and Plan 19-30 already say the prior trace failed to isolate the cause. The new probe must record different signals. [VERIFIED: .planning/phases/19-one-retail-game-plays-locally/19-30-SUMMARY.md:92-96]
- **Keeping temporary diagnostic residue:** Use a task-named temporary root, reap the runner process group, preserve only safe predicate output, remove scratch and verify its absence. Do not use global Docker cleanup. [VERIFIED: AGENTS.md, CI/CD efficiency; .planning/phases/19-one-retail-game-plays-locally/19-30-PLAN.md, Task 2]

## Project Constraints (from AGENTS.md)

- Do not open prohibited emulator source or reuse unapproved code; keep the deliverables as the library, runner, and libretro core.
- Keep BIOS/disc data, screenshots, recordings, RAM, saves, traces, personal paths, and personal identifiers out of Git and retained evidence.
- Keep core behavior integer-only, deterministic, instance-owned, and bounded. A scratch observer must not change emulated state or behavior.
- Every production behavior change needs an existing-inventory CMake CI test. One-off checks with no recurring value may be run once and recorded; do not create a permanent test or CI job without recurring value.
- Preserve all named acceptance predicates and proportional budgets. Do not impose an arbitrary line ceiling or weaken a quality gate.
- Do not add dependencies or ceremony for this probe. Do not commit on main; use the phase branch and normal phase release process.
- Record evidence as the producing command, exit status, and run URL where applicable; do not commit logs.
- Launch automated apps and tests in the background. Before a bounded run, check inputs and output schema cheaply. After it, confirm child processes exited and remove only the task-owned temporary output. Give Docker resources project/task names and remove them if any are created.
- When CI or release work is in scope, inspect timings and duplicated setup; use act only where it adds host-reproducible coverage, and preserve every required gate. This probe does not justify CI or release work.
- Follow the approved autonomous milestone scope and record runtime/model at phase steps. Keep RETAIL-01 and COMPAT-04 open until their actual criteria pass; only the owner can provide the final same-session RetroArch hardware observation.
- Keep one plan under the project's 30-minute planning split rule, and never run gsd-profile-user.

## Validation Architecture

Nyquist validation is explicitly disabled in project configuration, so this one-off diagnostic does not need a new validation inventory. [VERIFIED: .planning/config.json:41]

Suggested preflight: strict parser and synthetic observer controls, then a warning-as-error runner-only build. Run one capped probe only after both pass. The plan must state the failure signal for each runnable verification command. No hosted CI is justified because this work changes no shipped source and has no recurring test value. [VERIFIED: .planning/phases/19-one-retail-game-plays-locally/19-30-SUMMARY.md:98-104; AGENTS.md Rules 5-6]

## Security Domain

Security enforcement is explicitly disabled for this project. The relevant safety boundary is still the asset policy: never retain commercial BIOS/disc bytes, trace material, or file paths. [VERIFIED: .planning/config.json:65; ASSET_POLICY.md:17-34]

## Sources

### Primary: current repository and project requirements

- AGENTS.md — coding, asset, bounds, tests, process cleanup, and GSD rules.
- .planning/phases/19-one-retail-game-plays-locally/19-CONTEXT.md — locked title, acceptance, privacy, and scope.
- .planning/REQUIREMENTS.md — RETAIL-01 and COMPAT-04.
- .planning/phases/19-one-retail-game-plays-locally/19-30-SUMMARY.md — new measured post-RFE boundary and remaining unknown.
- .planning/phases/19-one-retail-game-plays-locally/19-14-SUMMARY.md — prior trace did not establish retail gameplay or a source repair.
- src/cpu.c and src/cpu_exec.inc — current CPU run and step seams.
- src/bus.c — current MMIO classification seam.
- docs/hardware/cpu.md and docs/hardware/dma.md — CPU scheduling and bus-hold model.
- docs/hardware/bus.md — device routing and CPU/bus integration.
- ASSET_POLICY.md — prohibited retained commercial data.

No external library or package documentation is applicable.

## Open Questions

1. The transient branch-repeat threshold should be chosen by the plan's synthetic controls. It must flag an authored tight loop and avoid flagging a short straight-line sequence; its false-positive limit remains “diagnostic hint,” never a release gate.
2. If the run shows CPU activity and no repeated I/O or branch path, this measurement will not identify the cause. Stop there rather than expanding the output into a raw trace.

## Recommendation

Proceed with one reviewed Plan 31 for the aggregate discriminator. The owner screenshot is enough to establish the unchanged logo state; no further capture is needed. If the probe yields only negative or ambiguous predicates, retain the evidence boundary and mark Phase 19 blocked until an authored reproduction or owner-machine change provides new information. Do not call the phase or milestone complete.
