---
title: "Fix the main-push proof reuse that has never fired"
status: pending
priority: P1
resolves_phase: 23
source: "CROSS-PROJECT-LESSONS 'check these three first' item 1, confirmed live 2026-12-17"
created: 2026-12-17
theme: ci
---

## The defect

`scripts/main-ci-proof.sh:159` selects candidate pull-request runs through `.pull_requests[]`. After a merge
GitHub returns that array empty, so the lookup finds no candidate and fails `run_ambiguous` — every time.

Confirmed on two real merges: `main-ci-proof.sh check` printed `run_ambiguous` for `08f8165` and `50b2527`, and
the merged PR's own run reports `"pull_requests": []`. The control fixture models a populated array, which is why
no test caught it.

## Cost

Every push to `main` runs the full matrix even when the pull request already proved the same tree. Tonight that
was several ~70-minute runs.

## Acceptance Criteria

- Runs are selected by `head_sha` plus workflow id, not by `.pull_requests`.
- The control fixture models the **merged** shape — an empty `pull_requests` array with a matching head SHA — and
  a populated one, and both resolve to the same run.
- A hosted merge shows the proof firing in the log, and the matrix skips as designed; record the run URL.
- `check_jobs` stays strict, so a Linux-only pull-request receipt can never prove macOS or Windows.
