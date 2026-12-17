# Autonomous runs for milestone v3.0 — Prove a game plays

The owner authorized autonomous work through milestone v2.0, starting at Phase 7, with each phase shipped before
the next and the milestone audit, completion and cleanup at the end (AGENTS.md rule 9). This file holds the
standing guidance for the steps that need the most judgement. Every discuss and verify step reads it, autonomous
or not, and follows it without asking.

## Discuss steps: fan out, synthesize, follow

For every decision point, fan out subagents (for context-window efficiency) and keep fanning out to diminishing
returns, then synthesize one coherent set of one-shot recommendations that fit the project goals, and follow
it. Do not ask the owner a routine question.

The owner explicitly authorizes auto-following the best-supported recommendations in autonomous discuss,
including accepting the recommended answers in smart-discuss batches without a separate confirmation. Pause
only when an unresolved choice materially changes scope, authority, risk, cost or a phase/milestone boundary,
or when owner-only information is required. This is not general risk acceptance; explain the concrete choice
before asking.

- Consider each decision point through every relevant stakeholder and technical-role lens: security, product,
  software architecture, devops and CI, plus the domain's own specialties (CPU and bus design, DSP and audio,
  3D and 2D graphics, distributed systems, C and the build toolchain). Add design lenses (conventions,
  principle of least surprise, patterns and anti-patterns) only for a phase that has a user interface.
- For each lens record pros, cons, tradeoffs, examples, patterns, anti-patterns, footguns and lessons learned.
- Prefer reputable primary sources (hardware documents, the preparation index in
  `.planning/preparation/README.md`, upstream test suites). Look at other emulators and ecosystems for ideas
  only, within rule 1: never open the emulators that rule names.
- Run an adversarial pass over the synthesized set before following it.
- Re-read `.planning/LESSONS.md`, and do not reopen a choice in `.planning/preparation/DECISIONS.md` without new
  evidence.
- Dependency taste: another copy and paste beats another dependency. A needed dependency is fine, but the tree
  stays small and flat (secure, and no stray abstractions). A permissive seed with its notice is preferred.

## Verify steps: automate, shift left, hand off nothing by default

The goal is zero human verification. This is settled (rule 6); do not re-propose it or loop back to it.

Launch automated apps and tests in the background under the standing preference in `AGENTS.md`.
Headless CLI and hosted checks already avoid desktop activation. Apply this to local RetroArch
checks as well; diagnose background failures before considering any foreground check.

- Automate integration, end-to-end, smoke and seam checks, shifted left. A check goes into CI only when it
  catches a recurring regression (rule 6); a check with no recurring value is run once by the agent and recorded
  as a command and an exit status. Throwaway verification is fine.
- Take automation as far as it gives useful feedback and no further; do not build what nothing will read.
- Hand the owner only what is identity-bound or needs their own hardware, and say why.
- Record what was automated in the phase's verification report so no later step revisits it.

## CI, ship and release steps: look for cheap speed-ups

The owner reaffirmed on 2026-12-01 that this is standing practice across CI and release runs, even when an individual plan does not repeat it.

For every CI run, inspect it while it is in progress and again after it finishes. For every ship or release step,
inspect the required CI and release-pipeline runs as part of the same work. Look for evidence-backed wins in
critical-path time, iteration speed and Actions cost: remove duplicate work, parallelize independent jobs, skip a
job only when the changed files cannot affect it, trim matrix legs only when required platform coverage remains,
and tune timeouts from measured runs. Never trade away check quality, required cases or coverage. Apply a safe
fix within the current step; record larger work as one todo tied to the phase that first needs it (rule 7).

### Measured CI profile, 2026-12-14

Re-measure before acting; these are the numbers the current bounds were set from. Sources: runs 49240420552,
49366385522 and 49365940624 (successful), and 49405040619 (failed on build, not timing).

- The critical path is `changes → openbios → be32 → hash-equality → ci-required`, about 50 minutes, and `be32`
  is 100 percent of it in all three successful runs. Every other job has 15 or more minutes of slack: the six
  build legs, `asan` (20-24 min), `wasm32` (8 min) and `perf` are parallel and off the path. Speeding them buys
  cost, not wall clock.
- Inside `be32` the build is not the cost. The 388-target cross build finished in 26 seconds; the tests take the
  rest. Build caching, ccache and artifact reuse are not levers here.
- `be32 (broad)` ran 727 tests in 2193 s. `be32 (media)` ran 2 tests in 2903 s, which is `libretro.host`
  1559.04 s plus `libretro.input.movies` 1344.25 s back to back, so the stale `RUN_SERIAL` at
  `tests/libretro/tests.cmake:444` costs the full 1344 s of a four-vCPU runner running half idle.
- Shard variance is large: across the three runs `broad` measured 36, 36 and 72 minutes while `media` measured
  38, 38 and 52. Any claim about a be32 change needs at least two hosted samples.

Ranked work, cheapest first:

1. **Done** — todo 054 landed as PR #67 (`0b56da83`). `RUN_SERIAL` is now set on every lane except the powerpc
   one. The shard's test time went from 2903 s (the sum of both tests) to 856 s (the longer of the two), which
   proves they overlap. Removing it on *all* lanes first timed out both tests on macos-x64, so the property is
   deliberately kept where the full suite runs at once.
2. Todo 056 — rebalance the shards. `media` now holds only 2 of 4 vCPUs for its whole run, so moving tests out of
   `broad` uses idle capacity at no extra runner cost.
3. Todo 053 — make `ci.critical_path_s` robust to the shard variance. This is now urgent rather than tidy:
   after 054, `be32 (broad)` is the long pole and it has measured 2160, 2193, 3310 and 4898 s across four runs.
   At 4898 s it sits within 300 s of the 5200 s ceiling.
4. Nightly `fuzz` costs about 15 minutes on every code pull-request push (ten libFuzzer targets at 60 s) and
   gates nothing. Shorten it on pull requests or route it by which parser changed; cost only, no wall clock.

Land CI changes as their own ships with a hosted before/after measurement, never folded into an unrelated
phase. Refresh the `workload_sha256` fingerprint from the measuring run when the projection changes.

### Two costs found on 2026-12-15

- **Exact quality bounds charged a pipeline per binary-changing commit.** `ir_per_frame` and `size.wasm` were
  stored as `floor == ceiling`, so the correct value could only be learned from the run that failed. Five rounds
  in one session went that way and two failed on a measurement that had moved *down*. They now carry a band of
  about one percent, and `quality_controls.cmake` rejects an exact pair on those three metrics. `state.bytes` stays
  exact because it is the serialized contract.
- **Nightly had no concurrency group** and triggers on every pull-request push, so each push left a queued run
  that was never cancelled: about fifteen minutes of fuzzing and benches on a runner, competing with the CI run
  that actually gates the merge. It now mirrors `ci.yml`, cancelling in progress for pull requests only.

### Profile after phase 23, 2026-12-16

Sources: run 49749958344 (main, first attempt, green) and the `be32-junit-broad` artifact of run 49736841180.

- **`be32` is still 100 percent of the critical path, and the shard split is now badly unbalanced.** In
  49749958344 `be32 (broad)` took 85.5 min and `be32 (media)` 23.6 min. The media shard runs exactly two
  tests — its selector is `-R '^libretro[.](host|input[.]movies)$'` — so it holds about 62 minutes of idle
  capacity while broad runs 741 cases. The next job is windows-arm64 at 22.7 min, then asan 21.4,
  windows-x64 19.8 and macos-x64 18.8; all of them are off the path.
- **What is inside broad.** Its JUnit artifact reports 741 cases, 272.4 min of test time and 82m54s of wall
  time, so about 3.3 tests run concurrently. The longest cases are `runner.import.bk2` 39.7 min,
  `runner.import.pjm` 25.4, `fixtures.playable.disc` 16.6, `runner.disc.legacy` 14.2,
  `fixtures.playable.controls` 13.3, `runner.hashes_file` 12.7, `fixtures.playable.repeat` 11.7 and
  `spu.fixture` 9.7. The two import cases are 24 percent of the shard's test time; they cost 161 s and 98 s
  on the native lane, so qemu-user is the multiplier, not the work.
- **Nothing is removable on evidence.** The eight longest cases each assert a distinct behaviour; the lever
  is where they run, not whether they run. The cheap cases are already cheap (`runner.import.unit` is 0.03 s).
- **Time to first signal is poor for compile errors.** In run 49700558388 `nofp` reached the GCC compile
  error 13 s after its job started, yet 23 jobs ran on: the run still cost 23.5 min of wall clock and 96.7
  job-minutes to report a one-line warning. Nothing in the matrix can be cancelled by a sibling's failure.
- **A planning-only push to `main` still runs the matrix.** Run 49889391213 changed only `.planning/STATE.md`
  and one todo, `changes` classified it in seconds, and 10 heavy jobs started anyway, because every heavy
  job's condition carries `(push && refs/heads/main)`. That clause overrides a confident `heavy=false`.

Ranked, cheapest first:

1. **Done** — todos 056 and 061 landed as PR #82 (`46df392f`). The media selector now matches the two
   `libretro` cases plus every `runner.import.*` and `fixtures.playable.*` case, and broad excludes exactly
   that pattern. Measured on run 49919984839: `be32 (broad)` 85.5 → **44.3 min**, `be32 (media)` 23.6 →
   **52.6 min**, and the whole-run critical path 3209 s, about 33 minutes shorter than the 85-minute pole it
   replaced. The prediction held in shape and missed in detail: the pole did move to media, but media landed
   at 52.6 rather than the predicted ~42, because `runner.import.bk2` alone is 39.7 minutes there. That makes
   media the next target, and splitting the two import cases across shards is the obvious next lever.
2. **Todo 062 — a compile-only preflight that gates the heavy matrix.** About 4-5 minutes on one Linux GCC
   lane, started alongside `changes` and `openbios`, stops a broken run in minutes instead of letting the
   matrix finish. Trade-off: it adds its own duration to every green run's critical path.
3. **Done** — todo 063 landed as PR #79 (`badd8caf`). The `(push && refs/heads/main)` clause is gone from all
   eight heavy jobs and the rollup accepts a light classification on a direct main push. The mechanism was
   sharper than the clause alone: `main-ci-proof.sh` writes `heavy:true` into the receipt unconditionally and
   `checkout-proof` only runs when `heavy == 'true'`, so a light pull request never produces a receipt and the
   duplicate-proof path could never fire for it. Every planning-only merge was therefore guaranteed to run the
   full matrix. A called run is unaffected, because its classifier fails closed on `CALL_REF`.
4. Todo 053 — the metric stays vulnerable to the shard's 2x variance until 056 lands. Do 053 and 056 in the
   same run so `workload_sha256` is re-pinned once.

### Pre-push procedure for a CI-touching change

Six failed pushes cost about 370 minutes of pipeline wall clock in one session, and the root cause was a
verification standard: a workflow that parsed was treated as a workflow that worked. `act --list` proves YAML
parses. It cannot see action-output semantics and it cannot create a second run attempt.

Run these in order, cheapest first, and stop at the first failure.

```sh
# 1. Parse and route (seconds). Catches nothing behavioural; never record it as verification.
act --list -W .github/workflows/ci.yml
act --list -W .github/workflows/nightly.yml

# 2. Repository policy and the real classifier (~2 min).
cmake -DMODE=pins -DDIR=.github/workflows -P tests/cmake/workflows.cmake
cmake -DMODE=timeouts -DDIR=.github/workflows -P tests/cmake/workflows.cmake
cmake -DROOT=. '-DPATTERNS=scripts/*.sh;tests/cmake/*.cmake;.githooks/*' -DLIMIT=5500 -P tests/cmake/line_budget.cmake
cmake -DCASE=disc_registration -DROOT=. -P tests/cmake/workflows.cmake
cmake --workflow --preset hygiene

# 3. The CI controls (~75 s). These do NOT run in the hygiene lane.
cmake --preset ci
ctest --test-dir build/ci -R '^(policy[.]quality_metrics|ci[.](classify_policy|required_rollup|main_tree_proof))$' \
  --output-on-failure --no-tests=error

# 4. Run-scoped state audit. Every printed line must be justified.
git diff origin/main...HEAD -- .github/workflows | \
  grep -nE 'run_id|run_attempt|cache-hit|cache-matched-key|restore-keys|attempts/|concurrency|REHEARSAL_TAG'

# 5. Compiler-warning sweep over the whole diff, not one compiler at a time.
git diff -U0 origin/main...HEAD -- '*.c' '*.h' | \
  grep -nE '^\+.*\b(strcpy|strncpy|strcat|strncat|sprintf|vsprintf|scanf|sscanf|tmpnam|getenv|putenv)[[:space:]]*\(' || true
git diff -U0 origin/main...HEAD -- '*.c' '*.h' | \
  grep -nE '^\+.*\((char|signed char|int8_t|uint8_t|short|int16_t|uint16_t)\)[[:space:]]*0x[0-9a-fA-F]{2,}' || true
git diff -U0 origin/main...HEAD -- '*.c' '*.h' | \
  grep -nE '^\+.*(char|uint8_t|int8_t)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*\[[0-9]+\]' || true
```

The first two greps would have caught three of the four compiler rounds in minutes. The third flags an
array-bounded parameter, which is what GCC 15 rejected; it is a review flag, not a proof.

**A timeout comes from a measured duration, never from an observed timeout.** Phase 23 raised
`runner.import.bk2` to 420 s because it had *timed out* at 240 s; the actual measurement was 404.79 s on
macos-x64, so the new cap carried 15 seconds of headroom and failed on the next slow host pool (run
49931325370). Measure the case on the slowest lane it runs on, then set roughly 1.5x that figure. Remember
that a per-test timeout is multiplied by the lane's `SCHWAYSTATION_TIMEOUT_SCALE` (8 on be32, 5 on wasm32,
3 on asan), so raising a base also raises that lane's job budget — check the lane's `timeout-minutes` in the
same change.

**The macOS `ci` preset is Clang-only, so a green local run proves nothing about the GCC or cross-compiled
lanes.** Before the first push of a phase branch, compile the changed translation units with `gcc:15` in
Docker under the workflow's own warning set, and run the affected CMake test scripts with
`-DEMULATOR="<wrapper>|-L|/tmp"` (a wrapper that consumes `-L <dir>` then execs) to exercise the exact argv
shape the cross-compiled lanes use.

**For anything touching cache or attempt semantics there is no local proof.** Either remove the dependency or
prove it with a real retry. Never with `act --list`.

**Cheap signal before expensive work.** A red check discovered by one job in 70 seconds is a fix; the same red
check discovered by 23 jobs after twenty minutes is an hour of runner time and a stalled loop. Every cheap
static check — `changes`, `title`, `hygiene`, and a compile-only preflight — must complete before any expensive
lane starts, even though serialising them adds about 70 seconds to a green run. Measure the graph, not the
intent: today `hygiene` and `title` gate nothing, so a repo-check failure still runs the whole matrix.

**Spend CI minutes on the highest-value tests. This is a standing instruction, not a one-off review.** Rank
cases by measured duration and ask of the slowest ones what fault each prevents and whether that fault can
occur in the lane it runs in. The measured curve is steep: in `be32 (broad)`'s JUnit artifact (run 49736841180),
15 of 741 cases were 183.1 of 272.4 test-minutes — 2 percent of the cases, 67 percent of the time — and the
top five were 109.2 minutes. For every case near the top, choose one:

- **split** it, so its independent assertions run concurrently (todo 068 is the worked example: five sequential
  1501-frame runs, four of them independent);
- **tier** it — a case that proves platform portability does not need all six build legs, and one that proves a
  rare fault belongs in Nightly;
- **convert** it: once an exploratory check has produced its finding, replace it with a targeted assertion that
  costs seconds. This is why the fuzz and vector corpora live in Nightly, and why a one-off probe is recorded as
  a command and an exit status rather than kept as a per-push case;
- **delete** it, when nothing it catches is reachable any more.

Exploratory work — fuzzing, property sweeps, generated-input sweeps — runs periodically or locally, never in the
per-push path, and its findings become targeted specs. Batching small changes into one pull request is the same
principle applied to PRs: each one pays a full matrix whatever its size.

**Do not stack two heavy pull requests.** Measured on run 49952762922, which overlapped run 49946696744: every
earlier run started each job within 90 seconds, and this one had `build (macos-x64)` waiting 8.2 minutes and
`macos-arm64` 6.9 before a runner was free. The macOS pool is the constraint, so a second matrix opened while
one is in flight pays several minutes on its own critical path and slows both. Land one, then open the next.

**Queue time is now a real part of the critical path and is not visible in the job timings.** The runners are
GitHub-hosted (`total_count: 0` self-hosted), and one run sat queued for more than fifteen minutes before starting.
When reviewing wall clock, measure queued-to-started as well as started-to-finished, or the workflow itself will
look better than the feedback loop. Prefer batching small CI fixes into one push: every push now costs at most one
cancelled Nightly run instead of a permanent one, but it still costs a fresh CI run.

## Current authorization and boundaries

On 2026-11-27, after Phase 17 planning and independent review, the owner instructed Codex to follow the
recommendation to begin Phase 17 execution. On 2026-11-28, after verification found a TUNE-10 evidence gap, the
owner authorized the recommended targeted gap plan and execution, including a draft pull request to obtain the
required pull-request-only timing and exact hosted WASI measurements as early as practical. This extension covers
the gap plan, its local checks and review, the measurement run, and re-verification of Phase 17. It does not
authorize merging, release, `$gsd-ship`, or execution of Phases 18–19. Stop after Phase 17 re-verification and
await the owner's next instruction.

On 2026-11-29, after Plan 17-12's single rerun failed before the timing producer and Phase 17 re-verification
remained 19/20, the owner explicitly authorized continuing through milestone v3.0. This supersedes the preceding
stop-before-ship and one-rerun boundary. Authorization covers a new evidence-based TUNE-10 gap plan and its
necessary local work, reviews, measurements and re-verification; Phase 17 ship and release; Phases 18 and 19
discuss, plan, execute, review, verify, ship and release; then the v3.0 milestone audit, completion and cleanup.
Ship each phase before starting the next. No routine confirmation is needed within this scope. Keep all existing
acceptance criteria, resource limits, asset rules, branch/release rules and the owner-hardware boundary: do not
invent the retail title or assume access to the owner's BIOS, disc or machine. Continue independent automation
until an actual owner-machine action or title-specific owner input is required, then explain that concrete need.
This extension does not authorize starting v4.0 or bypassing a real blocker.

Do not impose a fixed retry or gap-round count. Before each further measurement or re-plan, inspect the latest
exact outcome and require a concrete evidence-backed reason; do not repeat an unchanged request without that
preflight. Continue toward the milestone criteria unless a genuine external blocker or owner-only action remains.

On 2026-11-15, the owner renewed autonomous authorization to finish milestone v1.0, starting with Phase 6.
The discussion, verification and CI guidance above is standing policy: use focused role fan-out, primary
sources, an adversarial pass and a synthesized best-supported recommendation; automate useful verification,
run one-off checks once, and do not introduce routine owner UAT or duplicate checks.

Ship each phase before advancing to the next. OpenGSD's `$gsd-autonomous` runs discuss → plan → execute →
verify and, when all phases are complete, audit → complete → cleanup; it does not ship phases between
verification and lifecycle. Therefore run each remaining phase with `$gsd-autonomous --from N --to N` so it
stops after that phase's verification and skips milestone lifecycle, then run `$gsd-ship N` and confirm the PR
is merged, main CI is green and the automatic release is published. After the final phase is shipped and
released, run milestone audit, completion and cleanup. Do not run `$gsd-new-milestone` until the current
milestone is complete, its release is published, main CI is green, and the working tree is clean.

This 2026-11-15 authorization supersedes the 2026-11-10 note below AGENTS.md rule 9 that stopped autonomous
work before ship. It does not authorize skipping a phase's verify or ship, bypassing repository rules, or
crossing the milestone boundary. Ask only for identity-bound consent, owner-hardware checks, or a real blocker.

On 2026-11-17, the owner renewed authorization to continue without routine consultation through Phase 6's
release and the v1.0 milestone audit, completion and cleanup. No owner capture is available or planned. This
extends the stop-at-verification boundary in AGENTS.md rule 9 for this run only; keep every named acceptance
gate, do not alter DISC-03 or its cycle cap to force a pass, and do not start v2.0 under this authorization.

On 2026-11-18, after v1.0 was released and main CI passed, the owner approved milestone v2.0, “The whole
library,” based on SEED-001. SEED-007 is required as its first phase. This supersedes the v1.0-only authorization
above and its “do not start v2.0” boundary. The owner's standing request is to continue autonomously through v2.0
research, requirements, roadmap, each phase's discuss → plan → execute → review → verify → ship cycle, then the
milestone audit, completion and cleanup. Keep to the approved SEED-001 scope; the browser page, states and movies,
and measured-accuracy campaign stay out of v2.0. Follow the branch, release, security, privacy, determinism and
verification rules. Pause only for a material scope change, identity-bound consent, owner-hardware action or a
concrete external blocker. Do not plan or ask for a new hardware capture; none is available soon.

For CI and CD efficiency, first measure critical-path time and duplicate work. Prefer removing redundant
runs and serial bottlenecks over adding caches, concurrency or dependencies. Keep all required coverage.
Batch ready fuzz/API/oracle work on one changed head, reuse fingerprinted review for unchanged files, and stop
an obsolete known-failing CI tail before dispatching its repaired head. Capture shell results with `rc` or
`task_rc` rather than zsh's read-only `status`; if a wrapper fails after all checks finish green, record that
accurately instead of repeating the full suite for bookkeeping.

Before a long test, build, emulation or hosted run, do the cheapest relevant consistency check first: verify
inputs and decoded output counts, command selectors and workflow/artifact wiring, inventories, fixture sizes,
and budget totals. Use that preflight to catch a structural mismatch before spending time on the full run; keep
it as a permanent gate only when it prevents a recurring fault. Record measured phase/task duration and the
observed bottleneck in the phase evidence so later estimates and CI changes use actuals rather than guesses.
When a code change can affect a `quality.json` metric, run its producer locally and compare the output with the
active bound before broad hosted CI when the pinned host and toolchain are available. If the host is unavailable,
name the hosted-only producer and use its exact result to review the bound; do not guess or widen a limit. This
preflight catches stale measurements before other required jobs spend runner time.
Before expensive hosted CI, use `act` for workflow jobs the local host can reproduce when that adds coverage
beyond the existing local suite; use `act --dryrun` for routing checks. Record the hosted-only runners,
artifacts, permissions and integrations it cannot establish, and keep their hosted gates required. Avoid
repeating an equivalent green local suite solely to exercise `act`.

Before pushing a changed head, maximize useful local evidence: run the affected configure, build and test paths,
plus cheap inventory, selector, artifact and budget checks. This raises confidence but cannot guarantee a hosted
pass; keep the required hosted gates. If Docker is needed, assign project- and task-identifiable names to every
created image, container, network and volume, then remove only those task-owned resources when finished. Do not
run global prune commands that can affect unrelated work.

At the end of every bounded local probe, test, or fuzz campaign, wait for the command to finish and confirm its
child processes have exited; a timed-out shell session does not prove its children stopped. Respect the campaign's
explicit time and run bounds, and do not leave a probe or fuzzer running between steps. If a process outlives its
bound, inspect its command, parent and output, then stop only the attributable task-owned process. Preserve useful
corpus or crash findings, and remove task-owned temporary containers and outputs when no longer needed; never
remove a shared image or another project's resource as collateral cleanup.

For delegated research, write concise findings and verified pins to the assigned artifact early. When the
remaining uncertainties are routine implementation probes, return them to the executor instead of delaying
the whole phase. If a handoff stalls, recover existing evidence and artifacts before repeating any research.

When editing plan commands that contain regex anchors such as `$'`, use literal patches or replacement
callbacks: JavaScript replacement strings interpret `$'` as surrounding text and can corrupt task blocks.
Before handing plans to a checker, use the existing failure-direction probe and one-shot balanced-tag/shell
syntax checks. Keep these as workflow practice, not another repository gate.

Execution should consume the existing context, research and predecessor interfaces instead of repeating broad
research. Reopen a settled point only for a concrete missing fact or contradictory evidence. Keep required
summary metadata and verification evidence, and avoid repeating the same outcome across prose sections.

After adding rows to an exact test inventory, preserve its separators and sort the rows bytewise before
configuring (for example, `LC_ALL=C sort -o FILE FILE`). Several phase-4 tracers first failed configuration
only because their new rows were unsorted. This is an editing practice, not a new gate or test.

Phase 4 API/state/behavior revision 4 is unreleased and is completed across its implementation slices. Preserve released/frozen API v1–v3 callers. Add concrete v4 fields and update affected interim v4 content-state goldens with evidence; these additions do not require another revision bump within this phase. Once revision 4 is released, the normal compatibility/version policy applies.

The owner explicitly approved raising the Phase 4 repository-check ceiling to 2,700 lines after
reviewing the complete 2,633-line library and host-claim proposal, including all counted control helpers.
This supersedes older Phase 4 plan text naming 1,850 or 2,300. Preserve every named check and honest counting.
On 2026-12-01, the owner rejected a fixed line ceiling for the RetroArch harness after reviewing the 300-line
cap and the proposed 1,000-line replacement. Neither threshold had evidence that it prevented a specific defect;
the sibling's 10k-line harness is a reason to review for sprawl, not to block required checks at an estimated
count. Keep all real-host logic under `tests/retroarch/`, retain every assertion, and review changes for
duplication, cohesion and maintainability. Do not minify or relocate code to satisfy a count, and do not add a
fixed LOC gate unless measured evidence ties its threshold to a recurring fault.
Plan 04-26 may resume from its verified patch without another budget question within its cap.
The owner also renewed permission to apply measured low-hanging efficiency improvements while preserving
coverage. Count the entire shipping gate and its negative/self-test helpers in resource proposals; the
earlier prototype sample omitted a 164-line registered-control helper.

Preserve passing commits when resuming a checkpointed plan. If TDD or task ordering was missed before the
checkpoint, record the actual sequence in SUMMARY and STATE and continue from the verified HEAD. Do not amend,
reset or split solely to make history appear ideal or to manufacture RED/GREEN timing; legitimate corrective
history work remains available when the actual correction calls for it.

On 2026-11-12 the owner explicitly requested faster implementation and process after prolonged Phase 4 integration. Keep small related repairs under the current plan/owner with focused checks and honest summary updates; split only material scope or work exceeding the existing 30-minute planning rule. Run affected native configure/compiler/target checks before broad CI, combine coherent changed-head fixes into one hosted run when practical, and do not repeat broad suites for metadata. Executor-chosen provisional test/job timeouts may be adjusted from attributed evidence without owner approval; actual owner caps and every required behavior check remain binding. Parallel read-only diagnosis may remove independent investigation from the source executor's critical path.

The owner renewed the efficiency correction on2026-11-13 after the long integration run: scope a planning/checker dependency to the code/interfaces it actually governs, and keep independent already-authorized implementation moving while that review is read-only. Preserve exactly one local writer and phase code-review-before-final-verification; do not serialize unrelated ready work behind a draft review. Use retained agent-owned ci-j4/hygiene-j4 local overlays through Phase4 rather than recreate/delete perplan; tracked/hosted defaults remain unchanged.

Future subsystem plans bring pinned real oracle programs/captures into the earliest runnable behavior slices. Do not defer all real-program integration to a tail after synthetic tests have codified assumptions. Wire fetch/decode early, run the applicable real case when its first caller works, keep every required case gating, and preserve asset rules. Reuse reproducible throwaway static arithmetic analysis to shorten hypotheses; it is not a new maintained harness or repository gate.

The owner has a real PlayStation and capture card, but says a hardware capture will not be available anytime soon. Do not plan Phase 6 work around an owner capture or ask for one again. Search public hardware records, record any unresolved evidence gap, and keep advancing independent work. Revisit owner hardware only if a future scope decision truly requires it.

For compressed media references, count source units from the pinned input and compare them with both the caller's request and the guest's produced output before starting a long emulation run. Source completeness, decode progress, guest completion and hardware fidelity are separate facts. Report each one accurately; complete source coverage is not a decoder or conformance pass.

Before compiling pinned media tools, verify the archive digest, expected build files, submodule closure, exact-pin licences and input coverage. If a tool needs native libraries unavailable on every matrix leg, build it once on an existing compatible producer, publish a one-run artifact, and make every consumer validate its digest before continuing. Keep full disc construction and acceptance on every leg.

On 2026-11-17 the owner explicitly approved the Phase 6 unblock proposal in
`.planning/phases/06-discs-and-fmv/06-UNBLOCK-PROPOSAL.md`. This supersedes the earlier instruction to preserve
the exact 8-bit/full-image MDEC acceptance gates, only to the following scope: v1.0 claims deterministic integer
MDEC decoding with the available verified hardware coverage, not full 8-bit or full-frame/movie hardware
conformance. Preserve the exact 4-bit guest and direct model controls, the complete owned `disc_boot` STR
integration path, and all other named requirements. Do not fit a `±2` tolerance, change expected hardware bytes,
change the 4,915,200-cycle cap, or synthesize missing compressed input from output images. Remove or replace the
unfinishable 8-bit, ordered-status-guest, and full frame/movie conformance selectors with useful passing
gating checks only as specified by the successor plan; retain their pins and discrepancies as evidence for the
later measured-accuracy horizon. The frame and first movie inputs are complete (300 and 240 macroblocks); their
guest output/completion remains unresolved, and the frame display probe fails the existing pixel comparison.
Keep the compressed-unit coverage preflight before media execution. Continue
through Phase 6 review, the remaining local and hosted gates, ship, and the v1.0 audit/completion/cleanup under the
existing authorization. This approval does not authorize starting v2.0 before v1.0 is complete or published and
does not claim hardware accuracy beyond the retained evidence.

On 2026-12-06, the owner explicitly renewed autonomous OpenGSD development through the project milestones,
directing continued progress without routine check-ins. This supersedes the preceding v3.0-only authorization
and its boundary against starting v4.0. Finish v3.0 through Phase 19's actual retail acceptance, exact-scope
compatibility reporting, review, verification, ship/release and milestone audit/completion/cleanup. After that
release and cleanup, use `$gsd-new-milestone` and continue the milestone lifecycle autonomously, deriving scope
from approved requirements, roadmap items, seeds and settled decisions. Do not invent a product goal. Ask only
for identity-bound consent, an actual owner-hardware action, a material scope decision not answerable from project
artifacts, or a concrete external blocker. This renewal does not authorize deleting or reusing unknown data;
resolve temporary-resource collisions with attributable, reversible steps and preserve user data.
