---
title: "Diagnose the Ridge Racer (USA) PBP metadata refusal"
status: pending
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

## Narrowing from the documented format

`.planning/preparation/PSX-SPU-CDROM-AND-MDEC.md:196` records the format with its source (psx-spx, SCM.05): the
PBP is `"\0PBP"`, the PSISOIMG0000 header sits at 10000h, the TOC at 10800h, and — importantly — **retail files
are PGD-encrypted**.

The parser already handles that case: at `host/disc_pbp_metadata.c` the PSAR header is compared with `"PSISOIMG0000"`,
and a `"PGD"` prefix returns `SCHWAY_DISC_IMAGE_UNSUPPORTED`, which surfaces as "PBP layout is unsupported". A
retail encrypted PBP should therefore produce *that* message. It produced "metadata is invalid" instead, so the
failure is **before** the PSAR header is examined.

Everything before that point is small and fully enumerated:

1. `file_bytes >= 0x28` and `<= 1 GiB`.
2. magic is `"\0PBP"` and version is exactly `0x00010000`.
3. the eight little-endian offsets at `0x08`..`0x24` (SFO, ICON0, ICON1, PIC0, PIC1, SND0, DATA.PSP, DATA.PSAR)
   each satisfy `>= 0x28`, `<= file_bytes`, and non-decreasing order.

The leading hypothesis is (3): the loop rejects any offset below `0x28`, **including zero**. Retail tools
conventionally give an absent section the offset of the next one, but ICON1.PMF and SND0.AT3 are the two sections
most often missing, and a writer that emits `0` for them trips this check. The repository's own generator
(`tools/gen_pbp.py`) always writes real offsets, so the fixtures cannot reproduce it — parser and generator are
self-consistent, which is exactly why this has not been caught.

## Reproduced locally

The mechanism is confirmed against the repository's own fixture. `build/ci/fixtures/schwaystation-disc_boot.pbp`
has the conventional offsets `0x28, 0x3d8, 0x3d8, 0x3d8, 0x3d8, 0x3d8, 0x3d8, 0x10000`, where every absent
section (ICON1, PIC0, PIC1, SND0) points at the next one. Setting just `offsets[2]` (ICON1) to zero and probing:

```
control: schwaystation-run --probe build/ci/fixtures/schwaystation-disc_boot.pbp   -> probes normally
zeroed : schwaystation-run --probe /tmp/pbp-zero.pbp -> "input: PBP metadata is invalid"
```

That is the owner's exact message from a single field change, so a retail PBP that writes `0` for an absent
section explains the refusal completely. Treating zero as "absent" rather than "below the header" is the likely
fix; the non-decreasing rule should then apply only to the non-zero entries.

## The cheapest next diagnostic

The first 40 bytes of the PBP are magic, version and the eight offsets — no disc content, no game data. A hex dump
of just that header would name the failing field outright:

```sh
head -c 40 "Ridge Racer (USA).pbp" | xxd
```

That is safe to share privately; it cannot reveal the disc.

## What is already known locally

The Ridge Racer CHD in the staged Deck set is admitted and plays to a scripted race on v0.22.0, so the disc
content and the ISO9660/boot path are sound; the defect is confined to the PBP container. See the phase 22
verification evidence for the scripted run.

The PBP itself is **not** in the repository or the staged set: the library holds these titles as PBP, and the
staged copies were converted to BIN/CUE and CHD. The owner keeps the PBP privately for parser diagnostics.

## Acceptance Criteria

- The refusal is reproduced from a PBP the owner supplies privately, and the failing field is named (offset table
  entry, block count, sector count, or a size bound).
- Either the reader is corrected with a test built from a fixture the repository may legally hold, or the file is
  shown to be malformed and the message is improved to say which field failed.
- The repository-check fixtures manifest still holds no retail disc bytes; any new fixture is generated.
- If the reader is too strict for the format, a second retail PBP is checked to confirm the fix is general.

## Binding

Bind this to the phase that next touches the PBP or disc-admission path.
