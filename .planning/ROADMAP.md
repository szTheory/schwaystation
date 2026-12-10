# Roadmap: schwaystation

## Milestones

- ✅ **v1.0 — PlayStation games play with sound in RetroArch** — Phases 1–6; shipped 2026-11-18. [Archived roadmap](milestones/v1.0-ROADMAP.md) · [requirements](milestones/v1.0-REQUIREMENTS.md) · [audit](milestones/v1.0-MILESTONE-AUDIT.md)
- ✅ **v2.0 — The whole library** — Phases 7–16; shipped 2026-11-26 as package v0.16.0. [Archived roadmap](milestones/v2.0-ROADMAP.md) · [requirements](milestones/v2.0-REQUIREMENTS.md) · [audit](milestones/v2.0-MILESTONE-AUDIT.md)

- 🚧 **v3.0 — Prove a game plays** — Phases 17–19; execution is authorized through milestone closeout.

## v3.0 — Prove a game plays

Prove one complete input-driven game session through the existing library, runner and libretro core. Mandatory
SEED-007 opens the milestone. An owned homebrew disc then proves the integrated boot, disc, input, picture and
sound path in hosted RetroArch with deterministic runner parity. Finally, one owner-selected retail title proves
the same playable threshold in a local RetroArch session. Each requirement belongs to exactly one phase.

This roadmap originally authorized no phase execution: milestone planning ended at roadmap review. On
2026-11-27, the owner separately authorized Phase 17 execution after its plans passed independent review. On
2026-11-29, after Phase 17 verification left only TUNE-10 open, the owner authorized an evidence-led timing-gap
follow-up, then Phase 17 ship and release, Phases 18–19 through their releases, and v3.0 audit, completion and
cleanup. This supersedes the prior stop-before-ship boundary. The rolling
[product roadmap](PRODUCT-ROADMAP.md) and later milestones remain separate. No physical-console capture is
available or required. A one-title pass does not establish broad compatibility or remove experimental status.

## Phases

- [x] **Phase 17: A measured and trustworthy playability baseline** - Mandatory SEED-007 tune-up grounds CI, quality and user guidance in current evidence; goal-backward verification passed 22/22, TUNE-10 closed on a measured 2,485-second route, and release v0.17.0 completed. (released 2026-11-30)
- [x] **Phase 18: An owned game plays in RetroArch CI** - One generated homebrew disc boots, responds to input, moves and sounds, with deterministic runner parity. (completed 2026-12-04)
- [x] **Phase 19: One retail game plays locally** - One owner-selected title reaches gameplay in local RetroArch and receives only the compatibility predicates actually measured.

## Phase Details

### Phase 17: A measured and trustworthy playability baseline

**Goal**: Players and maintainers can rely on current installation guidance, scoped compatibility claims and measured performance and CI limits before playability work begins.
**Depends on**: Phase 16 (shipped); first phase of v3.0, mandatory SEED-007
**Requirements**: TUNE-07, TUNE-08, TUNE-09, TUNE-10, TUNE-11
**Success Criteria** (what must be TRUE):
  1. A maintainer can inspect a linked comparison of up to the latest 40 CI runs that identifies matching workflow, matrix and workload fingerprints, critical path, duplicate work, flaky checks and core use; unmatched runs carry no speedup claim.
  2. A maintainer can trace each changed timeout to twice the slowest comparable run and its slowest matching job, and each flaky-check change to a fixed cause or a named stronger replacement signal.
  3. A user can identify one verified improvement to the weakest dimension in the linked 1–5 review of performance, CI/CD, ease of use, architecture, documentation, upgrade path and compatibility breadth.
  4. Published quality bounds match remeasured existing producers, and low-power guidance distinguishes measured results from device assumptions without guessed budget changes.
  5. A user can follow current install, hardware and maintainer guidance; the linked audit covers repository settings, Dependabot, runner images and tool pins, with refreshed roadmap/prompt coverage and exported lessons, and retains unrelated pins and caches unless evidence supports a change.
**Plans**: 22/22 plans complete and summarized across 20 waves. The earlier verification left TUNE-10 open after the monolithic control exceeded the unchanged ceiling and the three-lane result fell below its floor. Plan 17-22 measured the exact matched broad/media route at 2,485 seconds, inside the unchanged 2,249–3,293 interval and 1,685 seconds below control; all 23 required jobs and preserved-input checks passed. Fresh goal-backward verification passed 22/22 truths and closed TUNE-10. Phase 17 PR #50 and release PR #51 merged; release v0.17.0 was published and both the release workflow and post-merge CI passed. Phase 17 is released, so Phase 18 may proceed.
Plans:
- [x] 17-21-PLAN.md — Wave 19: prepare and independently review broad/media ownership and full-route controls within existing budgets
- [x] 17-22-PLAN.md — Wave 20: measure the exact two-lane PR route; select only an eligible result or restore the monolith without changing bounds
- [x] 17-14-PLAN.md — Wave 12: prove current graph equivalence and valid three-suite merge through the unchanged checker; measure only actual headroom
- [x] 17-15-PLAN.md — Wave 13: integrate the complete broad/audio/movie BE32 candidate and timing DAG within recorded headroom
- [x] 17-16-PLAN.md — Wave 14: measure the reviewed candidate through its full release-input PR route and reconcile the exact result
- [x] 17-17-PLAN.md — Wave 15: run the same-source, same-image monolithic control; record the XA media mismatch and keep the topology gap open
- [x] 17-18-PLAN.md — Wave 16: deterministically normalize generated XA padding/EDC and review the existing regression
- [x] 17-19-PLAN.md — Wave 17: measure a fresh monolithic control and preserve its original input/tool evidence
- [x] 17-20-PLAN.md — Wave 18: compare the reviewed split against that control and reconcile only supported outcomes; restore monolithic topology when the candidate falls below the unchanged floor

**Wave 1**
- [x] 17-01-PLAN.md — Establish the existing CMake/inventory path and audit installation guidance

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 17-02-PLAN.md — Compare bounded CI runs and reliability evidence
- [x] 17-03-PLAN.md — Remeasure quality producers and retain only supported bounds
- [x] 17-04-PLAN.md — Audit repository policy, runners, tools and update settings

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 17-05-PLAN.md — Re-evaluate the BE32 shard candidate with its full preservation contract

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 17-06-PLAN.md — Score all seven dimensions and select one bounded improvement

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 17-07-PLAN.md — Implement and verify only the evidence-selected improvement

**Wave 6** *(blocked on Wave 5 completion)*
- [x] 17-08-PLAN.md — Refresh only guidance whose drift is reproduced

**Wave 7** *(blocked on Wave 6 completion)*
- [x] 17-09-PLAN.md — Refresh roadmap/lessons and reconcile phase evidence

**Wave 8** *(gap closure after Wave 7 and fresh verification)*
- [x] 17-10-PLAN.md — Expose exact WASI bytes and start the reviewed draft-PR measurement

**Wave 9** *(blocked on Wave 8's supported producer)*
- [x] 17-11-PLAN.md — Reconcile exact measurements and apply only supported tightening ratchets

**Wave 10** *(gap closure after Wave 9 and fresh verification)*
- [x] 17-12-PLAN.md — Repeat the existing PR timing measurement on the current fingerprint

**Wave 11** *(gap closure after Plan 17-12 and fresh verification)*
- [x] 17-13-PLAN.md — Reconcile the next complete PR timing attempt and preserve the exact outcome

### Phase 18: An owned game plays in RetroArch CI

**Goal**: A player can boot an owned homebrew disc through OpenBIOS in RetroArch, change gameplay with a controller and receive moving video and audible sound, reproducibly matching the runner.
**Depends on**: Phase 17
**Requirements**: PLAY-01, PLAY-02
**Success Criteria** (what must be TRUE):
  1. The hosted RetroArch job loads the generated, self-authored bootable disc through the normal OpenBIOS handoff and disc-access path and reaches interactive homebrew gameplay in one bounded session.
  2. Scripted controller input changes gameplay during that session, the picture changes over time and audible output is present; a boot screen or separate subsystem checks cannot satisfy the integrated result.
  3. Repeating the same guest and input sequence produces the same named video and audio results, and the RetroArch results agree with the runner's reference for that guest and those inputs.
**Plans**: 9/9 plans complete across 9 waves. Exact-head PR CI and Nightly passed on code head `e1f561c0`; the pinned RetroArch job proved two normal-disc game sessions, controller-driven change, moving video, nonzero audio, exact repeated A/V, and selected-frame/runner parity. Goal-backward verification passed 26/26 truths. Phase 19 remains gated on Phase 18 ship and release.
Plans:
**Wave 1**
- [x] 18-01-PLAN.md — Establish the CMake/inventory tracer and preserve the counted host oracle

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 18-02-PLAN.md — Build the dedicated playable guest/disc and canonical runner references

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 18-09-PLAN.md — Make pinned fixture-media tools use the same x86_64 transform on every CI host

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 18-03-PLAN.md — Reproduce existing media locally and verify the frozen historical byte contract

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 18-04-PLAN.md — Replace binary handoffs with permitted build-storage and exact-run firmware flow

**Wave 6** *(blocked on Wave 5 completion)*
- [x] 18-05-PLAN.md — Prove actual pinned-app audio capture and clean finalization early

**Wave 7** *(blocked on Wave 6 completion)*
- [x] 18-06-PLAN.md — Derive canonical BSV events and measure disc startup/frame/sample alignment

**Wave 8** *(blocked on Wave 7 completion)*
- [x] 18-07-PLAN.md — Require complete repeated game sessions and exact runner video/audio parity

**Wave 9** *(blocked on Wave 8 completion)*
- [x] 18-08-PLAN.md — Review source before final local/hosted checks and record measured playability

### Phase 19: One retail game plays locally

**Goal**: A player can reach input-driven gameplay with visible motion and audible sound in one owner-selected retail title through local RetroArch, while public compatibility reporting states only the measured result.
**Depends on**: Phase 18
**Requirements**: RETAIL-01, COMPAT-04
**Success Criteria** (what must be TRUE):
  1. One owner-selected retail title loads through RetroArch's normal content path on the owner's machine using the owner's BIOS and disc and reaches interactive gameplay; input changes gameplay, the picture changes over time and audible output is present in that session.
  2. The retained result contains only the title identity, predicate results and date permitted by ASSET_POLICY.md, scoped to the exact profile and media measured; commercial bytes, captures and private file names and paths stay local and never enter CI, the repository or releases.
  3. Compatibility reporting leaves every untested title or combination unknown and keeps libretro experimental until every required-capability row passes, regardless of the one-title result.
**Plans**: Plan 19-37 completed its media-free retirement observer after an earlier aborted scratch attempt; its summary preserves both histories. The exact producer root and recorded digest were independently checked. Plan 19-38 owns independent source/controller review, offline preflight, and the single PAL observation. Plan 19-43 follows only when new evidence justifies a local acceptance attempt; Plan 19-07 remains unready until P43 completes with all four same-session gameplay predicates, cleanup, and exact-scope reporting passed. The v3.0 milestone audit records seven of nine requirements satisfied. Plans 19-28 through 19-30 established the SetLoc CPU IRQ/RFE handoff, a real I_STAT clear before RFE, and no post-RFE CD-ROM access through the cap; they did not establish a source defect. Plan 19-31 failed closed before runner launch or media-byte access. Plan 19-32 returned `uncomparable_window`; Plan 19-33 supplied the fixed handoff/window gates. Plan 19-34 returned `record_invalid` without a vector. Plan 19-35 corrected the bounded output parser and observer controls; its one PAL run exited 0, was reaped in 15,245 ms, and returned `uncomparable_window`, with no activity vector. Its raw streams were discarded and scratch removed. During later recovery from a stale Plan 19-33 checkpoint, one out-of-plan P34 invocation returned a valid window/activity vector; it is recorded in STATE.md and 19-34-VALIDATION.md, does not count toward Plan 19-34 completion, and does not reconstruct Plan 19-35's missing gates. Plan 19-36's plan-bound PAL run produced the complete ReadTOC/SetLoc/IRQ/I_STAT/RFE/generation handoff and final-frame vector; a second out-of-plan recovery observation produced the same vector and is disclosed in 19-36-VALIDATION.md. Neither run established gameplay or a defect. RETAIL-01 remains incomplete, COMPAT-04 unknown, Plan 19-06 halted, and Plan 19-07 gated. Phase 19 and v3.0 remain open until same-session retail gameplay and measured compatibility criteria pass.
Phase 19 completed on 2026-12-10: Point Blank 3 (Europe) reached interactive gameplay in one bounded private
RetroArch session with gameplay, input-driven change, picture motion and audible game audio all measured, and one
exact-scope compatibility row (PAL, CHD) is recorded while every other combination stays unknown. The review, its
fixes, the local and nightly suites and the exact producer bounds are recorded in `19-REVIEW.md`,
`19-VERIFICATION.md` and `19-CI-EFFICIENCY.md`.
- [x] 19-44-PLAN.md

**Wave 1**
- [x] 19-01-PLAN.md — Establish the existing CMake/inventory path and audit installation guidance
- [x] 19-21-PLAN.md — Trace the ReadTOC completion response through BIOS interrupt return

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 19-02-PLAN.md — Repair the reproduced DEV0 boot fault and apply the measured empty-read rule to DEV1
- [x] 19-03-PLAN.md — Explain black output on the normal local content path without guest-data traces
- [x] 19-04-PLAN.md — Establish exact-tree duplicate-work proof for Main CI routing

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 19-05-PLAN.md — Integrate the exact-tree Main fast path and fold TODO-001 with its workflow edit
- [x] 19-08-PLAN.md — Keep public compatibility reporting scoped to measured evidence
- [x] 19-11-PLAN.md — Bound mixed-mode ISO metadata to the validated TOC and data track

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 19-09-PLAN.md — Score the seven project-quality dimensions and select one bounded improvement
- [x] 19-12-PLAN.md — Accept one final DOS EOF marker in SYSTEM.CNF metadata

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 19-10-PLAN.md — Cover authored reset-ROM DEV0 continuation and BEV exception behavior
- [x] 19-13-PLAN.md — Implement CD-ROM ReadTOC for the Sony BIOS boot handoff
- [x] 19-25-PLAN.md — Identify the first accepted command after the acknowledged SetLoc response

**Wave 6** *(blocked on Wave 5 completion)*
- [x] 19-14-PLAN.md — Add a bounded BIOS-disc trace for local boot diagnosis
- [x] 19-26-PLAN.md — Confirm exact ReadTOC/SetLoc FIFO gates and the post-SetLoc command-write boundary

**Wave 7** *(blocked on Wave 6 completion)*
- [x] 19-15-PLAN.md — Check ReadTOC through an authored normal-boot guest path with a positive path and stage-2 negative control
- [x] 19-27-PLAN.md — Classify the selected SetLoc status Error bit at the post-SetLoc no-write boundary

**Wave 8** *(blocked on Wave 7 completion)*
- [x] 19-16-PLAN.md — Probe bounded BIOS-disc boot progress using run-local yes/no predicates
- [x] 19-28-PLAN.md — Attempt the SetLoc CPU IRQ probe; the temporary disc link lacked .chd
- [x] 19-17-PLAN.md — Correlate GetID response and ACK stages using FIFO-aligned predicates

**Wave 9** *(blocked on Wave 8 completion)*
- [x] 19-29-PLAN.md — Correct and synthetically verify CHD routing; confirm SetLoc CPU IRQ/RFE with no later command
- [x] 19-18-PLAN.md — Measure GetID result-FIFO reads and completion-payload drain

**Wave 10** *(blocked on Wave 9 completion)*
- [x] 19-30-PLAN.md — Measure post-entry I_STAT clear and same-tag IRQ re-entry once
- [x] 19-19-PLAN.md — Correlate GetID completion with BIOS CPU interrupt return and the next CD-ROM command

**Wave 11** *(blocked on Wave 10 completion)*
- [x] 19-31-PLAN.md — Observe aggregate CPU, DMA, control-flow and non-CD I/O after RFE; safe preflight failure recorded
- [x] 19-32-PLAN.md — One source-pinned, bounded PAL observation after RFE, gated by reviewed preflight
- [x] 19-20-PLAN.md — Identify the first post-return CD-ROM command with a short bounded run

**Wave 12** *(blocked on Wave 11 completion)*
- [x] 19-33-PLAN.md — Report fixed post-RFE handoff and frame-window gates

**Wave 13** *(blocked on Wave 12 completion)*
- [x] 19-22-PLAN.md — Bounded ReadTOC mask/ACK attempt; controller missed the CMake message stream, no predicates retained
- [x] 19-34-PLAN.md — One reviewed post-RFE activity observation; strict output was rejected safely, with no retry

**Wave 14** *(blocked on Wave 13 completion)*
- [x] 19-23-PLAN.md — Correct output routing and pre-entry I_STAT ACK attribution
- [x] 19-35-PLAN.md — Correct bounded output classification; one PAL run returned uncomparable_window with no vector

**Wave 15** *(blocked on Wave 14 completion)*
- [x] 19-24-PLAN.md — Trace the post-ReadTOC SetLoc/ReadN handoff and first sector result
- [x] 19-36-PLAN.md — Report fixed handoff/window gates for one reviewed PAL rerun; no historical reconstruction

**Wave 16** *(blocked on Wave 15 completion)*
- [x] 19-37-PLAN.md — Seal the media-free retirement observer; no retail acceptance claim
- [x] 19-06-PLAN.md

**Wave 17** *(blocked on Wave 16 completion)*
- [x] 19-38-PLAN.md — Independently review, preflight and measure post-RFE retirement once

**Wave 18** *(blocked on Wave 17 completion)*
- [x] 19-43-PLAN.md — Attempt local acceptance only when new evidence justifies it

**Wave 19** *(blocked on Wave 18 completion and same-session gameplay acceptance)*
- [ ] 19-07-PLAN.md — Review and verify only after all four retail gameplay predicates pass

**Cross-cutting constraints:** <!-- gsd:generated -->
- Retail gameplay remains failed, compatibility remains unknown, and the halted acceptance and dependent plan stay gated.


## Execution Constraints

- Plan 1 of each phase establishes its CMake skeleton and per-directory test inventories. Split work that would
  exceed 30 minutes into smaller plans; use parallel waves only where inventories and headers are disjoint.
  Detailed plan counts and tasks are deferred to the authorized phase-planning step.
- Every behavior change has a gating check in `cmake --workflow --preset ci`. Review code before final
  verification, retain all required cases/platforms and use the cheapest relevant preflight before long runs.
- Reuse the existing RetroArch path and fixture tools. Keep real-host test logic under `tests/retroarch/` and
  review it for duplication, cohesion and maintainability; do not impose a fixed line ceiling without evidence
  that its threshold prevents a recurring fault. Phase 17's
  repository-check ceiling was 4,694 lines and ratcheted at ship; Phase 18 currently declares
  its measured 4,714-line ceiling in REQUIREMENTS.md for the exact-name JUnit skip allowance and Plan 05
  timing-fingerprint controls. Later phases
  declare an absolute ceiling there before Plan 1 if they need a repository-check change.
- Owned fixtures remain self-authored source with generated bytes handled under ASSET_POLICY.md, including its
  size, build-storage and distribution limits. CI uses OpenBIOS and never depends on an owner's BIOS or disc.
- The retail session is local only. Retained identity facts are limited to the allowed serial, public rcheevos
  MD5, public Redump track SHA-1 and DAT title, plus measured predicates and date. Do not retain commercial
  screenshots, recordings, saves, RAM, traces or TTY output, or hashes of unlisted files. No console capture is
  planned. Ask for owner-machine action only when it is actually required under the standing automation policy.
- Repair reproducible faults needed for these proofs with gating regressions. Broader accuracy campaigns,
  states/movies, browser UI, tools, ports/JIT and enhancements remain outside this milestone. One retail title
  result does not complete the required-capability matrix.
- Once execution is separately authorized, ship and release each phase before advancing under AGENTS.md and
  AUTONOMOUS.md. Published release checks belong to ship, not phase success criteria. Stop at the authorized
  milestone boundary; this roadmap does not start a later milestone.

## Progress

**Execution order:** Phase 17 → Phase 18 → Phase 19. The owner authorized Phase 17 through v3.0 audit, completion and cleanup on 2026-11-29; each phase ships before the next begins.

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 17. A measured and trustworthy playability baseline | 22/22 | Complete    | 2026-11-30 |
| 18. An owned game plays in RetroArch CI | 9/9 | Complete    | 2026-12-04 |
| 19. One retail game plays locally | 39/40 | In Progress | - |

**Coverage:** All 9 approved v3.0 requirements map to exactly one phase; no orphaned or duplicate assignments.

## Shipped phases

<details>
<summary>✅ v1.0 — Phases 1–6 (shipped 2026-11-18)</summary>

- [x] Phase 1: A test frame in RetroArch — 15 plans
- [x] Phase 2: The CPU matches the public vectors — 27 plans
- [x] Phase 3: The GTE matches the hardware cases; DMA and timers — 26 plans
- [x] Phase 4: Games play in RetroArch — 58 plans
- [x] Phase 5: The sound matches the console — 24 plans
- [x] Phase 6: Discs and FMV — 45 plans

</details>

<details>
<summary>✅ v2.0 — The whole library, Phases 7–16 (shipped 2026-11-26)</summary>

- [x] Phase 7: Faster and more trustworthy CI — 10 plans; 2026-11-19
- [x] Phase 8: Per-game card saves — 10 plans; 2026-11-19
- [x] Phase 9: CHD disc images — 15 plans; 2026-11-20
- [x] Phase 10: PBP disc images — 13 plans; 2026-11-22
- [x] Phase 11: ECM and CloneCD images — 15 plans; 2026-11-22
- [x] Phase 12: SBI and LibCrypt — 7 plans; 2026-11-23
- [x] Phase 13: Regions, console revisions and playback — 9 plans; 2026-11-23
- [x] Phase 14: Multitap and special controllers — 16 plans; 2026-11-24
- [x] Phase 15: GunCon and Justifier — 12 plans; 2026-11-25
- [x] Phase 16: Patches, cheats and compatibility evidence — 18 plans; 2026-11-26

</details>
