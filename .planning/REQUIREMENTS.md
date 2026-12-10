# Requirements: schwaystation v3.0 — Prove a game plays

**Defined:** 2026-11-27

**Core Value:** PlayStation games behave as they do on the console, identically on every platform, from a small MIT-licensed C library that any host can embed.

## Milestone contract

v3.0 proves playable behavior through the existing C library, headless runner and libretro core. It uses two
evidence paths: an integrated, self-authored homebrew disc in automated RetroArch CI, and one owner-selected
retail title in a local RetroArch session using the owner's BIOS and disc. A playable session boots, accepts input
that changes gameplay, shows a changing picture and produces audible output.

No commercial BIOS, disc, save, screenshot, recording, RAM, trace or TTY content enters the repository, CI
artifacts or releases. The local run may record only the title identity, predicate result and date already allowed
by `ASSET_POLICY.md`; file names and paths stay local. OpenBIOS is the CI stand-in; the retail result uses the
owner's BIOS through the normal RetroArch content path. One retail title pass does not establish compatibility
for other titles or clear the libretro experimental marker.

Every behavior change has a gating check in `cmake --workflow --preset ci`. Determinism remains integer-only and
instance-owned. Keep real-host RetroArch test logic under `tests/retroarch/`, retain every named predicate, and
review changes for duplication, cohesion and maintainability; do not impose an unsupported fixed line ceiling.
No CI test
requires the owner's BIOS or disc. Phase 17 starts with mandatory
SEED-007. The repository-check inventory (`scripts/*.sh`, `tests/cmake/*.cmake`, `.githooks/*`) is 4,694 lines
at milestone start; Phase 17's absolute ceiling is 4,694 and ratchets down to the measured total at ship. Any
later phase that needs a repository-check change declares its absolute per-phase ceiling here before Plan 1.
Phase 18's measured starting inventory remains 4,694 lines. Its absolute ceiling is 4,703 lines, allowing the
net nine-line change to `tests/cmake/check_junit.cmake` for the exact-name media-parity skip exception required
by the six-lane CTest route; all other skipped tests remain failures. Plan 05's measured timing-fingerprint
controls require 11 additional repository-check lines to test workflow changes, functional composite-action
changes, and metadata-only action edits independently. Both Windows jobs failed the positive CRLF control on
reviewed head `cb8595f8`; the POSIX read-loop repair also failed on hosted Windows head `7b258ba2`. The Git
`--ignore-cr-at-eol` comparator passed that control on Windows x64 head `53fe1ae5`, but a later Windows policy
test exposed a missing PID-named timing scratch directory. Use `mktemp -d` under `RUNNER_TEMP` (falling back to
`TMPDIR`) to create this temporary state uniquely, and retain the embedded and terminal bare-CR negative
controls. The Windows native-sort failure on `d7dff395` showed that replacing `sort` alone was insufficient:
path records must retain literal control characters while remaining line-safe across jq's Windows output. Plan
05 initially used a jq newline probe and line-array decode. The hosted Windows x64 and ARM64 runs on
`ab3e8f93` then failed the early metric control because it could not open `.github/workflows/ci.yml` from the
decoded path list. The repaired producer URI-encodes each path before line transport, removes only the record's
transport CR, then decodes the original path bytes under the byte locale. Its recurring control forces CRLF
output on all hosts; POSIX keeps a non-ASCII, literal-CR filename and confirms that it changes the workload
fingerprint, while Windows uses filesystem-valid names and confirms the fingerprint stays stable. The Windows
x64 full suite on `c982deec` then exposed a test-only path scan resolving to Windows `FIND`; the harness now
supplies a sorted CMake path manifest and stubs bare `find` to prevent that host-command collision. These 25
regression-backed lines bring the inventory from 4,784 to 4,809. CI, Nightly, hygiene and workflow assertions use
this evidence-backed ceiling; ratchet it to the measured total at ship.

Phase 19's absolute ceiling is 5,460 lines. The pre-edit task-owned draft measured a 649-line combined minimum
for Plans 19-04 and 19-05: the 268-line exact-tree proof checker, 276 added lines of synthetic receipt controls,
99 lines of production roll-up controls, and six workflow wiring predicates. Plan 19-05 then measured 10 route
control lines and 96 roll-up route/mutation control lines, bringing the existing 5,354-line total to 5,460.
The additional controls exercise every required dependency through failure, cancellation, skip, missing-key,
missing-result and malformed-result cases, and prove unverified Main pushes retain the full matrix. This prevents
reuse after a wrong checkout tree, stale or ambiguous run/attempt/artifact/PR identity, or incomplete required-job
roll-up. The threshold is synchronized across CI, Nightly, hygiene and workflow assertions; ratchet it to the
measured total at ship.

## v1 Requirements

### Milestone tune-up (SEED-007)

- [x] **TUNE-07**: The tune-up compares up to the latest 40 CI runs with matching workflow, matrix and workload fingerprints, reports the critical path, duplicate work, flaky checks and core use, and makes no speedup claim when runs are not comparable.
- [x] **TUNE-08**: The tune-up reports the slowest matching job and run, reviews flaky checks, and derives any changed timeout from twice the slowest comparable run; it fixes the cause or names the stronger signal replacing a flaky check.
- [x] **TUNE-09**: A linked 1–5 review covers performance, CI/CD, ease of use, architecture, documentation, upgrade path and compatibility breadth; it makes and verifies one evidence-backed improvement to the weakest dimension.
- [x] **TUNE-10**: The tune-up remeasures the existing `quality.json` producers and ratchets their bounds to measured results, rechecks low-power device assumptions, and makes no guessed budget or quality-bound change.
- [x] **TUNE-11**: The tune-up checks repository settings, Dependabot, runner images and existing tool pins; refreshes affected maintainer, hardware and install documentation; updates the rolling roadmap and prompt coverage; and exports lessons without changing unrelated pins or caches absent evidence.

### Automated playability

- [x] **PLAY-01**: A self-authored, generated bootable disc reaches an interactive homebrew game through the normal OpenBIOS handoff in the hosted RetroArch job; within one session, scripted controller input changes gameplay, the picture changes over time, and audible output is present.
- [x] **PLAY-02**: Replaying the same homebrew input sequence produces deterministic output, and named RetroArch video/audio results agree with the runner's reference for the same guest and inputs.

### Retail playability and compatibility evidence

- [x] **RETAIL-01**: One owner-selected retail title reaches interactive gameplay in a local RetroArch session with the owner's BIOS and disc; input changes gameplay, the picture changes over time, and audible output is present. The result is recorded only with the title identity and predicates permitted by `ASSET_POLICY.md`; all commercial bytes, captures and private paths remain local.
- [x] **COMPAT-04**: Compatibility reporting records only the retail title and exact profile, media and playability predicates actually measured; every untested title or combination remains `unknown`, and libretro remains experimental until every required capability row passes.

## Future Requirements

- Fixed-size save states, rewind, run-ahead, frame-exact movies and Playstead continuation (SEED-002).
- A measured browser host and browser performance budgets (SEED-008).
- Broad title/provider/profile compatibility evidence and hardware-calibrated accuracy beyond one retail title (SEED-003).
- Debugger, GDB, scripting and AI interfaces (SEED-004); additional ports and JIT (SEED-005); renderer enhancements outside the hashed path (SEED-006).

## Out of Scope

| Feature | Reason |
|---------|--------|
| Claiming broad commercial-library compatibility or clearing `is_experimental` from one game pass | The required-capability matrix remains the public release criterion. |
| Committing or uploading commercial BIOS, disc, save, screenshot, recording, RAM, trace or TTY data | The asset policy keeps copyrighted content and local evidence private. |
| Physical-console hardware capture | No capture is available or planned; the accepted retail proof is a local RetroArch run. |
| Save states, movies, browser UI, debugger tools, JIT/ports or visual enhancements | These remain separate roadmap milestones and do not establish this playability proof. |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| TUNE-07 | Phase 17 | Complete |
| TUNE-08 | Phase 17 | Complete |
| TUNE-09 | Phase 17 | Complete |
| TUNE-10 | Phase 17 | Complete |
| TUNE-11 | Phase 17 | Complete |
| PLAY-01 | Phase 18 | Complete |
| PLAY-02 | Phase 18 | Complete |
| RETAIL-01 | Phase 19 | Complete |
| COMPAT-04 | Phase 19 | Complete |

**Coverage:**
- v1 requirements: 9 total
- Mapped to phases: 9
- Unmapped: 0

---
*Requirements defined: 2026-11-27*
*Last updated: 2026-11-27 after v3.0 roadmap traceability*
