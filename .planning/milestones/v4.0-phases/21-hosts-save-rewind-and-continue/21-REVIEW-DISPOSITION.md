---
phase: 21
review: 21-REVIEW.md
titles: json
findings:
  - id: WR-01
    severity: warning
    disposition: fixed
    title: "docs/testing.md documents a stale gate-budget ceiling"
  - id: WR-02
    severity: warning
    disposition: open
    title: "REWIND-01 is marked complete on a failed rewind probe, and the rewind buffer requirement is undocumented"
  - id: IN-01
    severity: info
    disposition: open
    title: "Run-ahead criterion proves correctness, not viability; docs should say so"
  - id: IN-02
    severity: info
    disposition: open
    title: "The no-alloc claim covers schway_load_state_with, but only schway_load_state is counted"
  - id: IN-03
    severity: info
    disposition: open
    title: "quality.json retains a stale workload-fingerprint assertion"
  - id: IN-04
    severity: info
    disposition: open
    title: "A continuation saved after a mid-run disc swap records an identity the loader will not use"
  - id: IN-05
    severity: info
    disposition: open
    title: "The state writer has no upper bound matching the loader's 4 MiB cap"
  - id: IN-06
    severity: info
    disposition: open
    title: "--load-state does not require the run's content to match the state's"
  - id: IN-07
    severity: info
    disposition: open
    title: "savestate = true is advertised, but serial-less homebrew discs cannot serialize through libretro"
open: 8
total: 9
recorded: 2026-12-14T00:00:00Z
---

# Phase 21: Code Review Disposition

| Finding | Severity | Disposition | Source |
|---------|----------|-------------|--------|
| WR-01 | warning | fixed | docs/testing.md gate-code paragraph and preflight command updated to the Phase 21 5,500-line ceiling |
| WR-02 | warning | open | REWIND-01 status vs the failed rewind probe; the verifier must assess the requirement, and the docs already state the evidence gap |
| IN-01 | info | open | run-ahead viability (about 52 ms of state work per presented frame) is a docs opportunity |
| IN-02 | info | open | extend the no-alloc test to the `_with` cards path if a later phase needs it |
| IN-03 | info | open | stale `ci.critical_path_s` assertion text in quality.json; superseded by the dated reason |
| IN-04 | info | open | mid-run disc-swap continuation identity is an edge case |
| IN-05 | info | open | state writer upper bound; latent drift |
| IN-06 | info | open | content/EXE identity matching for `--load-state` |
| IN-07 | info | open | serial-less homebrew disc serialization asymmetry |

Dispositions: `open` (recorded, not yet triaged), `fixed`, `skipped`, `deferred`.
