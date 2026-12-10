# Retail acceptance evidence — Phase 19, Plan 19-43

- **Date:** 2026-12-09
- **Title:** Point Blank 3 (Europe) (En,Fr,De,Es,It)
- **Region:** PAL (Europe)
- **Media:** CHD
- **Profile:** SCPH-5502 PAL machine profile, BIOS `scph5502.bin`, full boot (no fast boot, no injected state)
- **Frontend:** project-local RetroArch 1.22.2, private session config, coreaudio output, normal content load
- **Session:** one bounded local observation: a no-input seed, a scheduled-input replay, and a no-fire control
  replay, all on the same core and media, with every frontend write path inside the private task directory

## Predicates

| Predicate | Result | Basis |
|---|---|---|
| `gameplay` | **yes** | The scheduled replay reaches the first shooting stage and, at the compared frame, the Dr. Don card stage with its timer, hearts and target. Menus and briefings were passed through, not counted. |
| `input_change` | **yes** | The same schedule with the two Cross fire events removed produces a different picture at the compared stage frame. The only difference between the runs is the fire input. |
| `picture_motion` | **yes** | Two frames 200 frames apart inside the stage differ. |
| `audible_game_audio` | **yes** | The recorded frontend audio during the stage is non-silent, changes between stage frames, and differs from the no-fire control. The audio route was the real coreaudio output, not a null or dummy driver. |

## Scope and limits

- This result covers only the title, region, media, profile, BIOS revision and frontend named above.
- Every other title, region, media format, board profile and BIOS combination remains **unknown**.
- libretro remains **experimental**; this one-title result does not pass any required capability row.
- The serial, rcheevos MD5 and track SHA-1 were not validated against a pinned public source, so they are omitted
  rather than guessed.
- Nothing commercial was retained: no screenshot, recording, RAM, save, state, trace, BIOS or disc byte, and no
  private path or file name. The recordings and captures were removed after the comparison.
- The owner separately observed the game running and played it live through the same frontend before the
  controlled session; that smoke observation is not counted as one of the four measured predicates.

## Reproduce (local only)

The private harness lives under the git-ignored `build/phase19-retroarch-isolated/p19-43-retail/` and reads the
owner's BIOS and disc from process-local values supplied by a shell wrapper. It is not part of CI and takes no
commercial input there.
