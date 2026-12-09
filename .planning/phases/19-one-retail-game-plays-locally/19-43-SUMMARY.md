---
phase: 19-one-retail-game-plays-locally
plan: "43"
subsystem: testing
tags: [retroarch, local-only, prelaunch]
requires:
  - phase: 19-38
    provides: "Bounded diagnostic disposition before any further retail input use"
provides:
  - "Owned-fixture and private-config offline preflight"
  - "Verified project-local RetroArch process and specific CUA attachment blocker"
affects: [RETAIL-01, COMPAT-04, 19-07]
actuals:
  tokens: null
  tasks: 1
  commits: 0
runtime-model: "Codex / GPT-6 (exact deployed model ID unavailable); OpenGSD 1.24.0; adaptive profile configured: light gpt-6-luna/xhigh, standard gpt-6-luna/xhigh, heavy gpt-6.2-sol/high"
key-files:
  created:
    - .planning/phases/19-one-retail-game-plays-locally/19-43-SUMMARY.md
  modified:
    - .planning/STATE.md
key-decisions:
  - "Do not access retail media until the owned fixture proves attributable launch, input, visual observation, and audible output."
  - "The owner's built-in speakers are present; shell device enumeration is not evidence otherwise."
  - "Never use or alter the running installed RetroArch instance for this isolated check."
requirements-completed: []
coverage:
  - id: P43-offline-preflight
    description: "The candidate core, CHD capability, private session paths, owned fixture, and OpenBIOS preflight passed."
    requirement: RETAIL-01
    verification:
      kind: integration
      ref: "session.py --preflight; exit 0; P43 status=preflight_pass"
      status: pass
    human_judgment: false
  - id: P43-owned-observation-route
    description: "The agent opened the project copy through Finder and verified its executable path, but CUA could not attach; no fixture or audio route test occurred."
    requirement: RETAIL-01
    verification:
      kind: automated_ui
      ref: "Activity Monitor confirmed the Finder-opened project executable and later showed it terminated after normal Quit; CUA getApp failed by ID/name and path lookup still resolved the old installed-app ID after `lsregister -u <project app>` and `lsregister -f <project app>` (both exit 0)"
      status: unknown
    human_judgment: false
  - id: RETAIL-01-acceptance
    description: "Same-session retail gameplay acceptance remains incomplete."
    requirement: RETAIL-01
    verification:
      kind: other
      ref: "P43 stopped before retail input access because the owned-fixture observation route could not be established."
      status: unknown
    human_judgment: false
  - id: COMPAT-04-acceptance
    description: "Exact-scope compatibility remains unknown pending retail acceptance."
    requirement: COMPAT-04
    verification:
      kind: other
      ref: "No retail session or compatibility projection was produced."
      status: unknown
    human_judgment: false
duration: "The read-only CUA and RetroArch control-route review completed; no fixture or retail session ran."
completed: 2026-12-07
status: halted
---

# Phase 19 Plan 43: Isolated RetroArch Control Blocker

**The agent opened the project-local RetroArch copy and verified its process, but CUA still cannot attach. No fixture or retail content was loaded.**

## Readiness and checks

Plan 19-38 did not establish a comparable post-RFE execution window, so its `ram_retired=no` result remains inconclusive. P43 found no independently reviewed core fix or new execution class relevant to the Sony-logo stall. The native candidate, CHD support, generated owned playable fixture, pinned OpenBIOS, and private task configuration passed offline preflight.

The isolated app bundle has a valid executable and universal `x86_64`/`arm64` slices. To avoid collision with the installed RetroArch bundle identity, the ignored project copy was assigned a distinct local bundle ID and ad-hoc signed. The private app signature and configuration passed validation. Background Launch Services attempts returned `kLSNoExecutableErr` (-10827), although the executable exists:

| Check | Result |
|---|---|
| `session.py --preflight` | Exit 0; `P43|status=preflight_pass` |
| App executable, architecture and signature | Present, universal, launchable, and signature verification exit 0 |
| `/usr/bin/open -n -g -a <project copy> --args ...` with only the owned fixture | Exit 1; macOS returned `kLSNoExecutableErr` (-10827) although the executable exists |
| `NSWorkspaceOpenConfiguration` launch through the private helper | Exit 1; `NSCocoaErrorDomain` 259 with the same underlying -10827 |
| Direct executable launch through the bounded private session | Exit 1; the process exited before the liveness check; no project-app PID was retained |
| Owner-reported GUI open | The app opened; the process was later independently identified as the project copy |
| Exact project-app identity check | Activity Monitor showed `RetroArch Local` running from the project bundle; the private helper returned `identity=exact_bundle` |
| Agent Finder launch | Activity Monitor verified a live `RetroArch Local` process from the project bundle |
| Per-user Launch Services refresh | `lsregister -u <project app>` exit 0, then `lsregister -f <project app>` exit 0; CUA still resolved the old ID |
| CUA attach by bundle ID, display name, and path | ID/name returned invalid-app errors; path lookup still resolved the old installed-app ID |
| Project-app close and reap | Activity Monitor normal Quit showed the verified project process as terminated; the installed app was untouched |

The owner was right that the isolated app opens. In this continuation, I opened the project copy through Finder, and Activity Monitor verified a live process from the project bundle. CUA still could not bind by bundle ID or display name, and path lookup continued to report the installed app's old ID after refreshing only the project copy's per-user Launch Services registration. The Finder-launched process was normally quit and Activity Monitor showed it as terminated. A distinct installed RetroArch process was left untouched. No private P43 config or fixture was shown loaded. Phase 18 Plan 18-06 also recorded a separate local startup failure before core startup.

The owner confirms the Mac laptop has built-in speakers. No fixture session reached input, visual, or audio-output checks, so those predicates remain unknown. Empty shell device inventories are not evidence that speaker hardware is absent.

## Cleanup and data boundary

All launch helpers exited, the exact project process was closed and confirmed terminated, raw launch logs and stale PID markers were removed, and the ignored task directory remains available for resuming. Its private config, OpenBIOS copy, helper source, and local app copy remain ignored. The installed RetroArch app was preserved.

No `.env.local` or owner-supplied BIOS/disc bytes were read. No retail command ran, no gameplay/input/picture/audio predicate was claimed, and no compatibility evidence or projection was created. `RETAIL-01` remains incomplete, `COMPAT-04` remains unknown, and Plan 19-07 remains gated.

## Control-route assessment

A read-only fan-out confirmed that the current macOS CUA API accepts app name, path, or bundle ID, but exposes no PID/window selector. Its inventory returned duplicate entries for the isolated and installed app IDs, conflicting running flags, and zero window records; binding the isolated app by its exact ID still returned `Invalid app`. The shell's Launch Services dump reported `Path: NOT FOUND`, so it did not provide a usable view of the user's GUI registration database. No global Launch Services reset or further registration change was attempted.

After session recovery, a fresh CUA inventory still listed separate installed and project-local RetroArch entries, both with `isRunning=false`. No app was launched during this check. Desktop-control plugin discovery returned no native macOS integration that could bind the project app.

After refreshing the CUA documentation, binding the exact project-local bundle ID again returned `Invalid app`. The private owned-fixture preflight still passes (`fixture=owned`, `config=private`, `audio=coreaudio`). A read-only preflight for a temporary native automation helper returned `Accessibility=false` and `Screen Recording=false`; it triggered no OS prompt and its scratch directory was removed. The owner authorized the fallback, and the subsequent System Settings inspection found the relevant Codex Computer Use and Terminal grants already enabled.

The owner authorized the native fallback. System Settings showed Accessibility and Screen Recording already enabled for Codex Computer Use and Terminal, and Automation enabled for Terminal to control System Events; no permissions were changed. However, the workspace shell and Node command runners both lack the interactive Launch Services session (`osascript` returned -10827), and the CUA host explicitly refused Terminal control for safety. No app was launched. The remaining blocker is host-side process/window binding or another supported desktop-control route.

The copied RetroArch build is 1.22.2. Its UDP network-control code has no configurable loopback bind address and its command map does not provide the content-load and gamepad-input controls this plan needs ([1.22.2 implementation](https://raw.githubusercontent.com/libretro/RetroArch/v1.22.2/command.c), [1.22.2 command map](https://raw.githubusercontent.com/libretro/RetroArch/v1.22.2/command.h)). The current [network-control documentation](https://docs.libretro.com/development/retroarch/network-control-interface/) describes later capabilities and does not make that older build a safe substitute. Do not enable the UDP interface for this test.

No app was launched, no fixture was loaded into RetroArch, and no owner-supplied BIOS or retail media bytes were read. The offline preflight only checked the owned fixture and private profile; the existing P43 prelaunch stop remains in force.

## Resumed 2026-12-08: the CUA blocker did not reproduce

A later session with a different host disproved the recorded blocker. The project-local RetroArch launches from the shell, its window is capturable by CGWindowID while backgrounded, and scheduled input is delivered by the project's own CI path (`verify.py schedule-bsv` patches a neutral BSV; `--play-replay` plays it) with no focus and no CUA. The owned-fixture preflight, launch, scheduled Cross input, video/audio recording and reap all passed.

The retail boot then reproduced the Sony-logo stall with both the retail disc and the owned disc, so the disc was not the cause. A device-filtered trace showed the BIOS writes SeekL (15h) while SetLoc's INT3 is still pending; the core's command latch required an empty interrupt queue, so the write was dropped. That is fixed in `d1b367c5` (`src/cdrom.c`, a regression in `tests/cdrom/model.c`, and `docs/hardware/cdrom.md`); the focused cdrom/disc/libretro suites pass (114 tests).

After the fix the retail disc passes the license check and reaches the PlayStation logo. The BIOS then reads the license sectors, issues Pause, gets the disc ID (`SCEE`), walks the ISO directory, and drops into the kernel idle loop with no further CD-ROM commands. That post-GetID wait is the next seam. `RETAIL-01` and `COMPAT-04` remain open and Plan 19-07 remains gated.

## Next step

Plan the post-GetID repair: find what the retail BIOS waits for after Pause/GetID and the ISO-directory walk (drive status, memory-card/pad probe, or a missing completion), reproduce it with owned media where possible, and land the fix with a regression. Do not re-run the CUA route; it is not needed. Retail paths do not need to be sent again.

## Status note

Frontmatter `status: halted` (a designed stop, not an incomplete plan): this plan's objective explicitly allowed recording the specific gap and leaving phase verification gated, which is what happened. GSD treats a `halted` summary as a completion record whose dependents are blocked — so the gated 19-07 review/verify stays blocked by this halt until retail acceptance passes, while the follow-up repair plan (19-44) continues from the recorded evidence without re-running this plan.
