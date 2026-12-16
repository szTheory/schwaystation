---
title: "Diagnose the Ridge Racer (USA) PBP metadata refusal"
status: completed
priority: P2
resolves_phase: 22
source: "Owner Steam Deck test, 2026-12-15, v0.22.0"
created: 2026-12-15
theme: disc
---

## Goal

Explain why a retail PBP is refused at content load and decide whether the file is malformed or the reader is
stricter than the format requires. Until then the refusal is recorded as a known admission failure.

## Known admission failure

The owner's Deck report: the regular Ridge Racer entry selected the USA PBP and exited at content load with
**"PBP metadata is invalid."** The owner reproduced the same refusal with the same file on **v0.20.0 and v0.22.0**,
so this predates phase 22 and is not a regression from the movie work. The same disc staged as a 14-track CHD is
admitted as NTSC-U and plays; the BIN/CUE is also admitted.

That message is `host/disc_pbp.c:156`, reached when `schway__disc_pbp_metadata_parse` returns a status that is
neither OK nor `SCHWAY_DISC_IMAGE_UNSUPPORTED` (the unsupported case has its own message, "PBP layout is
unsupported"). So a field failed validation rather than the layout being unrecognised.

## Owner evidence: the header is valid, both size fields fail

The owner inspected the actual file and reports: valid `"\0PBP"` magic, version `0x00010000`, eight **nonzero,
in-bounds, nondecreasing** offsets, and `DATA.PSAR` beginning with `PSISOIMG0000`. Both size comparisons in
`host/disc_pbp_metadata.c` fail — the field at `PSAR + 0x0C` against `EOF - psar_offset`, and the field at
`PSAR + 0x10` against `EOF - 0x6420`.

That **falsifies the earlier zero-offset hypothesis** recorded in this file: the offsets are all nonzero and
ordered, so the header loop is not the cause, and the earlier local reproduction of the message by zeroing
`offsets[2]` was a real way to reach the message but not this file's path. The file is also unencrypted
(`PSISOIMG0000`, not `PGD`), so the `SCHWAY_DISC_IMAGE_UNSUPPORTED` branch is correctly not taken.

## What the two fields actually are (verified)

Source: psx-spx, *CDROM File Formats*, PBP section (SCM.05 in `.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md`).
The table gives, with the PSISOIMG0000 magic at file offset `0x10000`:

| Offset from magic | Table text | Example |
|---|---|---|
| `+0x000` | `ID "PSISOIMG0000"` | |
| `+0x00C` | `PBP Size-10000h` | `144740h` |
| `+0x010` | `PBP Size-6420h (???)` | `14E320h` |
| `+0x400` | Game ID | `"_SCUS_94476"` |
| `+0x800` | TOC list, `0Ah` per entry, `A00h` bytes | |
| `+0x4000` | Sector list, `20h` per entry | |
| `+0x100000` | Deflated sectors, `9300h` after decompression | |

Both fields are **file size minus a fixed constant**, not sizes of the PSAR: `0x10000 + 0x144740 = 0x154740`,
which the same table lists as end of file, and `0x154740 - 0x6420 = 0x14E320`. The page marks the second field's
purpose `(???)` outright, and gives no meaning for the constant `0x6420` anywhere else. It is not a PSAR header
size: the documented layout puts the compressed sectors at `+0x100000`, and our constants already match that.

So the two checks assert values that are **tool-specific, not format invariants**:

- `PSAR + 0x0C` is compared against `EOF - psar_offset` (the *actual* DATA.PSAR offset from the PBP header), while
  the documented field is `EOF - 0x10000` (a constant). The two agree only when the file's PSAR happens to start
  at `0x10000`, which is true for the repository fixture and for the page's examples, and not guaranteed.
- `PSAR + 0x10` is compared against `EOF - 0x6420`, which does match the documented expression — so the owner's
  file deviates from the page's example too, consistent with the field being marked unknown.

## Applied: the size checks are relaxed

The two comparisons are gone. `host/disc_pbp_metadata.c` now enforces only the bounds (`psar_offset <=
file_bytes`, `file_bytes >= 0x6420`) and the positional layout, with the reasoning cited in the comment. Nothing
downstream read either word, so no other code changed.

Covered by tests in `tests/disc/pbp.c`:

- `disc.image.pbp_metadata` copies the valid fixture, sets `PSAR + 0x0C` to `0xBEEF` and `PSAR + 0x10` to
  `0xDEADBEEF`, and requires the same mapping. Verified as a real control: restoring the old comparison makes it
  fail with `varied PSAR size words returned 4` (BAD_IMAGE).
- `disc.image.pbp_bounds` gains "last track beyond one", which writes BCD `0x14` into A1 — the shape of the
  owner's file, one data track plus thirteen audio tracks — and requires `SCHWAY_DISC_IMAGE_UNSUPPORTED`.
- The existing "additional track", overlapping/nonmonotonic block, out-of-file extent and truncated block table
  cases are unchanged and still pass, so the bounds and index checks are preserved.

## Remaining blocker: the single-track limit

Relaxing the size checks is necessary but not sufficient. The TOC loop requires `A0` first track 1, `A1` last
track 1, exactly one track record, and a final `first_track == 1 && last_track == 1`; a 14-track disc returns
`SCHWAY_DISC_IMAGE_UNSUPPORTED` at the `A1` check. That is now the *explicit* result the owner will see, which is
the correct behaviour until multi-track PBP is implemented: the container is understood, the disc is simply more
than this reader supports.

## Fix direction for multi-track (not applied)

Stop treating either field as a hard admission invariant. Everything the reader actually needs is already
positional and confirmed: the PSAR offset from the PBP header, the TOC at `+0x800`, the sector list at `+0x4000`
and the data at `+0x100000`. At most, a mismatch on those two fields should be informational, because their
meaning is not established for files produced by other tools. Any change here needs a fixture whose two fields are
deliberately unlike the repository generator's, so the regression is covered.

## What is already known locally

The Ridge Racer CHD in the staged Deck set is admitted and plays to a scripted race on v0.22.0, so the disc
content and the ISO9660/boot path are sound; the defect is confined to the PBP container. See the phase 22
verification evidence for the scripted run.

The PBP itself is **not** in the repository or the staged set: the library holds these titles as PBP, and the
staged copies were converted to BIN/CUE and CHD. The owner keeps the PBP privately for parser diagnostics.

## Acceptance Criteria

- The two size checks are reworked so a file whose `PSAR + 0x0C` and `PSAR + 0x10` follow a different tool's
  convention is still admitted, since psx-spx marks the second field's purpose `(???)` and neither is a stated
  invariant.
- A generated fixture carries deliberately nonstandard values in both fields, so the regression is covered without
  any retail bytes. The repository-check fixtures manifest still holds no retail disc bytes.
- The owner's file is admitted and reaches the same TOC and sector layout the CHD route uses, or the record shows
  why the file is genuinely malformed instead.
- The change is checked against a second PBP produced by a different tool, so the fix is general rather than
  tailored to one file.
- The error message names the failing field whenever admission is still refused, so the next report is decisive
  without a hex dump.

## Binding

Bind this to the phase that next touches the PBP or disc-admission path.

## Outcome (2026-12-16)

Landed as PR #71, squash `8aaa72a2`. The two size-word comparisons are gone; admission now depends on the
bounds and the positional layout only. Covered by `disc.image.pbp_metadata` (a valid fixture with both words set
to other values must map identically, and restoring the comparison makes it fail) and `disc.image.pbp_bounds`
(a TOC whose A1 advertises BCD 14 returns UNSUPPORTED).

**The owner's 14-track file is still refused**, now correctly: `SCHWAY_DISC_IMAGE_UNSUPPORTED` at the A1
single-track check rather than a misleading metadata error. Admitting it is multi-track support, tracked
separately as todo 059.
