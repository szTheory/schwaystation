# Focused Review Addendum: Disc Identity

**Reviewed:** 2026-12-04T03:13:48Z
**Scope:** `libretro/libretro.c`, `tests/libretro/host.c`
**Depth:** Deep
**Status:** Issues found

## Summary

The serialless homebrew path enables save states for the reported `PLAY.EXE` case, and keeps save states unavailable for the probe's `PSX.EXE` fallback. Two identity edge cases remain: distinct serialless discs can receive the same deterministic identity, and an explicitly configured `PSX.EXE` boot is mistaken for the fallback.

## BLOCKER Findings

### CR-01: Different serialless discs can share the same state identity

**File:** `libretro/libretro.c:301-310`
**Issue:** The digest covers only the first 16 data sectors and `probe.boot_name`. For serialless discs, two images with the same boot filename and equal leading sectors receive exactly the same digest even when their `SYSTEM.CNF`, executable, or later disc contents differ. This is an input-selection collision, not a SHA-256 collision. The new fixture builder zero-fills the image and places `SYSTEM.CNF` and the boot executable after the sampled sectors (`tests/libretro/host.c:4149-4150, 4191-4202`), so same-named variants differing there are a concrete collision. The core compares the saved identity before applying state (`src/state.h:301-320`), meaning a state from the other disc is accepted as same-disc.
**Fix:** Include content that distinguishes the bootable image (at minimum, hash the probed boot executable bytes in addition to the sectors and boot name; preferably use a documented stable disc fingerprint). Add a regression that saves on one serialless image, loads a different image with the same boot filename and first 16 sectors, and checks that unserialize rejects it without changing state.

## WARNING Findings

### WR-01: Explicit `SYSTEM.CNF` boot to `PSX.EXE` is rejected as fallback

**File:** `libretro/libretro.c:274-277`
**Issue:** The code infers that `PSX.EXE` is the no-`SYSTEM.CNF` fallback from `probe.serial` being empty and the boot name being `PSX.EXE`. The probe reports that same pair when `SYSTEM.CNF` explicitly configures `PSX.EXE` (`host/disc_probe.c:465-472` for fallback, `478-488` for configured boot), so that valid serialless configuration also has no save-state identity. The current regression covers the fallback case but not this configured case (`tests/libretro/host.c:4397-4415`).
**Fix:** Have the probe expose whether it used the fallback (or whether `SYSTEM.CNF` was present), and refuse identity only for the fallback case. Add a configured-`PSX.EXE` fixture alongside the existing no-`SYSTEM.CNF` refusal check.

---

_Reviewed by gsd-code-reviewer. No tests were run for this read-only review._

## Follow-up Fixture Diff Disposition

**Reviewed:** 2026-12-04
**Scope:** `cmake/PlayableFixture.cmake`, `tests/fixtures/playable.xml`, `tests/fixtures/manifest.txt`
**Disposition:** No new findings in these three files.

The renamed ISO member `SWAY_000.01` is a recognized project-owned synthetic serial: the probe derives `SWAY-00001` from this filename, while libretro's established identity input remains the first 16 data sectors plus the serial filename. This matches the existing synthetic identity convention in `tests/disc/fixture.c:139-150`. The previous CR-01 and WR-01 findings apply only to the discarded serialless source/test change; the current serial-required path does not take that path.

The XML member name and source agree (`SWAY_000.01` sourced from the unchanged `PLAY.EXE`); generated `SYSTEM.CNF` and the checker's expected text both boot that member (`cmake/PlayableFixture.cmake:223-230, 426-449`). The executable digest check intentionally continues to compare the copied `PLAY.EXE` source with the direct-runner executable. RetroArch's `MODE=game` path consumes this same generated CUE. The updated manifest digest matches `playable.xml` (`01b700a5c98054b0749927c00385dea7a9e3060d3dcb3656cb7999abf778b9db`); `git diff --check` was clean. No tests were run, as requested.
