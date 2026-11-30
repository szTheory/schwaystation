---
phase: 17-a-measured-and-trustworthy-playability-baseline
plan: "16"
type: execute
wave: 14
status: complete
requirements-completed: []
coverage:
  - id: tune10-release-input-measurement
    description: The exact 24-job release-input PR result, timing integer, fingerprint, artifacts and numeric bound comparison were reconciled without changing the registry.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: "17-MEASUREMENT.md; https://github.com/szTheory/schwaystation/actions/runs/46349887193/job/141636901664"
      status: pass
    human_judgment: false
  - id: be32-topology-comparison
    description: The candidate passed its route, but image-release and additive-test differences leave the D-03 causal comparison unproven; the controlled monolithic comparison remains.
    requirement: TUNE-10
    verification:
      kind: integration
      ref: "17-BE32-REVIEW.md; 17-17-PLAN.md"
      status: pass
    human_judgment: false
---

# Phase 17 Plan 16: exact release-input measurement

**Runtime/model:** Codex with OpenGSD 1.23.0; orchestrator model ID unavailable. Independent reviewers used GPT-6 Luna xhigh.  
**Active work:** approximately 22 minutes.  
**Hosted wait:** 49 minutes for CI; Nightly completed separately in about 15 minutes.

## Outcome

The candidate's automatic PR run 46349887193 attempt 1 completed all 24 required jobs, including rehearsal and cleanup. The exact producer measured 2,921 seconds with fingerprint dc9898478df100901280f055af50b303cf33a52883e8045c2fd72fd84fa7c6b3. The numeric quality comparator exited 0 inside the existing 2,249–3,293 range.

The broad/audio/movie artifacts reported 692, 1 and 1 cases and passed the unchanged checker as 694 portable names exactly once. The historical monolithic CTest log contained the same sorted names, and same-run OpenBIOS, media, hash equality and release consumers passed. Raw artifact digests and run links are recorded in 17-MEASUREMENT.md.

The topology comparison did not meet D-03: candidate image release 20261122.9 differs from historical 20261116.202, and tests/compat/tests.cmake added a frame-120 check absent from the old run. The observed path arithmetic (2,921 candidate versus 4,185 historical) is unmatched and does not prove a sharding reduction. Raw occupancy rose 2,229 seconds (26.1%); this is runner time, not billing.

quality.json is unchanged, including stored fingerprint 453c9901d914abd0a6a9b8410ece574ec75f0f835423bdb2662e76d03a3a14de and the existing bounds. TODO-052 remains pending and TUNE-10 remains unresolved. Plan 17-17 must compare split and monolithic workflows on identical source/test workload and image, including repeated setup and the full required release DAG.

## Verification

The exact run/job APIs and logs, JUnit checker, historical sorted-name comparison, artifact digest checks, media manifest, quality comparator, registry validation, reviewed-source diff and whitespace checks all exited 0. The comparator's pass is numeric only; it does not establish D-03. Detailed commands, identities, differences and artifact hashes are in 17-MEASUREMENT.md. The disposable API, report and fixture scratch will be removed before committing; the untracked owner prompt remains untouched.

## Handoff

Plan 16 completed its measurement and recorded the concrete remaining gap. The owner authorized continuing through milestone v3.0, so the orchestrator will plan and review Plan 17, execute the controlled comparison, then continue Phase 17 verification and ship/release only when TUNE-10 passes.
