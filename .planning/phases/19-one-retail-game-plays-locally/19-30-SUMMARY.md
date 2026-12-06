---
phase: 19-one-retail-game-plays-locally
plan: "30"
subsystem: diagnostics
tags: [ps1, cdrom, irq, bios-disc, diagnostics]
requires:
  - phase: 19-29
    provides: "The selected SetLoc CPU IRQ/RFE observation and corrected local CHD boundary"
provides:
  - "Bounded observation of the system I_STAT clear, tagged IRQ re-entry, and post-RFE CD-ROM register reads"
affects: [19-06, 19-07, cdrom, compatibility]
actuals:
  tasks: 2
  commits: 0
key-decisions:
  - "The actual CD-ROM I_STAT bit-2 clear occurred after the matched CPU entry and before RFE; the same tagged IRQ did not re-enter while its tag remained live."
  - "No CD-ROM port read or command write occurred in the post-RFE window through the 1,200-frame cap; this does not identify the BIOS wait condition or establish a source defect."
  - "Phase 19 acceptance remains failed/incomplete, COMPAT-04 remains unknown, and the milestone stays open."
requirements-completed: []
coverage:
  - id: diagnostic-preflight
    description: "The committed-source snapshot, pinned libchdr archive, runner-only offline configuration, warning-as-error build, strict parser/process controls, and temporary observer controls passed before media access."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "source_snapshot=pass; cached_pin=pass; runner_preconditions=pass; controller_controls=pass; offline_werror_build=pass; observer_controls=pass."
        status: pass
    human_judgment: false
  - id: setloc-system-ack-and-reentry
    description: "The selected SetLoc response was INT3 with Error clear. The system I_STAT bit-2 latch cleared after the matched CPU interrupt entry and before RFE. No later CPU entry met the same-tag/live-gate re-entry predicate."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "Validated P30 predicates; runner_exit=0; timeout=no; child_reaped=yes; duration_ms=3753."
        status: pass
    human_judgment: false
  - id: post-rfe-register-window
    description: "The matched RFE opened a window that ended at the frame cap. No HSTS, RESULT, RDDATA, or HINTSTS read, and no later command-register write, was observed within that window."
    requirement: RETAIL-01
    verification:
      - kind: integration
        ref: "post_rfe_window_end=cap; all post-RFE read and status predicates=no; first_write=None."
        status: pass
    human_judgment: false
  - id: owner-observed-gameplay
    description: "The owner-provided image still shows the Sony logo; interactive gameplay has not been reached."
    requirement: RETAIL-01
    verification:
      - kind: manual_procedural
        ref: "Owner-provided screenshot and report in this session; no commercial capture retained."
        status: fail
    human_judgment: true
    rationale: "Acceptance requires interactive gameplay, responsive input, a changing picture, and audible output in one local RetroArch session."
  - id: compatibility-scope
    description: "No compatibility record or public report changed; untested title/profile combinations remain unknown."
    verification:
      - kind: other
        ref: "Plan 19-06 remains halted; Plan 19-07 remains gated."
        status: unknown
    human_judgment: false
  - id: privacy-and-cleanup
    description: "The authorized local inputs were accessed only through temporary links. Only validated predicates and safe process status were retained; the process group was reaped and the exact scratch tree removed."
    verification:
      - kind: other
        ref: "runner_exit=0 timeout=no child_reaped=yes; scratch=absent."
        status: pass
    human_judgment: false
duration: "3.753s runner; total active work not separately measured"
completed: 2026-12-06
status: complete
commits: 0
plan_head_before: ba0012756982427b7cf696b29e1e94f34313a005
plan_head_after: ba0012756982427b7cf696b29e1e94f34313a005
---

# Phase 19 Plan 30: SetLoc I_STAT Clear and Post-RFE Observation

**The BIOS acknowledged the selected CD-ROM interrupt and returned through RFE, but made no CD-ROM port access during the remaining bounded window.**

## Sanitized result

The one PAL full-boot run emitted this validated predicate record:

```text
P30|setloc_response=INT3|setloc_status_error=no|setloc_gate=open|hintmask_int3=yes|cdrom_istat=yes|i_mask_cdrom=yes|cpu_mask_cdrom=yes|cpu_irq_pending=no|cpu_irq_entry=yes|rfe_after_setloc_irq=yes|first_write=None|accepted=no|command_pending=no|interrupt_pending=no|istat_clear_after_entry=yes|istat_clear_before_rfe=yes|tagged_irq_reentry_after_rfe=no|post_rfe_window_end=cap|post_rfe_hsts_read=no|post_rfe_result_read=no|post_rfe_rddata_read=no|post_rfe_hintsts_read=no|post_rfe_hsts_repeated=no|hsts_busy_set_seen=no|hsts_busy_clear_seen=no|hsts_result_ready_set_seen=no|hsts_result_ready_clear_seen=no|hsts_data_ready_set_seen=no|hsts_data_ready_clear_seen=no|hsts_parameter_ready_set_seen=no|hsts_parameter_ready_clear_seen=no|hintsts_irq_pending_seen=no|hintsts_irq_clear_seen=no
```

The five FIFO-head status samples were `yes, yes, yes, yes, no`; the CPU aggregate-pending sample is a descriptive read-time value, while the later matched entry independently re-read and passed the live gates. I_STAT bit 2 then made a real 1-to-0 transition after that entry and before RFE. No qualifying same-tag entry occurred after RFE. That negative is limited to the exact original tag while it remained live; device ACK retires the tag.

The post-RFE window reached its 1,200-frame cap without a CD-ROM HSTS, RESULT, RDDATA, or HINTSTS read, and without a later command-register write. The runner exited 0 in 3.753 seconds, did not time out, and its process group was reaped.

## Interpretation and blocker

This run rules out a persistent system I_STAT bit-2 latch through the observed RFE, and it found no same-tag/live-gate re-entry in the measured interval. It does not identify why guest execution stopped touching the CD-ROM. The prior bounded BIOS trace in Plan 19-14 also did not isolate a subsystem cause. Current authored checks do not reproduce the BIOS's wait after this RFE, so there is no evidence-backed source repair to make yet. The specific unresolved question is whether the BIOS continued in a wait on another subsystem or entered a guest execution loop before issuing another CD-ROM access. Any next diagnostic needs a new, bounded discriminator that retains aggregate predicates only; another screenshot would not answer it.

The owner still observes the Sony logo and no gameplay. RETAIL-01 remains failed/incomplete; COMPAT-04 remains unknown; Plan 19-06 remains halted and Plan 19-07 remains gated. Phase 19 and milestone v3.0 remain open. No release, compatibility claim, or milestone completion is recorded.

## Verification and cleanup

- Temporary committed-HEAD snapshot matched the expected eight instrumentation-only source edits; the pinned libchdr archive matched `pins.txt`.
- Runner-only offline configuration and `-Werror` build passed; repository tests, libretro, and the CHD tool were disabled.
- The temporary observer exercised the actual system I_STAT write and device FIFO ACK paths. Parser, process-group, privacy, HSTS/HINTSTS bank/lane, clear/re-raise, and no-read controls passed.
- The single fixed-argument run used the previously authorized local inputs; no names or paths were retained. No repo source, repository tests, RetroArch, CI, Docker, captures, raw output, stage, or commit was used.
- The exact scratch root is absent.

## Next action

No owner action is needed now. Before another code change, create an authored or aggregate-only diagnostic that distinguishes a BIOS wait on another device from a guest loop after RFE. After an evidence-backed repair, return to the owner's local RetroArch session for the required same-session gameplay, input, motion, and audio acceptance.
