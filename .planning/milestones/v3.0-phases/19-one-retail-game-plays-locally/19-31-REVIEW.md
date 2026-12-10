# Plan 19-31 Review

## Plan design review — PASS

An independent plan checker passed the revised Plan 19-31. The initial review found two issues, both resolved: the run now archives the exact source revision used by Plan 19-30 and compares only tracked `src/` and `runner/` paths, so a documentation-only commit does not invalidate the source basis; all three automated verification commands now record either a validate-only result or the specific reason the created controller cannot be validated at plan time.

The plan has one PAL full-boot run, a 1,200-frame cap, a strict aggregate-only result schema, and no retry for an uncomparable observation. It keeps all instrumentation in disposable scratch, requires process reaping and exact cleanup, and does not change production code or CI. None of its outcomes satisfy gameplay or compatibility acceptance. RETAIL-01 remains open under Plan 19-06; COMPAT-04 remains unknown under Plan 19-07.

The pinned commit exists, and tracked `src/` and `runner/` match it in both `HEAD` and the worktree at planning time. The command-path probe reports the three scratch targets as not applicable because Task 1 creates them. The failure-direction probe reports all three commands valid. The cleanup command passed `sh -n` with exit 0. No build, emulator, BIOS/disc access, or test was used during plan review.

## Execution source review and preflight — PASS

The fresh authorized execution archived the pinned Plan 19-30 source in its private task root and rechecked that the commit exists and tracked `src/` and `runner/` match the pin in both `HEAD` and the worktree. Source review confirmed the observer remains scratch-only, samples the selected FIFO head only when all five live gates are present, cancels an unmatched entry-to-RFE pair on another hardware IRQ or exception, excludes the RFE from CPU-step observations, resets final-frame counters at the frame boundary, and observes only the specified guest-read routes. Output validation, fixed failure categories, process-group bounds, the one-run marker, input-link construction, environment stripping and exact cleanup were reviewed before owner inputs were opened.

The authored controls cover positive and negative handoff samples, exception and second-IRQ cancellation, RFE exclusion, early-window and final-frame steps, DMA holds with and without CPU steps, repeated versus distinct backward edges, mixed address and width reads, excluded inactive guest reads, closure and cap behavior, record validation, noisy-output suppression and process-group reap. The standalone observer compiled with warnings as errors and its complete authored control suite passed. No shipped source, public interface, trace API, save state, or planning state was changed.

### Preserved preflight history

The earlier execution stopped before owner-media access. Its default-sandbox process-group signal was denied, so the initial preflight correctly failed closed. A separate bounded host check then proved the same group-wide stop/reap operation works through the approved elevated path. In the fresh execution, an initial private-root permission check found mode 0755 and stopped; the cause was corrected to mode 0700. Subsequent authored-control failures exposed synthetic harness defects (head sampling was gated too late, frame start was called twice, the shared finish helper synthesized a CPU step, and the CMake cache checker assumed cache types and a misplaced flags path). These were corrected only in scratch and covered by passing controls; the original failed attempts remain historical and were not reclassified as successful runs.

### Final preflight evidence

The controller's full `--preflight` completed through the approved elevated path with exit status 0 and its fixed pass result. This run passed the pinned-source, parser, process-group, routing, observer, cache, configure, warning-as-error flags and runner-build checks. CMake 4.4.3's cache values were checked independently of cache type, and the generated runner flags file was confirmed to contain `-Werror`. The controller did not parse `.env.local`, access BIOS or disc files, or launch the runner during preflight. The parent released the separate single local invocation after reviewing this source boundary and preflight. RETAIL-01 remains incomplete under Plan 19-06; COMPAT-04 remains unknown, Plan 19-06 remains halted, and Plan 19-07 remains gated.
