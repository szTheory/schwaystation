---
title: "PAL BIOS display offset and flicker, and choppy FMV intro audio"
status: pending
priority: P1
resolves_phase: null
source: "Owner Steam Deck report, 2026-12-14"
created: 2026-12-14
theme: compatibility
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Find and fix the three separate symptoms the owner saw on PAL retail content, without changing gameplay pacing:
the BIOS picture is off-centre, startup and intro video flicker, and intro audio is choppy.

## Reported observation

Owner hardware run, 2026-12-14: SchwayStation v0.20.0, RetroArch Flatpak 1.22.2, Point Blank 3 (Europe) CHD on a
Steam Deck. The core detected PAL from the disc serial. French was selected and controllable gameplay was
reached. The BIOS still flickers and looks off-centre. The intro also flickered and had choppy sound. Once
playing, motion looked smooth and sound seemed acceptable. No FPS measurement and no save-state test.

## Code findings (2026-12-14, v0.20.0 tree)

1. **Interlaced content is presented as a full progressive frame.** `src/frame.c:322-352` scans out the whole
   display area (`height = d->y2 - d->y1`, up to 480 for an interlaced area) and reports `field` and
   `interlaced`, but `libretro/libretro.c` never reads `video.interlaced` or `video.field` — the only mention is
   a comment at line 39. Each emulated frame therefore hands the frontend both fields, one of which still holds
   the previous frame's lines. A game that updates one field per frame (the BIOS boot display and FMV intros do)
   alternates fresh and stale halves at 50 Hz, which reads as flicker and combing. Progressive gameplay has no
   such split, matching the owner's "gameplay looked smooth".
2. **PAL vertical geometry is reported per frame, not up front.** `src/instance.c:508-509` fixes
   `info.width/height` at 320x240, and `libretro.c:2300-2311` only corrects geometry after the first frame whose
   scanout differs. Any PAL 256-line or 512x480 area therefore starts at 320x240 and then changes size, which can
   move the picture on the first frames and may explain part of the "off-centre" impression. The scanout width is
   `((x2 - x1) / dot_div + 2) & ~3` and reads from `start_x`/`start_y` (`src/frame.c:344-352`); nothing has been
   measured yet to show whether the BIOS display area, the display start and the frontend's 4:3 scaling agree.
3. **Audio sizing is correct, so the choppiness is not a per-frame buffer overflow.** PAL is sized at 887 stereo
   pairs (`src/internal.h:51-52`, `src/instance.c:512-520`), and `lr_audio` drains exactly that capacity. The
   intro is FMV, so the remaining candidates are the XA/CD audio stream and the MDEC frame path rather than SPU
   mixing. DEC.33 already records that the MDEC movie guest's DMA1 stall has no matching hardware capture.
4. **No existing coverage.** There is no PAL geometry, interlace-presentation or FMV-audio test, and no todo
   covers these symptoms.

## Measured with the synthetic OpenBIOS fixture (2026-12-14)

`build/ci/schwaystation-run --region {pal,ntsc-u} --bios build/ci-local-4/openbios/openbios.bin
--frames N --png N:build/pal-probe/…`, exit 0 for every capture. Scanout sizes:

| Frame | PAL | NTSC-U |
| --- | --- | --- |
| 20 | 256x240 | 256x240 |
| 60 | 640x239 | — |
| 100 | 640x239 | 640x239 |
| 200 | 640x239 | — |

Two conclusions. The display area does change size mid-boot (256x240 at the logo, 640x239 at the shell) and the
frontend is told only after the first frame that differs, exactly as finding 2 says. But 239 lines is not a PAL
defect: NTSC gives the same 640x239, so it comes from the OpenBIOS shell's own display area. OpenBIOS therefore
cannot reproduce the owner's report — its PAL and NTSC boots are geometrically identical — and the retail BIOS
and disc are required to measure the real display area. The interlace-presentation finding stays untested until
a fixture sets a 480-line interlaced area and updates one field per frame.

## Measurement plan (automation first)

- Reproduce without a Deck: run the same PAL CHD through `schwaystation-run` with `--png` at several frames
  across the BIOS boot and the intro, and compare consecutive frames to show which lines change per frame. A
  480-line scanout where only alternating 240-line halves change per frame confirms finding 1 with an artifact
  rather than an opinion.
- Capture `--hash` and `--hash-state` on the same frames to separate a presentation defect from an emulation
  defect: if the runner's own frame hash sequence is stable and the alternating-halves pattern is visible only
  in the PNGs, the fault is in how the core hands frames to a host.
- Check the BIOS boot and intro for the reported offset by measuring the first and last non-black column and row
  of the scanout against the display area's `x1`/`y1`/`start_x`/`start_y`, and compare the result with the
  frontend's 4:3 scaling of a 320x256 frame.
- For the intro audio, instrument XA sector delivery and the SPU ring under PAL for underruns; compare a PAL run
  against an NTSC fixture with the same XA stream.
- Any local RetroArch check runs in the background per the standing preference, never taking the desktop.

## Acceptance Criteria

- Each of the three symptoms has a recorded cause: presentation, geometry, or emulation, with the artifact or
  command that shows it.
- A fix carries a test that `cmake --workflow --preset ci` runs, and the existing frame and audio hashes on the
  native lanes stay byte-identical unless the change is intentionally a hash change.
- No gameplay pacing change: the fix does not alter how many emulated cycles a frame takes.
- The compatibility row for Point Blank 3 (Europe) keeps its current evidence and gains the new observation only
  when the fix is measured.

## Binding

This is not in milestone v4.0's scope. Bind it to the first phase that touches video presentation, PAL
geometry, MDEC or XA audio; if none is planned soon, it is a candidate for a small compatibility phase after
Phase 23. Do not fold it into Phase 22 (movies) — that phase changes the runner's CLI and text formats, not the
video path.
