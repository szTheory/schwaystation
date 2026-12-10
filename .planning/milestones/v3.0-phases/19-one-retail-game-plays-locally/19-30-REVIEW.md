# Plan 19-30 Independent Review

## VERIFICATION PASSED

**Phase:** 19 — One retail game plays locally

**Plan verified:** 19-30
**Status:** The revised plan is bounded, preserves the unresolved acceptance gate, and has a defined stop on a genuine blocker.

### Goal and stop behavior

The revision resolves the prior no-fault-path blocker. Task 2 now requires the result to name either an evidence-backed next repair/investigation seam or the specific question blocking retail progress. If no supported next action remains, it explicitly reports a blocker and leaves both Phase 19 and milestone completion open. It also keeps RETAIL-01 failed, COMPAT-04 unknown, Plan 19-06 halted, and Plan 19-07 gated. This does not claim the diagnostic meets Phase 19's gameplay goal; it prevents a failed requirement from being hidden by closing the probe.

No extra owner screenshot is needed for this diagnostic or for that stop. If the result exposes a concrete source fault, the plan routes to a separately authored regression, repair, and fresh local RetroArch acceptance. If it cannot establish a supported next technical action, the phase and milestone stop incomplete rather than proceeding as though acceptance passed.

### Predicate and register observation review

- `istat_clear_after_entry` observes the actual bit-2 1→0 transition in `schway__irq_write_stat`, before IRQ synchronization. It remains independent of FIFO-tag retirement, distinguishes device FIFO ACK from system I_STAT clear, and does not claim the shared latch transition was caused solely by the selected response.
- The first-entry/RFE pair is canceled by intervening exceptions. A later entry qualifies only when the original tagged INT3 is still the FIFO head and all CD-ROM, system mask, CPU SR, and aggregate pending gates are re-read. ACK, reset, lid invalidation, and earlier FIFO removal invalidate live tags while preserving completed observations.
- The post-RFE register window starts after the paired RFE commits and ends on the first bank-0 command-register write attempt, reset/lid invalidation, or frame cap. Its end marker is independent of the original `first_write` gate. A missing RFE leaves the window unobserved; a matched RFE requires a concrete end marker.
- Register observations are interpretable and bounded: the hook records only read-presence predicates and set/clear observations derived from returned HSTS/HINTSTS values. Byte-lane dispatch and combined-width accesses are specified, including RESULT/RDDATA side effects exactly once. HINTSTS is distinguished from HINTMSK by bank. Repeated HSTS means a second sample only; no counts, raw values, or broader ordering are retained.
- Parser relationships are coherent: no RFE implies an unobserved window and all register predicates false; a read requires the corresponding state predicate; both states require repeated HSTS; and clear→re-raise→same-tag reentry is allowed. Task 1 now names that exact control along with pre/post-window accesses, no-read, per-lane, banked offset-3, changed-HSTS, and malformed-record cases.
- The asset and evidence boundary remains local and private. The runner is headless and bounded, output is allowlisted, no raw register data or traces are retained, the process group must be reaped, and the exact scratch root must be absent afterward. There is no CI, Docker, repository test, production source, or commit work in scope.
- Plan 19-29's synthetic CHD route evidence remains sufficient to reuse if the shared link/argv path still has the same suffix precondition; the plan requires checking that before owner input access and rerunning the synthetic positive only if the route preconditions differ.

### Plan structure

The structure query reports two complete `auto` tasks with valid fields and no structure warnings. Plan 19-30 depends on 19-29 in the following wave. No executable, build, or owner input was accessed during this review.

Independent reviewer: gsd-plan-checker.

## Execution Review

The temporary observer was reviewed against the Plan 19-30 contract. It observes the real I_STAT bit-2 transition before IRQ synchronization, independently of the device FIFO ACK; pairs the first qualifying tagged CPU entry with RFE; cancels that pair on intervening exceptions; and requires the same live FIFO tag and current interrupt gates for post-RFE re-entry. Register observations use the normal read result and preserve each read side effect once. HINTMSK is excluded from HINTSTS classification, and the post-RFE window closes at command write, invalidation, or cap. No observer hook changes emulated CPU, CD-ROM, IRQ, queue, scheduling, or register state.

The synthetic controls exercised device ACK and system I_STAT ACK separately, unchanged and real clearing writes, clear-before-RFE versus clear-after-RFE, same-tag clear/re-raise/re-entry, stale and masked tags, canceled RFE, per-lane reads, HINTMSK versus HINTSTS, changed HSTS samples, no-read window, and reads after closure. The strict parser and process-group control passed. The offline runner build used warnings-as-errors with tests, libretro, and the CHD tool disabled. The committed-source snapshot differed only in the eight temporary instrumentation files plus the pinned build cache; no repository source was edited.

The one bounded run produced a valid record and exited cleanly. No source fault is established; the remaining evidence boundary is recorded in the summary. No review findings remain for this diagnostic.
