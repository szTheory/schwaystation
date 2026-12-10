---
phase: 19-one-retail-game-plays-locally
plan: "12"
subsystem: host-disc-metadata
tags: [system-cnf, metadata-probe, region-detection]
requires:
  - phase: 19-11
    provides: "Full TOC bounds separate from readable data-track bounds"
provides:
  - "Host SYSTEM.CNF parser accepts one final DOS text EOF marker within the existing raw-size cap"
  - "Generated parser and ISO-probe coverage for marker placement and size boundaries"
affects: [19-06, 19-07]
requirements-completed: []
coverage:
  - id: system-cnf-final-eof
    description: "The shared parser accepts one final EOF marker, rejects embedded/repeated/post-marker bytes, and preserves the 2,047-byte raw input bound."
    requirement: COMPAT-04
    verification:
      kind: integration
      ref: "ctest --test-dir build/ci -R '^disc[.]cnf$' --output-on-failure --no-tests=error"
      status: pass
    human_judgment: false
  - id: metadata-probe-region
    description: "The metadata-only local probe now resolves PAL / Europe; boot and play remain unknown because the probe runs no frames."
    requirement: RETAIL-01
    verification:
      kind: other
      ref: "schwaystation-run --probe [owner-supplied local disc]"
      status: pass
    human_judgment: false
completed: 2026-12-05
status: complete
duration: 26min
commits: 1
---

# Phase 19 Plan 12: SYSTEM.CNF EOF compatibility

The host SYSTEM.CNF parser accepts one DOS text EOF marker only when it is the final byte. The raw file remains
limited to 2,047 bytes, including that marker. Embedded, repeated, and post-marker controls remain invalid.

The existing disc test now covers the parser boundaries and a generated ISO probe using the shared parser. The
local metadata-only probe now exits successfully and resolves PAL / Europe. Its boot and play fields remain
unknown; this check does not run the game.

## Verification

- TDD red: the new SYSTEM.CNF assertion failed before the parser change; the wrapper confirmed the expected
  failure and exited 0.
- `cmake --build --preset ci --target schwaystation-test-disc-image schwaystation-run schwaystation_libretro`
  — exit 0.
- Selector uniqueness check and `LC_ALL=C sort -c tests/disc/inventory.txt` — exit 0.
- `ctest --test-dir build/ci -R '^disc[.]cnf$' --output-on-failure --no-tests=error` — exit 0; 1/1 passed.
- `git diff --check -- host/disc_image.h tests/disc/image.c` — exit 0.
- `schwaystation-run --probe [owner-supplied local disc]` — exit 0; region guess PAL, licence area Europe;
  boot and play status unknown. No raw output or private media metadata was retained.
- Independent plan check and focused code review passed. No hosted CI or act run was needed for this existing
  portable test lane.

The shell environment cannot access the RetroArch app or its configured core directory, so the newly built
`build/ci/libretro/schwaystation_libretro.dylib` has not been installed or loaded there. The same-session
gameplay, input, moving-picture, and audible-output predicates remain unverified. RETAIL-01 and COMPAT-04 remain
pending for Plan 19-06. No screenshots, audio, CNF text, paths, hashes, BIOS data or generated media were kept.
