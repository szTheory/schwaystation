---
phase: 23-bk2-and-pjm-import
review: 23-REVIEW.md
fix_report: 23-REVIEW-FIX.md
reviewed: 2026-12-15T21:05:00Z
updated: 2026-12-16T02:05:00Z
findings: 7
fixed: 3
open: 4
---

# Phase 23: Code Review Disposition

One row per finding in `23-REVIEW.md`. `fixed` names the commit that closed it; `open` records why
it stands.

| ID | Severity | Finding | Disposition |
|----|----------|---------|-------------|
| WR-01 | warning | Refusal assertions matched the generated fixture path, so token-named fixtures satisfied them vacuously | fixed — `5c0f14e7`: both `refused()` helpers strip the fixture path from stderr before matching |
| WR-02 | warning | `control-reset` wrote control byte 2 (lid) while asserting Reset, masked by WR-01 | fixed — `ade2455b`: byte 1 (Reset); verified byte 1 prints "Reset is unsupported" and byte 2 prints "lid" |
| WR-03 | warning | Six code comments cited `23-RESEARCH.md`, a planning ID, against the project style rule | fixed — `2dde40ed`: each now cites the external format source or `docs/runner.md` |
| IN-01 | info | "Source record i applies before frame i+1" is ambiguous about the index base | open — a wording clarification in the docs; no behaviour defect |
| IN-02 | info | Two redundant/unreachable bounds branches in the BK2 reader | open — defensive code, no defect; folding them risks removing a guard |
| IN-03 | info | BK2 record parsing treats `\|` as noise and never validates the group-delimiter count | open — a malformed record is read by token count rather than refused; not memory-unsafe |
| IN-04 | info | Only general-purpose flag bit 0 is checked for encryption; strong-encryption and local-vs-central disagreement are not | open — affects the refusal wording, not safety |

The four open findings are Info-severity and outside the `critical_warning` fix scope. They are
candidates for the seeds backlog, not phase-23 requirements.
