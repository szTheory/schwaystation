# Phase 20: Code Review Disposition

**Review:** 20-REVIEW.md (0 critical, 2 warning, 4 info)
**Date:** 2026-12-12

| # | Severity | Finding | Outcome |
|---|----------|---------|---------|
| 1 | warning | docs/embedding.md states unconditionally that a load never restores card bytes or changes generations; the cards mode does both | Fixed — the card paragraphs now distinguish ordinary states from `SCHWAY_STATE_INCLUDE_CARDS`, name the generation bump and point at saves.md |
| 2 | warning | `_Static_assert` pins `SCHWAY__STATE_OPTIONS_SIZE_FIRST` to the current `sizeof`, which would raise the minimum tag on a future append and reject released 16-byte callers | Fixed — the minimum is pinned to 16 bytes and the struct is asserted to cover it |
| 3 | info | tests/api/v12.c comment says NULL options mean defaults for size, contradicting the next assertion | Fixed — the comment now states save/load/visit default and size returns 0 |
| 4 | info | src/state.c layout comment omits the optional cards section | Fixed — the body description names the conditional cards section |
| 5 | info | docs/embedding.md v12 history bullet omits the options struct, flags and four `_with` functions | Fixed — the v12 bullet names them |
| 6 | info | `schway__state_record` takes no flags, so RECORD cannot enumerate the cards fields; six-pass symmetry holds only for VISIT | Deferred — RECORD is an internal rejection-sweep helper with no caller for a cards record; the cards tests corrupt a card byte and prove the body CRC refuses it, and the save/load/size/visit paths share one walk. Revisit only if a caller needs a cards record sweep |

No critical findings. The reviewer's own evidence run (fork, visit, record sweep, stable bytes, API 12) is green.
