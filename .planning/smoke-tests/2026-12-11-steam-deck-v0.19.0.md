---
title: Steam Deck smoke test, v0.19.0
date: 2026-12-11
source: owner observation
frontend: ES-DE + RetroArch Flatpak
core: schwaystation_libretro (v0.19.0 release archive)
config: full boot, PAL SCPH-5502 BIOS
media: PAL titles as European CHD; the three load failures as USA PBP
status: owner smoke observations, not compatibility predicates
---

# Steam Deck smoke test, v0.19.0

Owner-observed behavior on one shared-core session. These are smoke observations for triage; they are not the
measured predicates that `docs/compatibility.md` records. No commercial bytes, clips, logs or private paths are
retained in this repository.

## Playable

| Title | Observed | Notes |
|---|---|---|
| Point Blank 3 (Europe) | Boot, language selector, intro FMV, playable round (French) | D-pad aimed and A fired with a standard pad. BIOS logos clipped at the bottom; title screen clipped and flashing black. |
| Revolution X (Europe) | First shooting scene; cursor moved, hits registered, score increased | Title screen off-center; mostly responsive with occasional slowdown. |
| Ridge Racer (Europe) | Galaxian loader, title, onto the track | BIOS off-center, flickery, sluggish; 3-2-1 countdown unusually long; race visuals sped up and slowed despite a ~50 FPS overlay; music/effects steady; no title music heard. |
| Pool Hustler (Europe) | Title and menu; table centered | Title/menu clipped at the bottom; the cue ball barely moved over several seconds at ~50 FPS. |

## Loaded, gameplay not reached

| Title | Observed | Notes |
|---|---|---|
| Magical Drop III, Disc 1 (Europe) | Stuck on the loading screen at the 89 s check | Core logged repeated `runtime state=execution-stop reason=budget`. Cause unconfirmed. |
| Frogger (Europe) | Boot, then a nearly black screen for the 10 s capture while audio continued | Audio reported garbled. |
| Actua Pool, launched from `Pool Shark (Europe).chd` | BIOS slower and further off-center; Mirage logo cut off at the bottom | Quit after a prolonged loading screen, before gameplay. |

## Immediate content-load failures

Final Fantasy VII (USA), Castlevania: Symphony of the Night (USA) and Ape Escape (USA), all PBP, returned to
ES-DE before any visible boot. RetroArch logged `Failed to load content` and unloaded the core; no more specific
reason was logged. The European CHD variants of these titles were not tested in this pass.

## Classification for triage

- **Display crop / offset:** BIOS and title clipping, off-center presentation, the flashing title. Strongest
  signal: the BIOS itself is clipped across several titles, which points at the core's display-area crop rather
  than per-game behavior. Extends `SEED-261209-display-offset`.
- **Load refusal:** the three PBPs. The core's PBP reader has specific refusal messages, but the libretro load path
  drops them, so only RetroArch's generic message reaches the log. `SEED-261211-pbp-refusal-reason`.
- **CD streaming stalls:** Magical Drop III (repeated budget stops) and Actua Pool (prolonged loading).
  `SEED-261211-deck-cd-stalls`.
- **Black picture with audio:** Frogger. Distinct from the stalls; could be display enable or scanout.
  `SEED-261211-frogger-black-audio`.
- **Pacing / response:** Ridge Racer's countdown and speed swings, Pool Hustler's slow cue ball.
  `SEED-261211-ridge-racer-pacing`.

## Privacy

The owner retains private clips for all PAL cases except Magical Drop III; the Ridge Racer and Frogger clips carry
audio. Those clips, the ROMs, the BIOS and unredacted logs stay local and out of Git and public issues.
