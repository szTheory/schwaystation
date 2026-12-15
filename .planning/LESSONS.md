---
title: "Lesson exchange"
summary: "Lessons imported from the owner's sibling emulators (hypotheses until reproduced here) and the template for exporting this project's lessons."
read_when: "At every discuss step, at each phase or milestone boundary, when a sibling lesson might apply, or when the owner asks to export lessons."
updated: 2026-12-15
---

# Lesson exchange

Rules that came from these lessons live in `AGENTS.md` and `.planning/preparation/DECISIONS.md`, because agents
read those files; this ledger records where each rule came from and whether it has been reproduced here.
AGENTS.md says to re-read this file at every discuss step: a sibling planning on the same day as an export still
missed one (XFER-059), and a third sibling repeated XFER-005 a week later (XFER-100), so reading at kickoff alone
is not enough.

## Protocol

- **Inbound.** A sibling's lesson is a hypothesis until its mechanism is shown to apply here. Record the source
  project and revision, whether it was implemented or only planned there, how this project differs, and the
  local decision. Supersede entries; do not erase them.
- **Outbound.** When the owner says "export lessons", produce one pasteable block per lesson in the template
  below. Exclude paths, identities, private disc names and hashes, BIOS bytes, credentials and transcripts. Never
  imply that another console shares a PlayStation timing behaviour.
- **IDs.** `SW-<AREA>-<NNN>` for lessons learned here (areas: GSD, CI, REL, TEST, ARCH, PERF, AUDIO, VIDEO, HOST,
  LEGAL, DOCS); `XFER-NNN` for imports. IDs are unique; a test (`policy.lessons_unique`) rejects duplicates,
  because a sibling's ledger reused two IDs (XFER-069).
- **Status vocabulary.** observed → reproduced → adopted → superseded (or rejected, with the reason).
- **How this project differs.** The CPU is a MIPS R3000A with a GTE coprocessor, not an 8-bit core; a BIOS is
  required by the hardware and never enters the repository; fixtures are PS-EXE files or disc images, not
  cartridges; the host surface (GPU, SPU, CD-ROM, MDEC) is several times larger than a sibling's.

## Template

```
Lesson <ID> (<date>, <project>@<revision>)
Symptom and reproduction: …
Root cause / invariant: …
Fix and evidence (command, exit status, run URL): …
Applies when: …
Does not establish: …
Suggested check: …
Sources: …
Status: observed | reproduced | adopted | superseded
```

## Imported lessons, first batch (2026-10-19, preparation; as imported by muhtari on 2026-10-15)

These 33 were imported by muhtari from nesturbator, gabbaboy, glueyneo, playstead, lattice_stripe and exifcleaner,
and re-imported by cogmaster on 2026-10-18. muhtari `.planning/LESSONS.md` at `952fce9701175c` carries the
original evidence columns; cogmaster `.planning/LESSONS.md` at `abd950941e93` carries the dispositions re-judged
here for a PlayStation core.

| ID | Lesson | Source | Local disposition |
|---|---|---|---|
| XFER-001 | Pre-write every artifact GSD would ask for and dry-run the roadmapper on a copy; the kickoff then resumes at roadmap creation. | nesturbator | adopted (this preparation; GSD-HANDOFF) |
| XFER-002 | Phase 1 is a content-free walking skeleton that ships the whole release pipeline; every later phase ends in a release by merging. | nesturbator | adopted (v1.0 phase 1 boots no BIOS and no disc: a built-in test frame) |
| XFER-003 | Requirements written as the command that proves them make verification mechanical. | nesturbator | adopted (REQUIREMENTS) |
| XFER-004 | Verification is automation-first; the owner is asked only for consent or irreducible judgement. | nesturbator; gabbaboy | adopted (AGENTS rule 6) |
| XFER-005 | Implement the whole CPU against exhaustive public vectors before any game; never grow it opcode by opcode from a game trace. | glueyneo | adopted (v1.0 phase 2: the R3000A against SingleStepTests/r3000 at `51e227447d0b`; phase 3: the GTE against the ps1-tests table) |
| XFER-006 | Governance machinery must stay proportional; per-file rights digests, prose validators and threat registers consumed a sibling's milestone. | glueyneo | adopted (AGENTS rule 7) |
| XFER-007 | Review warnings about test code that grow into requirements stalled a milestone; keep only host checks tied to a requirement or recurring regression, and review for duplication and cohesion. | nesturbator | adopted (AGENTS rule 7; fixed LOC limits require evidence of a defect-preventing threshold; see XFER-044) |
| XFER-008 | A release PR opened with the default Actions token needs maintainer approval and blocks; mint a GitHub App token for every bot merge. | gabbaboy | adopted (ENGINEERING; owner task) |
| XFER-009 | Aligned machine-edited version comments broke formatting and silently blocked releases; keep machine-edited lines out of aligned blocks and check the release PR at every phase close. | nesturbator | adopted (`version.txt` only) |
| XFER-010 | Merges after a phase's verification make it stale and force override closeouts; decide the closeout policy up front. | nesturbator | adopted (GSD-HANDOFF) |
| XFER-011 | Tests that skip themselves hid a broken GUI path; RetroArch aborts inside the agent sandbox, so the hosted job is the evidence. | nesturbator | adopted (no self-skip; hosted e2e) |
| XFER-012 | Timeouts guessed instead of measured cancelled green runs; use twice the slowest recent run with its run ID. | nesturbator | adopted (ENGINEERING) |
| XFER-013 | A CTest regex with `--no-tests=error` does not prove each named test ran; keep an exact executed-test inventory and make negative controls assert the specific failure. | gabbaboy | adopted (ENGINEERING) |
| XFER-014 | A globally ignored ROM extension silently dropped new fixtures; exempt the fixture directory and count tracked files. | gabbaboy | adopted (`.bin`, `.cue`, `.iso`, `.exe` ignored globally; `tests/fixtures/` exempt and counted) |
| XFER-015 | Agents read AGENTS.md and the plan, not the lessons file; a lesson becomes a control only as a rule plus a failing check. | gabbaboy | adopted (this file's preamble; AGENTS) |
| XFER-016 | Prove playability with one integrated host session: boot, a control that changes play, moving picture, audible sound. | nesturbator, gabbaboy | adopted (v1.0 phase 3 and 4) |
| XFER-017 | Diagnose a stalled guest at its first divergence with a bounded trace; more cycles prove nothing. | nesturbator | adopted, strengthened (first-fault capture in the runner from phase 1; XFER-055) |
| XFER-018 | Confidence-qualified models: implement the best-supported model, label what is unmeasured, stop gap loops that lack new evidence. | gabbaboy | adopted (DECISIONS) |
| XFER-019 | A repository's licence is not the licence of every byte in a built ROM (SDK runtime, fonts, compiler libraries). | genewhip | adopted (ASSET_POLICY: a PS-EXE built with PSn00bSDK carries MPL-2.0 runtime bytes; fixtures are pure assembly or carry notices) |
| XFER-020 | A cited licence was wrong at the pinned commit; check the LICENSE at the exact pin. | nesturbator | adopted (PROVENANCE) |
| XFER-021 | CI that runs on every branch push and on the pull request doubles cost; push triggers only `main`. | gabbaboy | adopted (ENGINEERING) |
| XFER-022 | A README that doubles as the CI manual grew to 114 KB and buried the install line; split user and maintainer docs with budgets. | nesturbator | adopted (AGENTS rule 5) |
| XFER-023 | GSD's config writer merges the owner's global defaults; write config with an empty `GSD_HOME`. | GSD 1.17.0 | adopted; re-checked on 1.18.0 (tested, XFER-097) |
| XFER-024 | GSD's ship step pushes a CI-skip commit to the PR branch; squash messages must come from the PR title and body. | GSD 1.17.0 | adopted; re-checked on 1.18.0 (tested, XFER-096) |
| XFER-025 | Homebrew whose licence is unclear makes a poor CI fixture; self-authored test programs, designed so the oracle cannot be fooled, were cheaper and safer; a gate that exists but never executes is the real hazard. | playstead | adopted (CONFORMANCE: self-authored PS-EXE fixtures with a RAM mailbox) |
| XFER-026 | A newly queued run cancels the pending one in its concurrency group even with `cancel-in-progress: false`; CI must build release-please's `sha`. | lattice_stripe | adopted (ENGINEERING) |
| XFER-027 | A publish job must be safe to re-run: `GET releases/tags/{tag}` omits drafts; a full re-run skips publish once the release PR is tagged. | lattice_stripe, exifcleaner | adopted, strengthened (XFER-039) |
| XFER-028 | A scheduled reporter that tested a piped `$?` under `bash -e` without `pipefail` stayed green while its report listed failures. | lattice_stripe | adopted (ENGINEERING) |
| XFER-029 | Pipeline fixes titled `fix(release):` cut ten patch releases in one day; a title lint outside the required check let bad scopes reach `main`. | lattice_stripe | adopted (`scripts/check-title.sh` in the required check) |
| XFER-030 | Check each release as a user would: download from `releases/latest/download/`, verify `SHA256SUMS`, pin the attestation to the release workflow. | lattice_stripe, exifcleaner | adopted (ENGINEERING) |
| XFER-031 | A live setting that no check covered made every Dependabot auto-merge run fail; a drift check must cover every setting it applies. | lattice_stripe | adopted (`apply-repo-settings.sh --check`) |
| XFER-032 | GitHub Actions updates are mostly majors, so a Dependabot group that includes majors never qualifies for patch/minor auto-merge. | lattice_stripe | adopted (ENGINEERING) |
| XFER-033 | An executable-only phase-completion gate grew to about 3,400 lines with its verifier and tests. | exifcleaner | rejected: AGENTS rules 6–8 keep the policy without the machinery |

## Imported lessons, second batch (2026-10-19, preparation; muhtari's first week and the older siblings, as imported by cogmaster on 2026-10-18)

| ID | Lesson | Source | Local disposition |
|---|---|---|---|
| XFER-034 | GSD's config writer merges `$GSD_HOME/.gsd/defaults.json`; a global yolo mode and web gates leak into a public `config.json`. Write it with `GSD_HOME` pointing at an empty directory. | muhtari MU-GSD-001 | adopted; still true on 1.18.0 (tested, XFER-097) |
| XFER-035 | `/gsd-ship` titles PRs "Phase N: name" and pushes a `[ci skip]` commit; squash title = PR title, body = PR body; retitle as a Conventional Commit. | muhtari MU-GSD-002 | adopted; still true on 1.18.0 (tested, XFER-096) |
| XFER-036 | `/gsd-verify-work` after a passing execute is redundant and can start gap planning; run it only for `human_needed`. | muhtari MU-GSD-003 | adopted (GSD-HANDOFF) |
| XFER-037 | `branching_strategy: phase` forks only at execute; branch before the first committing step and let a pre-commit hook refuse `main`. | muhtari MU-GSD-006 | adopted (AGENTS rule 10; hygiene) |
| XFER-038 | Dry-run the roadmap step on a copy before the real kickoff. | muhtari MU-GSD-007 | adopted (GSD-HANDOFF) |
| XFER-039 | A fresh draft release is missing from `gh release list` and lookups read only 100 releases; address drafts by release ID with `gh api`, use `--paginate`. | muhtari phase 1 | adopted (ENGINEERING) |
| XFER-040 | release-please 17.6.0: `initial-version` applies only while the manifest says `0.0.0`; `feat` bumps minor before 1.0 only with `bump-patch-for-minor-pre-major: false`; use a `Release-As:` footer. | muhtari MU-REL-001 | adopted (ENGINEERING) |
| XFER-041 | Events caused by `GITHUB_TOKEN` start no workflow runs; Dependabot-triggered runs see only Dependabot secrets; store the App key as a Dependabot secret too. | muhtari MU-REL-002 | adopted (owner task) |
| XFER-042 | A `.planning`-only PR ran the whole matrix; skip heavy jobs with a `changes` job while the aggregator still reports; never a trigger-level `paths` filter. | muhtari MU-CI-002 | adopted (ENGINEERING) |
| XFER-043 | Repository settings drift from their docs; keep settings as a script with a `--check` mode run at each tune-up. | muhtari MU-CI-003 | adopted (`scripts/apply-repo-settings.sh`) |
| XFER-044 | A real-host e2e phase added about 10,250 test lines and changed nothing under `src/`. Treat this as a maintainability warning: keep the harness scoped and review growth for duplication and cohesion. The 300-line threshold had no demonstrated defect-prevention value and was removed on 2026-12-01. | nesturbator phase 16; owner correction in Phase 18 | adopted (AGENTS rule 7; review-only, no LOC CTest) |
| XFER-045 | Agents invent attempt quotas, "formal slots" and once-only ceremonies to stop loops, and the quotas become the work. | glueyneo METHODOLOGY; nesturbator STATE | adopted (AGENTS rule 8; see XFER-099 for the worst case) |
| XFER-046 | A requirement that needs a *published* release cannot pass before merge and kept a phase open with a "publication gap" plan. | nesturbator EVID-04 | adopted (confirmed at ship instead; XFER-092) |
| XFER-047 | A milestone scoped as evidence plus governance shipped no release in five days; every milestone names a behaviour a player can see. | nesturbator v4 | adopted (PRODUCT-ROADMAP) |
| XFER-048 | Eight phases merged without a release because release was deferred to a milestone-end phase; the owner stopped it by hand. | gabbaboy v0.2 phase 15 | adopted (AGENTS rule 10: every phase releases) |
| XFER-049 | A fuzz *harness* assertion blocked a release; a failing harness is a test bug to triage; fuzz targets are report-only until green for N runs. | gabbaboy `tests/fuzz_core.c` | adopted (AGENTS rule 8; ENGINEERING); reproduced again at gabbaboy's phase 15 pause (XFER-102) |
| XFER-050 | No rights-clear game fixture was ever admitted for a hardware milestone, so 128 plans produced no game evidence; choose or author the fixture before the milestone starts. | gabbaboy D-101 | adopted (CONFORMANCE: PS-EXE fixtures named at kickoff; the hardware needs a BIOS, so the BIOS-free boot path and the BIOS the owner supplies locally are both decided before phase 3) |
| XFER-051 | Perf regressions were found only at milestone end; arm the per-PR instruction-count gate in phase 1–2. | gabbaboy 15-05; nesturbator v2 | adopted (ENGINEERING; DECISIONS); reproduced at gabbaboy 15-05 (XFER-102) |
| XFER-052 | Release qualification that required a first-time fork contributor and an independent approver halted a workstream for a solo maintainer. | glueyneo workstream 1 | adopted (AGENTS rule 8); that workstream is still halted since 2026-10-07 |
| XFER-053 | On OpenGSD 1.15 a stale `gaps_found` report routed back to gap planning without re-verifying; run one fresh verifier before any gaps plan. | glueyneo 2026-10-04 note | observed; 1.18.0 re-runs the verifier on a stale report (tested, XFER-098); keep the rule until the first `gaps_found` here |
| XFER-054 | A permission denial was treated as a verification result; write evidence from the command that produced it, from the repository root, with no `cd` chains. | glueyneo; muhtari 01-01 | adopted (AGENTS rule 11) |
| XFER-055 | Tooling grew to 1.4× the emulator and no game booted; the last fault's address was never captured. Put first-fault capture (PC, address, width, device) in the runner from phase 1. | glueyneo | adopted (ARCHITECTURE; HOSTS) |
| XFER-056 | 8 of 13 phase-1 plans were fixture and toolchain provenance (patched MAME builds, an expired signing key halting Binutils). Pin the assembler tarball by SHA-256; keep signature chains off the critical path. | genewhip phase 1; gabbaboy | adopted (ENGINEERING: the mipsel toolchain and PSn00bSDK pinned by SHA-256); genewhip still has two halted phase-1 plans (XFER-101) |
| XFER-057 | Preparation pinned a sibling commit that existed only on an unpushed branch; six plans re-fetched seeds. Pin only commits the public API answers 200 for; fetch with `gh api`, never from a local checkout. | muhtari phase 1 | adopted (AGENTS rule 12) |
| XFER-058 | Plan acceptance text hard-coded tool output that changed (CTest 4 summary line, CMake 4.4 ConfigVersion text). Accept on exit status and tolerant regexes. | muhtari phase 1 | adopted (AGENTS "GSD summaries"; ENGINEERING) |
| XFER-059 | A sibling planned to grow its CPU by instruction family from ROM demands two weeks after XFER-005 was exported; lessons were not re-read at discuss. | genewhip 02-CONTEXT D-32 | adopted (AGENTS preamble: re-read at every discuss) |
| XFER-060 | CMake 4 leaves `CMAKE_OSX_SYSROOT` empty so Homebrew clang-tidy misses `string.h`; Apple clang lowers `memset` to `_bzero`, breaking a freestanding allowlist. | muhtari 01-11, 01-01 | adopted (ENGINEERING) |
| XFER-061 | `file(WRITE)` writes CRLF on Windows so hash files differed with equal values; use `file(CONFIGURE … NEWLINE_STYLE UNIX)`. | muhtari 01-14 | adopted (ENGINEERING) |
| XFER-062 | A script that exits on first match under `pipefail` kills the upstream `gh api` with SIGPIPE; read all input, then decide. | muhtari 01-14, 01-15 | adopted (ENGINEERING) |
| XFER-063 | `[skip ci]` in a PR *title* becomes the squash subject and suppresses CI on `main`; the title check scans title and body. | muhtari 01-15 | adopted (`scripts/check-title.sh`) |
| XFER-064 | A code-review fix round after verification changed 25 files including the release workflow; the rehearsal predated the fixes. Review before verification; rehearsal re-runs on release-input changes and joins `CI required`. | muhtari 01-VERIFICATION | adopted (AGENTS rule 7; ENGINEERING); cogmaster moved the rehearsal into `ci.yml` |
| XFER-065 | Phase-1 leaves a tail of CI follow-ups (arming the perf gate needs post-merge evidence; promoting a report-only lane). Budget one `ci:` PR right after the first merge. | muhtari todos | adopted, strengthened (XFER-104: the tail PR is a numbered step before phase 2 discuss) |
| XFER-066 | A CPU phase planned as 16 strictly sequential waves; opcode groups and devices that do not share an inventory can run in parallel waves. | muhtari phase 2 plans | adopted, refined (XFER-083: plan 1 lands the whole CMake skeleton, then CPU opcode classes, COP0 and GTE run in parallel with per-directory inventories) |
| XFER-067 | Native failures came from the shell and the host, not the emulator (dash noclobber exit codes, timing bounds on ASan hosts); no stateful shell harness around RetroArch, and CI shell scripts run under dash. | nesturbator 16-22 | adopted (ENGINEERING; HOSTS) |
| XFER-068 | Owner attention is the scarce resource across five parallel projects: a sibling sat 14 days at a phase boundary. Keep phases short and self-contained, each a release. | genewhip log | adopted (six short phases in v1.0) |
| XFER-069 | A lesson ledger reused IDs; keep a uniqueness check. | gabbaboy LESSONS | adopted (this file's protocol) |
| XFER-070 | Instance-owned machine on an integer master timeline with device deadlines; bounded stepping with stop reasons; RTC/time injected by the host and a CTest proving no host clock; every claim scoped to build, model and corpus; suites declare their exclusion count; deferred registers fail closed. | gabbaboy D-009…D-073 | adopted (ARCHITECTURE: the PS1 has no RTC, but the CD-ROM's seek and read timing is a device deadline, never a host clock) |
| XFER-071 | Under PIC a file-scope `const` table of function pointers lands in `.data.rel.ro` and fails a no-mutable-globals check; dispatch with `switch`. | muhtari MU-ARCH-001 | adopted (DECISIONS: MIPS opcode and GTE dispatch by `switch`) |
| XFER-072 | A permissive licence today does not clear a repository's history or its embedded firmware; audit licence history and per-file editors at the pin. | muhtari MU-LEGAL-001 | adopted (PROVENANCE: DuckStation's relicence and any repository shipping a BIOS are facts-only) |
| XFER-073 | The `theft` property-testing library needs `fork`; a ~60-line seeded splitmix64 harness covers the need on every platform. | muhtari MU-TEST-001 | adopted (ENGINEERING) |
| XFER-074 | GSD's secret-read guard blocks agents from `.env.local` and key files; secret setup is an owner command. | muhtari MU-GSD-008 | adopted (GSD-HANDOFF) |
| XFER-075 | GitHub's App manifest flow makes the release App one owner command; a helper pipes the key into `gh secret set` for Actions and Dependabot. | muhtari MU-REL-004; cogmaster `scripts/setup-release-app.sh` | adopted (GSD-HANDOFF) |
| XFER-076 | A hygiene rule that scans for a header signature must not contain the signature itself as text, or every copy of the script matches. | muhtari hygiene | adopted (`scripts/hygiene.sh` compares the PS-EXE magic and the Sony licence string as hex) |
| XFER-077 | Hosted ASan outgrew job and per-test timeouts; scale sanitizer timeouts in one pass after registration, per CMake directory. | gabbaboy GB-CI-004, GB-CI-005 | adopted (ENGINEERING: `policy.timeout_scaled`; a PS1 frame is heavier, so measure early); seed gate (SEED-007): not phase-1 work unless a requirement names it |
| XFER-078 | CMake embeds the git revision at configure time; reconfigure after committing or the build reports a stale revision. | gabbaboy GB-GSD-020 | adopted (FRAME-05: `build.revision_matches_head`) |
| XFER-079 | A failing negative control leaks under LSan, which replaces its exit code; run controls with leak detection off and free before failing. | gabbaboy GB-CGB-002 | adopted (ENGINEERING: `expect_fail.cmake`) |

## Imported lessons, third batch (2026-10-19, preparation; new since 2026-10-15)

Read this session: muhtari at `ecbe7f52aa37` (0.2.0 published by `ce8a6174ec03` on 2026-10-19), cogmaster at
`abd950941e93` (phase 1 plans 01-08 of 12 done on 2026-10-19), nesturbator `41bb1f170eb6`, gabbaboy
`954ca111c7e6`, glueyneo `a18cc171e831`, genewhip `f0230d095d8b`, playstead `f7a5c9ba293c`, and the installed
GSD 1.18.0 package (`VERSION` reads `1.18.0`; the 1.17.0 package is not installed, so rows XFER-096 to 098
record what 1.18.0 does, not a diff).

| ID | Lesson | Source | Local disposition |
|---|---|---|---|
| XFER-080 | CPU vector harness: a committed per-opcode sample (one chunk per opcode) runs on every PR lane; the full public set is fetched nightly at a pin with a SHA; the harness exits 1 on a zero-test run and refuses a chunk with count 0 naming the offset. | muhtari 02-01…02-03, 02-14 @`ce8a6174ec03` | adopted (phase 2: a sample per MIPS opcode class on every lane; the full set or the own-EXE suite nightly) |
| XFER-081 | Vectors localise faults: 223 of 256 opcodes passed before decimal mode and the 33 failures were exactly the decimal forms; after the fix no other opcode needed a change, and the full 2,560,000 tests passed on every leg. | muhtari 02-02 | adopted (expect the same for load-delay, branch-delay and exception classes: pin each as a labelled vector class) |
| XFER-082 | GitHub sends nothing for 75–80 s while packing a vector repository's blobs; `--filter=blob:none` makes the checkout the slow step, so `GIT_HTTP_LOW_SPEED_*` is set on fetch and checkout; measured fetch TIMEOUT 220 s, job 8 min. | muhtari 02-14, 02-16 | adopted (ENGINEERING: nightly fetch rule) |
| XFER-083 | Phase 2 (16 plans) ran sequentially with `parallelization: false`; the research graph showed the CPU and the header/probe plans independent, with `CMakeLists.txt`, `internal.h` and the inventories as merge hotspots. cogmaster kept phase 1 sequential because `tests/inventory/ci.txt` is touched by nearly every plan. | muhtari 02-RESEARCH; cogmaster 01-RESEARCH | adopted (plan 1 lands the whole CMake skeleton and per-directory inventories; later waves run in parallel only where no inventory is shared) |
| XFER-084 | Measuring timeouts at phase close cost a 33-minute plan: per-test times came from job logs (`gh api …/logs --allow-escape-sequences`) because CI uploaded no JUnit, and dispatched runs on one commit share a concurrency group, so samples came one at a time. | muhtari 02-16 | adopted (every lane uploads its JUnit as an artifact; a `-P` script computes twice-the-slowest from them); seed gate (SEED-007): not phase-1 work unless a requirement names it |
| XFER-085 | Phase 2 took three code reviews and two fix rounds in one day; the rule "at most two fix rounds" moved the leftovers (WR-05, IN-04, IN-05) into a todo bound to the next phase's first caller, and the verifier re-ran after each fix round (fix 20:14Z, verify 20:24Z). | muhtari 02-REVIEW-DISPOSITION, 02-VERIFICATION | adopted (AGENTS rule 7 cap; one todo per deferred finding, named by the plan that will close it) |
| XFER-086 | A gate-code budget written as "a tenth of `src/`" was exceeded 2.1× to 7.4× by phase 3 depending on what counts, because gates are front-loaded while `src/` is small; no phase's plans could meet it. | muhtari 03-RESEARCH "Gate-Code Budget" | adopted, changed (AGENTS rule 7 here: an absolute line budget per phase plus a ratchet, measured at ship) |
| XFER-087 | A contract on an internal entry point with no production caller (a bus request returning 1 or 0) over-promised and drew a third review; settle such contracts in the phase that adds the first caller. | muhtari 02 WR-05 | adopted (internal APIs are documented when their first caller lands) |
| XFER-088 | MSVC rejects `(uint8_t)~CONST` as C4310; x64 references `__ImageBase` for a switch jump table once the TU joins an archive; ARM64 exports a string literal as an external COMDAT, so core string constants are `static const` byte arrays; clang-format 21 reflows a one-line header. | muhtari 02-05, 02-06, 02-09, 02-08 | adopted (ENGINEERING `abi.undefined` allowlist; hygiene format pin 21) |
| XFER-089 | `file(DOWNLOAD file://… RANGE_START n)` is the one CMake call that copies a byte range containing NULs; a scan makes its temporary directory outside every archive's directory. | muhtari 02-15 | adopted (the 2,048-byte PS-EXE header is stripped the same way in `-P` scripts) |
| XFER-090 | Discuss ran four advisor agents in parallel at calibration tier `minimal_decisive` from the owner's fan-out brief, reconciled them, and asked the owner only two questions (a public API addition and a requirement that could not pass as written). | muhtari 02-CONTEXT, 03-CONTEXT | adopted (GSD-HANDOFF discuss protocol) |
| XFER-091 | The public API grows consumer-minimal per phase: API version N adds only names with a phase consumer, `tests/api/vN.c` touches every new name, and the header comment reads the macro rather than a literal so it cannot drift. | muhtari 03-CONTEXT D-01, D-02; cogmaster 01-06 | adopted (ARCHITECTURE API policy) |
| XFER-092 | Ship mechanics that held twice: a probe PR is closed unmerged before `/gsd-ship`; `bump-minor-pre-major: true` plus a `feat:` squash cuts 0.N.0; the "merge publishes 0.N.0" criterion is recorded `pending-ship` and set to pass after the release run. | muhtari 01-21, 02-16, `1a4a8faa303b` | adopted (REQUIREMENTS wording; GSD-HANDOFF ship step) |
| XFER-093 | cogmaster 01-08 took 45 min against 4–13 min for its siblings because the format gate arrived in plan 8 and reformatted five files from earlier plans; `check-title.sh` also matched a non-ASCII letter in the caller's locale. | cogmaster 01-08 @`c54238292af3` | adopted (hygiene preset and format gate in plan 1; scripts set `LC_ALL=C`) |
| XFER-094 | cogmaster phase 1 is a port of muhtari at its 0.1.0 pin: 126 files fetched with `gh api`, 8 plans in one day at 4–13 min each; STATE records runtime and model per GSD step. | cogmaster 01-RESEARCH, STATE @`abd950941e93` | adopted (phase 1 ports cogmaster at its phase-1 release pin; STATE keeps the runtime log) |
| XFER-095 | A preparation pack that lists gates no requirement names invites them all into phase 1 and repeats XFER-006 and 044; each such gate is a seed unless a requirement names it. | cogmaster 01-RESEARCH pitfalls | adopted (ENGINEERING marks seed gates; REQUIREMENTS names the phase-1 gates) |
| XFER-096 | GSD 1.18.0 ship: the PR is still titled `Phase N: name` (`workflows/ship.md:376`), the ship-note commit still carries `[ci skip]` (`:494`), and when that leaves the PR BLOCKED with zero checks the step pushes an empty `chore: trigger CI` commit (`:520–524`); two extra commits land on the branch. | GSD 1.18.0 (tested) | adopted (squash from PR title and body, XFER-035, now matters twice) |
| XFER-097 | GSD 1.18.0 config: the writer still merges `$GSD_HOME/.gsd/defaults.json` (`bin/lib/config.cjs:295, 312`); the loader now warns on stderr when a project config shadows the global file (`bin/lib/config-loader.cjs:933–941`, #3532) but changes no precedence; `--auto` is still a substring match (`workflows/execute-phase.md:193`); the instruction-file generator still keys on `<!-- GSD:…-start -->` markers and defaults to `.claude/CLAUDE.md` (`bin/lib/profile-output.cjs:245–247, 964`); an interrupted kickoff resumes at the first missing artifact (`workflows/new-project.md:99`, #4040). | GSD 1.18.0 (tested) | adopted (XFER-001, 023, 034 and MU-GSD-004/005 hold unchanged) |
| XFER-098 | GSD 1.18.0 execute-phase re-runs the verifier when the report is missing or stale (`workflows/execute-phase.md:394–397`, #2868, #4682), and verify-work marks gaps resolved when a gap plan with a SUMMARY names them (`workflows/verify-work.md:507`, #1921). | GSD 1.18.0 (tested) | observed (XFER-053's stale route looks addressed; confirm at the first `gaps_found`) |
| XFER-099 | nesturbator plan 16-22 accepted 0 of 3 tasks in four days: it metered itself with a 3,600,000 ms monotonic "allowance", "formal slots" and a boot-identity `sysctl` the sandbox denies; a reboot made the clock incomparable; fourteen checkpoint and amendment documents followed and no source changed since 2026-10-16. | nesturbator STATE @`41bb1f170eb6` | adopted (AGENTS rule 8 extended: no self-metering clocks or privileged OS queries in plans; a plan whose evidence depends on a value the sandbox cannot read is re-planned, not amended) |
| XFER-100 | glueyneo 05-02 and 05-03: 212 commits tagged 05-02 and 05-03 since 2026-10-14 adding 68000 forms one addressing mode at a time from the guest's demands (MOVE.B indirect, CMPA immediate, CLR.L memory), estimate confidence `low`; the third sibling to repeat XFER-005 after it was exported. | glueyneo @`a18cc171e831` | adopted (the R3000A and the GTE are finished against vectors before any EXE; the discuss step quotes XFER-005 and 100) |
| XFER-101 | genewhip: 30 plans over two phases at 35 min average and up to 103 min per plan, two phase-1 plans halted on toolchain provenance, no remote, no tag, no release, and a "non-gating" smoke test. | genewhip STATE @`f0230d095d8b` | adopted (a remote and a release before phase 2; a plan past 30 min is split; no non-gating tests) |
| XFER-102 | gabbaboy v0.2 phase 15 was paused by the owner at 4 of 10 plans after a fuzz-harness assertion blocked the campaign and a 23.96 % slowdown against v0.1.0 surfaced at milestone-end qualification; the retrospective adds: budget a freshness refresh when shared files change late, give the roadmap a `## vX.Y` heading, record model mix per session. | gabbaboy STATE, RETROSPECTIVE @`954ca111c7e6` | adopted (perf gate armed in phase 1–2; roadmap heading; runtime log) |
| XFER-103 | playstead's main-push CI was suppressed by historical squash markers until repository squash defaults used the PR title and body: the third project to reproduce XFER-024/035. | playstead STATE 2026-10-15 | adopted (`apply-repo-settings.sh` sets squash defaults at kickoff) |
| XFER-104 | muhtari's phase-1 `ci:` tail (arm the perf gate, promote wasm32, rehearsal filter, re-review findings) was still pending when phase 2 started, and phase 2 added two more todos. | muhtari todos @`ecbe7f52aa37` | adopted, strengthened (GSD-HANDOFF: the `ci:` tail PR is a numbered step between the phase-1 release and phase 2 discuss) |
| XFER-105 | Phase 1 split the core into OBJECT libraries at a cost of 0.31 % Ir per emulated cycle (under the 5 % bar), so the object under test is the object that ships on MSVC, wasm-ld and the nofp lane. | muhtari 02-01, 02-07 | adopted (ARCHITECTURE: OBJECT libraries per device; one Cachegrind check at the split) |

## Lessons learned here

Lesson SW-TEST-001 (2026-11-12, schwaystation@f41ffdb)
Symptom and reproduction: the x64 Windows path diagnostic failed five synthetic library/probe cases; its one-day run is [43329257561](https://github.com/szTheory/schwaystation/actions/runs/43329257561). The probe opened the marker but rejected CRLF bytes, and the library parser passed a CR-suffixed directory to `cd`.
Root cause / invariant: native Windows text output uses CRLF; POSIX `read -r` removes LF but keeps CR. The internal binary marker remains canonical LF, while public config accepts LF or CRLF by normalizing exactly one line-ending CR before strict key/value validation.
Fix and evidence: configure marker fixtures as UNIX LF, config fixtures as CRLF, and strip exactly one terminal CR in the shell parser. `cmake --preset ci`, `cmake --build build/ci --target schwaystation-test-library --parallel 4`, and the five selected compatibility CTests all exited 0 locally; The final targeted Windows run [43354167038](https://github.com/szTheory/schwaystation/actions/runs/43354167038) passed all five cases on013ecf9 after a separate shell-path expectation correction.
Applies when: a cross-platform test or shell parser consumes generated line-oriented text.
Does not establish: a complete final-source matrix pass, or a need for production path conversion.
Suggested check: keep byte-exact marker producers explicitly LF and exercise CRLF config input on every host.
Sources: [Windows diagnostic run](https://github.com/szTheory/schwaystation/actions/runs/43329257561).
Status: reproduced

Lesson SW-CI-002 (2026-11-26, Phase 16 release CI)
Symptom and reproduction: The exact-source Main CI run 45923003995 took 4,156 seconds wall time; BE32 took 4,103 seconds. The full Release run 45923155197 took 4,598 seconds, with BE32 at 4,110 seconds and build-and-test at 4,012 seconds. The metadata-only Main route completed in about one minute and skipped the heavy matrix.
Root cause / invariant: BE32 is the measured critical path. Splitting it can reduce elapsed time only if selector unions, test reports, fixture ownership and downstream artifacts remain complete; repeated setup can offset the gain. Billing cost is not inferred from job wall time.
Fix and evidence: Keep the full required lanes and track the measured candidate in TODO-052 until the exact hosted selector/JUnit/artifact/hash contract and a before/after speedup pass. The metadata route retains its cheap required checks. Main CI [45923003995](https://github.com/szTheory/schwaystation/actions/runs/45923003995) and Release [45923155197](https://github.com/szTheory/schwaystation/actions/runs/45923155197) passed.
Applies when: A serial test or platform lane dominates CI wall time and a proposed shard duplicates setup or produces artifacts consumed downstream.
Does not establish: That the shard is already safe, that runner time predicts billed cost, or that any required case can be removed.
Suggested check: Compare exact disjoint selectors with the registered inventory, validate full JUnit union and downstream artifact/hash use, then measure one comparable hosted changed head before keeping a split.
Sources: `.planning/milestones/v2.0-phases/16-patches-cheats-and-compatibility-evidence/16-LOCAL-EVIDENCE.md`; `.planning/milestones/v2.0-MILESTONE-AUDIT.md`.
Status: observed

Lesson SW-CI-003 (2026-12-15, Phase 22 ship)
Symptom and reproduction: `size.wasm` was stored as floor == ceiling. Run 49405040619 failed above 1013690; run 49414314577 failed BELOW 1049217 after the module got 2417 bytes smaller; run 49611551785 failed below 1046800 after another 92-byte decrease. `ir_per_frame` failed the same way at +37 instructions per frame on a metric of 1.6 million, while the perf job's same-run relative verdict was 0 basis points PASS. Each failure cost a full pipeline, and the correct value could only be learned from the run that failed.
Root cause / invariant: An exact bound on a measurement of the build is not a gate, it is a bookkeeping tax. The value changes whenever the binary changes, so every binary-changing commit pays two pipelines: push, fail, edit the bound, push again. The absolute bound also adds no detection value where a relative gate already exists.
Fix and evidence: `ir_per_frame.testcard` 1604000-1636000, `gpu_motion` 137000000-139800000, `size.wasm` 1036000-1057000, about one percent around the last hosted measurement, and `quality_controls.cmake` now rejects an exact pair on those three metrics. Verified: current values pass, +2 percent fails above the ceiling, a truncated 900000-byte module fails below the floor, and restoring an exact pair fails the policy test. `state.bytes` stays exact because it is the serialized contract, not a measurement of the build.
Applies when: A quality metric measures an artifact whose size or cost legitimately moves with every code change.
Does not establish: That bounds may be widened without producer evidence, or that a relative gate can replace an absolute ceiling where none exists.
Suggested check: Before adding an exact bound, ask whether the value can change without a regression. If it can, store a band and keep the measured value in the reasons log for the trend.
Sources: runs 49405040619, 49414314577, 49611551785.
Status: adopted

Lesson SW-CI-004 (2026-12-15, Phase 22 ship)
Symptom and reproduction: Three consecutive failures came from the same cause. (1) The OpenBIOS cache key contains `run_id` and `run_attempt`, and four consumer jobs exited 1 on a miss, so "Re-run failed jobs" could never work: the retry looked for an attempt-2 key that no job had written. (2) The fix added `restore-keys`, but the guard still required `cache-hit == 'true'`, and actions/cache sets that output only on an exact match, so a retry restored the cache and still died in six seconds. (3) The critical-path producer required its own job to read `in_progress`, but the jobs API can still report `queued` seconds after start, failing a fast retry.
Root cause / invariant: Attempt-scoped identity leakage. A step whose correctness depends on state scoped to one run attempt, on a live API status, or on a mutable ref, while the documented recovery path deliberately creates a new attempt under the same run id. Nine such sites exist in `ci.yml`. The author validates attempt 1 and treats the retry as a variant of it.
Fix and evidence: The four guard steps were deleted outright, because the following copy and the `cmake/OpenBIOS.cmake` digest check already reject a missing or wrong cache; the restore-keys fallback stays. The timing producer accepts `queued` as well as `in_progress`. Checkouts pin `github.sha` so a retry builds the run's commit rather than the mutable merge ref. The `edited` trigger was removed so a title edit no longer cancels the heavy matrix.
Applies when: Changing a workflow, or any step whose behaviour depends on run identity, caches, or live API state.
Does not establish: That `act` can validate any of this. `act --list` parses YAML; it cannot see action-output semantics or create a second attempt.
Suggested check: Audit the diff with `git diff origin/main...HEAD -- .github/workflows | grep -nE 'run_id|run_attempt|cache-hit|cache-matched-key|restore-keys|attempts/|concurrency|REHEARSAL_TAG'` and justify every line. Prefer removing the dependency over testing it, and never record a parser run as verification of a behavioural change.
Sources: runs 49622764637 (attempts 2 and 3), 49652291985 (attempt 2).
Status: adopted

Lesson SW-GSD-001 (2026-11-26, v2.0 milestone closeout)
Symptom and reproduction: `gsd_run query summary-extract` rejected Phase 15-10 because a plain YAML scalar contained `: `; the requirement audit also found phase-level IDs intentionally absent from interim plan summaries until aggregate verification. Quoting the scalar and recording explicit phase-closeout metadata made all 125 summaries parse and all 34 requirement IDs appear in the frontmatter union.
Root cause / invariant: Planning frontmatter is machine-read data. Grepping Markdown can miss parse errors and can confuse plan-local completion with later phase-level verification.
Fix and evidence: Run GSD's parser over every summary, compare the requirement union with the milestone traceability table, reconcile held requirements against the final phase verification, and refresh the affected verification fingerprint. The exact release CI already passed; no test suite was repeated for this metadata fix.
Applies when: Refreshing phase reports or auditing a completed milestone.
Does not establish: Product correctness by itself; every requirement still needs a passed phase verification and its required hosted evidence.
Suggested check: Use `gsd_run query summary-extract "$summary" --fields requirements_completed --pick requirements_completed --raw` for every summary, then check `verification.status` for each phase.
Sources: `.planning/milestones/v2.0-MILESTONE-AUDIT.md`; `.planning/milestones/v2.0-phases/15-guncon-and-justifier/15-VERIFICATION.md`.
Status: observed

Lesson SW-TEST-002 (2026-11-18, Phase 6 generated playlist hash)
Symptom and reproduction: exact-head CI run [44210060285](https://github.com/szTheory/schwaystation/actions/runs/44210060285) passed all build and test lanes but failed the final cross-platform hash comparison. Downloading and diffing the be32 and Windows arm64 hash artifacts isolated the only mismatch to `disc_boot_runner.m3u`.
Root cause / invariant: CMake `file(WRITE)` preserves platform-native newlines on Windows. A generated text fixture included in byte-for-byte cross-platform hashes must specify its newline style explicitly.
Fix and evidence: generate the playlist with `file(CONFIGURE ... NEWLINE_STYLE UNIX)`. The local generated hash now matches be32 exactly, and `runner.disc.api` passes. A code review found no issue; the fixed exact-head workflow rerun is pending.
Applies when: generated text fixtures are hashed, archived, or compared across operating systems.
Does not establish: a production media-path defect or a need to normalize arbitrary user-supplied playlist files.
Suggested check: when a cross-platform byte comparison fails, diff the exact artifact payloads first, then inspect fixture generation and newline bytes before rerunning the long matrix.
Sources: [exact-head CI run 44210060285](https://github.com/szTheory/schwaystation/actions/runs/44210060285); `.planning/phases/06-discs-and-fmv/06-45-REVIEW.md`.
Status: reproduced


Lesson SW-ORACLE-001 (2026-11-13, phase4 real GPU captures)
Symptom and reproduction: synthetic GPU tests encoded stale CLUT invalidation and half-pixel assumptions; the pinned programs contradicted them. The GP0 cache regression failed before the documented fix, then the original CLUT capture passed. Original triangle/quad/UV captures passed after the independently modeled raster correction atcf9f287.
Root cause / invariant: run each pinned real oracle at its first runnable subsystem caller; synthetic self-consistency is insufficient. Verify executable, image and inspected-source identity, including capture history when a release retains an older image. Distinguish guest completion/capture state from rendering errors before changing arithmetic.
Fix and evidence: `ctest --test-dir build/nightly -R '^gpu\.reference\.(quad|triangle|uv-interpolation)$' --no-tests=error --output-on-failure --parallel 3` exited0 with unchanged captured pixels. Independent throwaway static models reproduced the original differences exactly, then predicted the complete images without emulator reruns.
Applies when: planning hardware subsystems and diagnosing external conformance failures.
Does not establish: a general precision proof from one image, permission to alter goldens, or a need for another maintained diagnostic harness.
Suggested check: fetch/decode early; establish source-supported progress and fixed bounds; retain exact oracles and reuse static arithmetic only as bounded analysis.
Status: reproduced

Lesson SW-REVIEW-001 (2026-11-13, frozen review source)
Symptom and reproduction: the first stable review claimed missing BIOS state binding after reading phase-start bus.c. The frozen current blob already validates loaded-image identity; the corrected reviewer retracted that claim.
Root cause / invariant: a diff base identifies changes, but every behavior claim and dependency read must use the frozen review revision. Cite exact file/blob identities for retained findings.
Fix and evidence: corrected the same staged report, rejected the false finding without changing BIOS code, and proved the two retained defects through real callers before preparing fixes.
Suggested check: verify snapshot fingerprints once and resolve all claimed code/dependencies at that snapshot; do not add a repository gate or duplicate full review.

Lesson SW-LEGAL-001 (2026-11-13, phase4 upstream helper screening)
Symptom and reproduction: a temporary `ps1-tests/common/dma.hpp` was identified as copied from GPL-2 Avocado. It was deleted before integration; no bytes were retained or applied.
Root cause / invariant: a permissive repository licence does not clear every path in its tree. Copied expression remains excluded even when neighboring upstream tests and data are permissive.
Fix and evidence: needed DMA constants were re-derived from this project's contract and vetted hardware references; the file path is now explicitly excluded in `PROVENANCE.md`.
Applies when: admitting a file from an upstream hardware-test repository.
Does not establish: permission to fetch, inspect, retain or use the excluded file, or to reuse code from other emulators.
Suggested check: verify the exact file's provenance before retrieving or using it; record a known excluded path and do not revisit it.
Sources: `PROVENANCE.md` section 2; `.planning/preparation/PSX-GPU-AND-GTE.md`.
Status: reproduced

Lesson SW-ORACLE-002 (2026-11-16, Phase 6 MDEC image references)
Symptom and reproduction: the first decoder-progress probe reported 296/300 frame macroblocks and 162/240 movie macroblocks, and that progress was incorrectly described as incomplete source coverage. The bounded structural scanner later proved the pinned source spans contain all 1,800 frame blocks/300 macroblocks and all 1,440 movie first-frame blocks/240 macroblocks. All four guests consume the source but do not establish full output; frame output fails the existing image comparison and movie DMA1 remains stalled.
Root cause / invariant: decoder output progress is not compressed-source coverage. Independently count source units, produced/read units and guest completion; source completeness does not establish correct decoding or hardware fidelity.
Fix and evidence: retain source preflight as a cheap gating control, replace the false incomplete-asset explanation, and keep full frame/movie conformance outside the approved v1.0 claim until output can be supported. Do not accept partial display, treat a stall as a hardware match, or fabricate output to fill the gap.
Applies when: admitting compressed media or hardware image references with a bounded guest caller.
Does not establish: decoder conformance, validity of the PNG capture for another input, or permission to change the locked acceptance oracle.
Suggested check: add a cheap source-coverage preflight before expensive host/emulator runs, then compare source units against produced output and report those outcomes separately. Keep only acceptance tests supported by the approved product claim.
Sources: `.planning/phases/06-discs-and-fmv/06-13-REVIEW.md`; pinned source/release records in `pins.txt`.
Status: reproduced; original source-shortfall diagnosis corrected 2026-11-17

Lesson SW-ORACLE-003 (2026-11-16, Phase 6 MDEC color)
Symptom and reproduction: the first quick probe used qscale zero, quant entries of one and a flat scale table, unlike the SCPH-5501 `followup/06FMD.txt` setup (qscale one, quant entries of four, standard scale table). Its apparent color mismatches were invalid. A corrected short probe matched several 24-bit/15-bit points, but 24-bit neutral `Y=127` remained one step high and `Cr=-256, Cb=-64, Y=0` differed in 15-bit output (`0x2380` versus recorded `0x27A0`). Other points also differed.
Root cause / invariant: a hardware vector is only useful when command flags, qscale, quant table and IDCT scale match the recorded setup. Synthetic self-consistency does not establish hardware color rounding.
Fix and evidence: no arithmetic change was retained. Direct fractional 15-bit rounding matched one corrected hardware point but broke the existing synthetic color expectations, so it was reverted. The corrected color formula still passes `mdec.color`; hardware-only rounding remains unresolved. The complete frame/movie inputs have separate unresolved guest-output and DMA completion results, not source-coverage failures.
Applies when: reproducing fixed-input/output hardware logs with a short local probe.
Does not establish: a complete frame/movie reference, exact hardware IDCT behavior for arbitrary coefficients, or permission to replace the pinned image oracle.
Suggested check: copy every logged setting into the probe before comparing outputs; check setup and a small vector first. Verify source coverage before guests, then treat full-frame results as fidelity evidence only when guest progress and oracle bytes align.
Sources: `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md` section 4 [SCM.29][SCM.30].
Status: reproduced

Lesson SW-CI-001 (2026-11-19, Phase 7 hosted CI retry)
Symptom and reproduction: Main CI's first run on release commit `af64484f388eddf67c615673b98edd6ccb5dae4c`
timed out three macOS x64 tests after 871.79 seconds of CTest time. The Release workflow ran the same commit's
same macOS x64 suite successfully in 307.20 seconds; rerunning only the failed main path then passed in about
7m24, including hash equality and RetroArch. The full main and Release matrices also both ran on that commit.
Root cause / invariant: hosted runner throughput can vary sharply, and exact-SHA full workflows can duplicate
runner cost while overlapping. A slow attempt alone does not show a test regression or a wall-clock bottleneck.
Fix and evidence: compare the exact test inventory, same-SHA job results and attributable runner timings before
changing caps; retry only the failed path when matching evidence shows a runner anomaly. Keep required main and
release checks until a safe artifact-reuse design proves it preserves both. Main CI [44477155668](https://github.com/szTheory/schwaystation/actions/runs/44477155668)
and Release [44477155670](https://github.com/szTheory/schwaystation/actions/runs/44477155670) passed.
Applies when: a hosted suite has timeouts or CI and release workflows repeat an exact source revision.
Does not establish: that every timeout is infrastructure noise, that concurrent runs reduce elapsed wall time,
or that a matrix can be skipped without preserving its check and package guarantees.
Suggested check: before a long retry, confirm selector/inventory parity, compare same-SHA job outputs and timings,
then rerun only the attributable failed path; bind larger cross-workflow reuse research to the next workflow-editing plan.
Sources: `.planning/phases/07-faster-and-more-trustworthy-ci/07-DELIVERY-EVIDENCE.md`; `.planning/phases/07-faster-and-more-trustworthy-ci/07-CI-EFFICIENCY.md`.
Status: reproduced

## Imported lessons, fourth batch (2026-12-09, sibling survey during Phase 19)

A four-way read-only survey of the owner's sibling emulators (tendies64, gamecubicle, virtuasaturn, nesturbator,
gabbaboy, gamebloke, muhtari, lynxplosion, oddytwo) while Phase 19 chased retail library waits. The `schway`,
`schway-archive` and `schway-proto2` paths are the owner's Schway *language* project, not PS1 predecessors; no PS1
emulator history exists at those paths. These are hypotheses until reproduced here, per the protocol.

| ID | Lesson | Source | Local disposition |
|---|---|---|---|
| XFER-106 | Every guest-polled ready/busy bit needs a scheduled, guest-time-driven path back to ready, and the exact clearing event must be documented; a bit set without a scheduled clear deadlocks a polling library. | tendies64 (DPC bits 5/6 clear at SyncFull), gamecubicle (TSTART never busy) | observed — check every GPUSTAT ready bit (26/27/28) and every CD status bit against a named clearing event |
| XFER-107 | Compute status, beam and scanline registers closed-form from the current guest tick on read; a latch updated only on coarse events yields a value a poll never accepts. | gamecubicle (DPV/DPH), tendies64 (VI CURRENT) | observed — our GPUSTAT bit 31 is computed on read; verify against the retail field-bit wait |
| XFER-108 | Drive device state from absolute guest ticks in one `(tick, sequence)` order, and let idle guest time advance so a CPU spin still forces device events through. | tendies64 (`advance_time_bound`, inclusive-idle-advance) | observed — relevant to the 2-sector CD retry and timeout loops |
| XFER-109 | Make interrupts level-triggered and derived from device state at the delivery point; queue only truly latched requests. An edge-only model can drop a still-asserted line and produce a permanent wait. | gamecubicle (VI/SI lines recomputed each fetch) | observed — our `irq_stamp` is edge-armed with an RFE re-arm; audit the still-asserted-after-RFE and no-ack cases |
| XFER-110 | VSync/field timing should be exact integer rational arithmetic with carried remainder and ceil rounding, and the frame snapshot taken at field end; rounding drift strands waits. | tendies64 (VI phase carry), gamecubicle (field-rate `_Static_assert`) | observed — check our beam clock rounding against VBlank/HBlank deadlines |
| XFER-111 | Model FIFO/pipeline pacing as separate scheduled fetch/effect/completion events and derive busy bits from queue occupancy; one `busy` boolean produces wrong backpressure. | tendies64 (DPC fetch/effect/SyncFull one tick apart) | observed — GPU DMA/command pacing and CD response queue |
| XFER-112 | Use two-phase reserve/commit event scheduling with capacity and sequence checks before any mutation, so an event either fully exists or does not and replay order is stable. | tendies64 (`t64_schedule_reserve`/`commit`) | observed — applies to the scheduler and save-state reproducibility |
| XFER-113 | Treat sector requests as tickets carrying media id, mount generation, request id, LBA and count; refuse stale-generation or wrong-id supplies, and invalidate in-flight work on reset/reload/eject. | virtuasaturn (media contract, `src/core.c`, `tests/media_contract.c`) | observed — relevant to CD read-retry and disc swap |
| XFER-114 | A terminal-wait or wake predicate must include events that are pending *now or able to occur later this frame*; a predicate that only checks currently-pending bits deadlocks before the future event fires. | virtuasaturn (wiki v1.5, `terminal_waiting`) | observed — audit our stop-reason/budget logic for spins on future CD/GPU events |
| XFER-115 | Document every "never busy" / forced-ready / latched register shortcut as an explicit deviation, and drive each with a test built from retail-like polling code. | gamecubicle (`si-deviations.md`), tendies64 (DPC reconciliation) | observed — start a deviations ledger for GPU/CD status bits |
| XFER-116 | Test status/timing with split-invariance across call budgets, oracle-first literals derived independently, and mutation campaigns where a timeout never counts as a detection. | gamecubicle (qualification), tendies64 (outcome classification) | observed — a hang must fail, never satisfy a spin control |
| XFER-117 | Save states are a versioned, sectioned wire contract with one walker shared by digest and serialization; observer/output cursors stay outside the canonical digest. | gabbaboy, tendies64, virtuasaturn | observed — check our state walker and digest equivalence |
| XFER-118 | Test fixtures should be synthetic, generated at build time, and independently authored byte/address/tick; "repeatability is not accuracy" and a self-derived oracle blesses a wrong model. | oddytwo, gabbaboy, lynxplosion | observed — already the project rule; reinforces retail-acceptance oracles |
| XFER-119 | CI can mechanically enforce integer-only with GCC `-mgeneral-regs-only` and exact test-inventory files that fail configure on any difference in either direction. | muhtari (`docs/testing.md`, `cmake/MuhtariTests.cmake`) | observed — compare with our quality gates |
| XFER-120 | The libretro adapter is a thin client with disciplined lifecycle: reset all statics in `retro_deinit`, copy content before the frontend buffer expires, poll input once per run, and size serialize from the core's own state. | nesturbator (`libretro/libretro.c`) | observed — audit our adapter |
| XFER-121 | Input should be timestamped guest-cycle events, with host time only in the host layer, and held buttons released after a state load. | gabbaboy (`player_input_rebase`) | observed — relevant to pad polling and replay |
| XFER-122 | Release provenance is not "git rev": hash the sorted working-tree inputs including untracked files, and keep version strings synced across header, README and `.info`. | oddytwo (qualification), nesturbator (release-please) | observed — check our release evidence |

## Imported lessons, fifth batch (2026-12-09, owner-supplied cross-project advice)

The owner passed a read-only meta-analysis of about 20 sibling emulator projects, with project-specific notes.
Four read-only agents checked each material claim against this repository's code, docs and git history. The items
below are the verified takeaways, not a transcript of the advice. Anything not reproduced here stays a hypothesis.

| ID | Lesson | Verified here | Local disposition |
|---|---|---|---|
| XFER-123 | End every milestone with something a human can see and hear; a real unmodified program in a real host beats authored fixtures for finding seam bugs. | confirmed as this project's gap: v1.0 (195 plans) and v2.0 (125 plans) shipped before a retail title ran; Phase 19 is the first acceptance that requires it. | adopt — keep the four-predicate retail session as the milestone gate; do not let a later milestone close on fixtures alone |
| XFER-124 | A test written by the same author as the model can share its misreading; external oracles at bus/DMA/interrupt/device seams are the antidote. | partly — external oracles exist (SingleStepTests r3000, ps1-tests GTE/GPU/SPU/CD/MDEC); 58 test files include `src/internal.h`, and `tests/core/test_core.c` compares against the implementation's own `schway__testcard_pixel()`. | adopt at seams — keep external oracles; a seed: give the test card an independent literal oracle |
| XFER-125 | Give diagnosis its own sanctioned, owner-local, uncommitted lane, then prove the fix with a rights-clean twin. | partly — temporary plan-local routes exist (`scripts/library.sh --phase19-local-diagnostic`, bounded aggregate traces); no persistent documented lane. The 2026-12-09 read-only debugger work is the model that produced five real fixes. | adopt — document the lane and its boundary in `docs/testing.md`; keep commercial bytes local |
| XFER-126 | Watch process runaway: huge STATE files, planning-heavy history, many plans per phase, one-shot rules that force a new plan per harness fault. | confirmed — STATE.md 5,365 lines with no short status page; 137/170 commits (80.6%) touch `.planning`/`docs`; Phase 19 has 42 plans; plans 19-31..19-38 are harness/observer repairs; `tests/retroarch/` is 1,958 lines against a ~300-line target. | adopt — add a short current-state page; fix harness faults inside the step instead of adding prerequisite plans; record the host-test line budget as a seed |
| XFER-127 | Verification fingerprints sometimes include planning files, so every doc edit forces a re-verify. | refuted here — `scripts/classify-changes.sh` treats `.planning/*` as metadata and `tests/fixtures/media_generator.py` excludes it from the source fingerprint. | no change |
| XFER-128 | A released reference-emulator binary is safe, high-value triage when the source is banned. | confirmed permitted by our own rules — `AGENTS.md`/`CLAUDE.md` rule 1 and `DEC.57`: reference emulators run only as released binaries; no source is opened. | adopt — allowed as local triage only, never as an oracle for a claim |
| XFER-129 | Every fault record should carry first-fault PC, opcode and stage; keep the last N events. | partly — `schway_fault` has kind/device/width/frame/ticks/line/dot/pc/opcode/addr/note but no `stage`; bus faults pass `opcode=0`. | adopt — a seed: add `stage` and real opcodes at bus/COP0 fault sites |
| XFER-130 | A host-interface fit document can be stale; re-read the header before trusting it. | confirmed in our own docs — `docs/embedding.md` claimed API version 10 while the header is 11 (fixed in this session); libfuturo itself has zero references in this repository, and the native API is pull-based v11. | adopt the doc fix; no libfuturo adapter work now (no grounded requirement) |
| XFER-131 | A one-command per-title stop-point harness pays back across fixes. | confirmed absent — `--probe` is metadata-only and per-title runs were plan-local controllers; Plan 19-06 explicitly forbids a permanent retail harness for a one-off. | defer — build a bounded, task-owned per-title report only when a later phase needs it twice |
| XFER-132 | Push and merge; prune stale branches and build directories. | confirmed — the phase branch is 118 commits ahead of `origin/main` with no upstream; many local branches track deleted remotes. | adopt — push the phase branch at ship, prune stale branches, keep `build/` task-owned and removed |

What this batch does not establish: that any sibling's architecture or code applies here (nothing was opened or
copied), that libfuturo is a required target, or that the measured CI time can be cut without dropping required
jobs. The advice's own numbers about sibling projects were not re-checked and are not recorded as facts.
