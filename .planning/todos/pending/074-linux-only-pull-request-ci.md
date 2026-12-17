---
title: "Make pull-request CI Linux only, with macOS and Windows gating the release"
status: pending
priority: P1
resolves_phase: 23
source: "Owner decision 2026-12-16; CROSS-PROJECT-LESSONS item 16, audited 2026-12-17"
created: 2026-12-17
theme: ci
---

## Decision

Pull-request CI is Linux only. macOS and Windows must pass before a release, with publishing depending on them,
and should also run nightly or weekly when `main` has changed, plus manual dispatch for platform-specific work.

## The eight edits, measured

1. `ci.yml:386-392` — a per-leg `if:` so macOS/Windows skip only on an ordinary pull request. Keep every leg for
   `release_inputs == 'true'`, `workflow_call`, `workflow_dispatch` and main pushes. Use a per-leg `if`, never
   conditional matrix exclusion: `ci-critical-path.sh:47-56` and `main-ci-proof.sh:90` need all six names present.
2. `ci.yml:833-840` — `hash-equality` downloads `hashes-*` and asserts `COUNT=8`; make the set and count match the
   legs that ran (four on a PR, eight on release and main) or skip it on PRs.
3. `scripts/ci-critical-path.sh:86-89` — accept skipped macOS/Windows legs on heavy PRs and exclude them from
   `max_build`; keep the name list and the expected count.
4. `scripts/main-ci-proof.sh:159` — see todo 076; a Linux-only PR receipt must never prove macOS or Windows.
5. `quality.json:13-17` — re-derive `ci.critical_path_s` and refresh `workload_sha256` from the first hosted
   Linux-only heavy run, or the comparison defers silently.
6. `nightly.yml` — scheduled macOS and Windows build/test legs, guarded on `main` having changed since the last
   successful platform run.
7. Docs and controls — `docs/testing.md:721-736`, `docs/maintaining.md:21-22,75`,
   `tests/cmake/ci_route_controls.cmake:78-106,236-246`, `tests/cmake/workflows.cmake:82-85`.
8. Move `policy.lessons_unique` to the light lane; `docs.budgets` already runs there. Both read no platform code.

## The trap that would bite

`publish` has no `if:` of its own and needs `release-ci`; a skipped leg fails the rollup, and
`scripts/publish.sh:24-41` requires 18 archives and 6 `commit.txt` files. So a skipped macOS/Windows leg cannot
publish today — which is the property to keep, not to work around.

The only real-frontend RetroArch test lives on the macOS arm64 leg (`ci.yml:586-591`). A Linux-only PR matrix
must move it to the release gate or give it a Linux lane; it must not simply disappear from PR coverage.

## Branch protection

No change. `CI required` stays the single required context (`.github/rulesets/main.json:30-34`,
`docs/testing.md:736`). Do not add per-OS contexts.
