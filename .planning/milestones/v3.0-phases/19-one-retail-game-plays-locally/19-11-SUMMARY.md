---
phase: 19-one-retail-game-plays-locally
plan: "11"
subsystem: host-disc-probe
tags: [iso9660, cue, mixed-mode, region-detection]
requires:
  - phase: 19-03
    provides: "Host-side disc metadata probe and generated disc image test seam"
provides:
  - "Separate full-disc ISO volume-space bound from readable data-track bound"
  - "Generated mixed-mode CUE regression with invalid-volume and audio-tail controls"
affects: [19-06, 19-07]
requirements-completed: []
coverage:
  - id: mixed-mode-volume-bound
    description: "A PVD matching the validated full-disc TOC span is accepted while directories and boot extents remain inside the data track. This repairs metadata probing only; RETAIL-01 and COMPAT-04 remain pending."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^disc[.]cnf$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: mixed-mode-negative-bounds
    description: "The generated probe rejects a PVD extending beyond the TOC and a boot extent in the audio tail."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^disc[.]cnf$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
completed: 2026-12-05
status: complete
duration: 15min
commits: 1
---

# Phase 19 Plan 11: Mixed-mode ISO probe bounds

The host probe now accepts an ISO volume whose declared space reaches through the complete validated
disc span, while keeping directory entries, executable extents, and sector reads within the selected
data track. This fixes a false metadata rejection for mixed-mode discs; it does not establish that the
selected retail game boots or plays.

## Changes

Added separate geometry limits for full-volume validation and readable data-track contents. Provider
images use the validated TOC; ordinary CUE input reuses the existing disc-image CUE parser and TOC. Raw
ISO and single-track PBP sources continue to use their existing sector count for both limits.

Extended the existing generated `disc.cnf` case with a short data track and generated audio tail. The
positive case accepts a full-disc PVD while reading metadata from the data track. Negative controls
reject a PVD beyond the disc and a boot executable extent in the audio track. The generated CUE and
track files are removed by the test cleanup path.

An independent focused review found no remaining correctness or bounds issues. The review is recorded
in `19-11-REVIEW.md`.

## Verification

- Red test before the source fix reached the intended mixed-mode PVD-volume assertion; the wrapper
  confirmed the expected failure and exited 0.
- `cmake --build --preset ci --target schwaystation-test-disc-image schwaystation-run` — exit 0.
- Selector uniqueness check and `LC_ALL=C sort -c tests/disc/inventory.txt` — exit 0.
- `ctest --test-dir build/ci -R '^disc[.]cnf$' --output-on-failure --no-tests=error` — exit 0; 1/1 passed.
- `git diff --check -- host/disc_probe.c tests/disc/image.c` — exit 0.
- Generated `schway-disc-cnf-*` files were absent after the test. The synchronous CTest command returned
  after its test process completed. No hosted CI or `act` run was needed for this existing focused lane.

The local RetroArch session still needs to be rechecked with the corrected probe. `RETAIL-01` and
`COMPAT-04` remain pending until the same-session gameplay, input, moving-picture, and audible-output
acceptance is established.
