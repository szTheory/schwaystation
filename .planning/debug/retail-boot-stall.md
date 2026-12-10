---
slug: retail-boot-stall
status: resolved
trigger: >-
  Ape Escape boot was a bit faster but still flickered through the BIOS/logo and
  appeared off center like Castlevania; neither got past the boot sequence/logo,
  regardless of controller or laptop-keyboard input. R-Type Delta shows the same
  boot stall.
created: 2026-12-05
updated: 2026-12-10
---

# Retail boot stall

## Symptoms

- **Expected:** The selected retail disc boots through the PlayStation startup sequence into interactive gameplay, with responsive input and picture/audio output.
- **Actual:** Castlevania: Symphony of the Night (Europe), Ape Escape, and R-Type Delta reach the BIOS/logo sequence but do not reach gameplay. The owner reports flicker, slow/choppy boot, off-center presentation, and no response to controller or keyboard input.
- **Errors:** No RetroArch content-load or firmware-load error was found. Sanitized SchwayStation diagnostics show frame-budget stops and black-frame output; no audio-specific diagnostic was found.
- **Timeline:** First observed in the current Phase 19 local RetroArch session after installing the reviewed core build. Ape Escape and R-Type were subsequently tried as owner-provided diagnostic titles.
- **Reproduction:** Load one of the locally supplied retail discs normally in RetroArch with the configured BIOS and SchwayStation core; observe the BIOS/logo screen remain without gameplay.

## Current Focus

- **hypothesis:** A common CPU/GPU frame-progression stall causes the cross-title boot failure; region-probe fallback is a separate issue for Castlevania and R-Type.
- **test:** Reproduce the frame-boundary behavior at an owned fixture/test seam and inspect the BIOS boot execution contract without retaining retail bytes or traces.
- **expecting:** The owned seam will identify whether execution fails to reach a GPU field boundary, display remains disabled after a completed frame, or input/device progress is blocked.
- **bug_class:** Bohrbug candidate for owned deterministic seam; retail recurrence not classified beyond the reported symptoms.
- **candidate_causes:** code: repeated GP1 reset prevents field wrap; config/data: BIOS/disc/profile mismatch leaves guest in retry loop; code: CPU/device polling fault prevents later boot progression.
- **and_gate:** Possibly guest retry plus adapter callback suppression; existing retail metadata does not distinguish these causes.
- **next_action:** Manager revises Plan 19-06 narrowly for an owned real-budget-stop adapter regression and metadata-only discrimination of isolated versus repeated GPU resets; do not edit emulator subsystems on this evidence.

## Evidence

- timestamp: 2026-12-05
  checked: Existing owned frame and diagnostic source seams
  found: tests/gpu/beam.c reset_call_bound deliberately loops a GP1(00h) write and asserts budget stop with frame zero; public_field_wrap suppresses VBlank but still requires field completion. libretro.diagnostics injects a non-frame stop rather than generating a real budget stop.
  implication: A reproducible non-frame mechanism exists, but its occurrence in retail has not been established. Existing adapter diagnostics alone cannot identify the guest-level reason.
- timestamp: 2026-12-05
  checked: Knowledge-base and configured debugger skills
  found: No knowledge-base.md is present; configured debugger skill query returned an empty block. No project skills directories were found. No per-test failing coverage spectrum is available.
  implication: No recalled diagnosis or SBFL ranking supports a root-cause claim.

- timestamp: 2026-12-05
  fact: Sanitized RetroArch log for Castlevania reported NTSC-U fallback after a failed profile probe, followed by budget-stop and black-frame diagnostics.
- timestamp: 2026-12-05
  fact: Sanitized RetroArch log for Ape Escape reported PAL profile selection with a successful probe, followed by the same budget-stop and black-frame diagnostic pattern.
- timestamp: 2026-12-05
  fact: Sanitized RetroArch log for R-Type Delta reported NTSC-U fallback after a failed profile probe, followed by budget-stop and black-frame diagnostics; the content was recognized by the core.
- timestamp: 2026-12-05
  fact: Diagnostics are transition-de-duplicated. In libretro.c, retro_run returns before video and audio callbacks whenever schway_run_frame returns a stop other than SCHWAY_STOP_FRAME. A completed frame with disabled display is explicitly delivered as a black frame.
- timestamp: 2026-12-05
  fact: The same budget-stop pattern with successful PAL probing means region fallback alone cannot explain the cross-title boot stall.

## Eliminated

- hypothesis: A missing VBlank interrupt alone prevents the public loaded-content frame counter from advancing.
  reason: The existing owned public_field_wrap case suppresses VBlank and still passes its field-completion assertions.

## Diagnosis result

- **Command:** `ctest --test-dir build/ci -R '^gpu[.]beam[.](public_field_wrap|reset_call_bound|status_fields|status_controls)$|^cpu[.]exception[.]dev0_preboot$|^libretro[.]diagnostics$' --output-on-failure --no-tests=error`
- **Exit status:** 0. Local owned checks; no hosted run URL.
- **Confirmed owned seam:** `gpu.beam.reset_call_bound` executes an authored five-word guest loop writing GP1(00h). `schway_run_frame` returns budget with frame zero within its independent field bound. This is intentional bounded behavior, not a newly confirmed defect.
- **Control:** `gpu.beam.public_field_wrap` completes a frame even when the vertical range suppresses VBlank. GPU status, corrected absent-DEV0 preboot and adapter diagnostic controls also pass.
- **Limit:** Existing adapter diagnostics force a fault stop, not a real budget stop. No owned test reproduces the reported retail boot failure. The retail metadata does not establish repeated resets, guest retry, CPU fault, or a specific device wait. No retail root cause is confirmed.
- **Recommended scoped revision:** Add a real owned guest-budget-stop integration case at the existing libretro host seam, including a finite reset followed by recovery and a repeated-reset control; verify elapsed guest execution, callback/audio behavior and subsequent frame recovery. If that exposes a defect, authorize only frame/GPU/adapter files named by the failing seam. Any metadata discrimination for the private session must remain ephemeral and return only policy-permitted predicates; do not export guest addresses, bytes or traces.
- **Changed files:** `.planning/debug/retail-boot-stall.md` only. No emulator edits, commits, new assets, apps or task-owned scratch/processes.

- hypothesis: RetroArch cannot load the selected content or BIOS at all.
  reason: The core recognizes the discs, the BIOS logo is shown, and the sanitized logs contain no content-load or firmware-load failure.
- hypothesis: Region-profile fallback is the sole cause of the common stall.
  reason: Ape Escape was profiled as PAL with a successful probe and still exhibited the same budget-stop/black-frame pattern.

## Resolution (2026-12-10)

The stall was a cluster of CD-ROM defects, not one CPU/GPU frame-progression fault. Phase 19's diagnosis found and
fixed: INT1-only data reads with no INT4, the drive-status byte delivered with INT1/INT4, the command latch during a
pending interrupt, the one-sector RDDATA buffer replacement, and the on-demand INT1 status byte. The accepted
retail title was substituted to Point Blank 3 (Europe) by the dated D-01 amendment after Castlevania: Symphony of
the Night stayed at a black screen; the accepted session then reached interactive gameplay with motion,
input-driven change and audible audio (`19-RETAIL-EVIDENCE.md`).

This closes the session's purpose (unblock a retail boot). It does not establish that every reported title now
plays: SotN's 20,000-frame stop is recorded as a measured stop, and Ape Escape and R-Type Delta were not re-run.
The off-center presentation is tracked separately as `SEED-261209-display-offset`.
