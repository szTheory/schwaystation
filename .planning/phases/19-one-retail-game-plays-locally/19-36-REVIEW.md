# Plan 19-36 Independent Review and Run Authorization

## Reconciliation

The completed PAL invocation was authorized by the 314-file review binding below: `9f077ee32416c26386f328e984c63cf21eacaf29fc5990e0c77ec00f0bf253e2`. The executor's record confirms that exact digest was supplied to offline preflight and to the single local run, matching `19-36-VALIDATION.md` and `19-36-SUMMARY.md`.

The separate 1,642-file review candidate below was not authority for the plan-bound invocation. Its status fields record the state at the time of reconciliation: preflight was pending, local input lookup was not performed, and the retail runner was not started. The repository has no Git history for these currently untracked artifacts, so the candidate block's original provenance cannot be established. It was later independently reviewed, preflighted, and used for the supplemental recovery observation documented below.

## 1,642-file review candidate at reconciliation time

candidate_independent_review: PASS
candidate_binding_sha256: 08107641dbebffdbe105c16dc61cac204ad665d6783e5887f53801bba47d0e8e
candidate_file_count: 1642
scratch_root_id: schwaystation-phase19-36.9BMkMvA3
executor_checks: pass
cleanup_failure_demotes_observation: pass
frame_late_open_vector_acceptance: pass
independent_attestation: pass
candidate_offline_preflight_at_reconciliation: pending
candidate_local_input_lookup_at_reconciliation: not_performed
candidate_retail_runner_at_reconciliation: not_started

Independent review passed for this candidate file set. All 1,642 mapped entries match; `inputs/` is excluded; symlink targets are not followed. The one-shot gate, repeatable preflight, parser, signal handling, single cleanup deadline, cleanup-failure override, mapped ACK/FIFO reuse controls, warning-as-error build, pinned archive, and bound binaries passed review. Parser controls accept both frame-window flags `no` for a complete handoff and cap when frame 1200 began before the window opened; they reject start `yes` with finish `no` under the complete-handoff, cap, no-invalidator conditions while retaining finish-implies-start/cap/no-invalidators. At reconciliation time, no preflight or local run had followed this candidate review.

## Review that authorized the completed run

# Plan 19-36 Independent Review

independent_review=PASS
reviewed_file_set_sha256=9f077ee32416c26386f328e984c63cf21eacaf29fc5990e0c77ec00f0bf253e2
file_count=314
canonical_manifest_and_hashes=pass
exact_controller_inventory_membership=pass
ninja_build_input_binding=pass (178 inputs)
pinned_source_and_intended_scratch_edits=pass
libchdr_archive_pin_and_stamp=pass
release_c17_warnings_as_errors=pass
runner_sha256=3324cb893dbbb019faeb5f649f411872703ce365b726bbf6de9afd7e9473314d
observer_controls_sha256=022dc7665756f6f2968581b7c62f5f38ebff60affafe7a288b7e9b0149abf128
observer_and_mapped_route_controls=pass (21 cases)
late_open_frame_boundary_parser=pass
content_free_runner_parser_smoke=pass
review_binding=PASS
preflight_at_review_completion=pending
local_input_lookup_at_review_completion=not_performed
retail_runner_at_review_completion=not_started

The independent review verified every listed path and hash, exact inventory membership, all recorded Ninja inputs, the pinned source and dependency archive, build settings, and executable bindings. It found no blocker in the controller, observer hooks, or 21 controls. The frame-1200 late-open vector is valid and the plan contract matches the implementation. The offline preflight subsequently passed against this same digest, then the one PAL invocation completed as recorded in `19-36-VALIDATION.md`.

An unlisted CMake configure log contains a private path; it is excluded from retained evidence and will be removed with the scratch root. No local BIOS/disc links, captures, process markers, test temporary directories, or bytecode caches were present. No local input was accessed and no retail run was started during review.

## Later supplemental recovery observation

independent_review: PASS
binding_sha256: 08107641dbebffdbe105c16dc61cac204ad665d6783e5887f53801bba47d0e8e
file_count: 1642
independent_attestation: pass
offline_preflight: pass
local_input_lookup: performed_after_preflight
retail_runner: observed

After the reconciliation above was written, the independent review for the 1,642-file binding `08107641dbebffdbe105c16dc61cac204ad665d6783e5887f53801bba47d0e8e` was followed by offline preflight exit 0 (`P36-PREFLIGHT-PASS`) and one `--run-local` invocation. It returned `observed`, runner exit 0, timeout no, reaped yes, duration 3,803 ms, stderr absent, with the same validated vector as the plan-bound run. Process-local input values were not retained. This invocation was an out-of-plan recovery observation after the plan-bound run had already completed; it is disclosed in the validation and summary and is not counted as the plan-bound invocation. No further local invocation was made. Its exact scratch root and generic links are absent.
