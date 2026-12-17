---
title: "Pin the remaining boundary structs and define what abi means"
status: pending
priority: P2
resolves_phase: 23
source: "v4.0 close-out, third-party SDK consumer request"
created: 2026-12-16
theme: core
---

## Goal

Make the size-tag promise in `docs/embedding.md:59` — "a program built against one header run with a library
built from another" — something the suite actually checks, and give `schway_versions.abi` a meaning.

## Context

Layout is pinned for some structs only: `schway_input` and its controller and gun variants
(`tests/api/v9.c:28-40`, `v10.c:49-104`, `v11.c:49-104`), `schway_state_options` (`v12.c:14-18`), and the disc
types (`v5.c`, `v6.c`). There is no `offsetof`/`sizeof` pin for `schway_video`, `schway_info`,
`schway_run_result`, `schway_versions`, `schway_fault`, `schway_bios_info`, `schway_exe_info`, `schway_audio`,
`schway_tty`, `schway_config`, `schway_profile` or `schway_budget`.

Every API test recompiles against the current header, so source-name and constant breakage is caught but a
mid-struct field insertion or a type change is not: it passes CI and breaks a binary built against a released
header. `schway_get_versions` reports `abi` (currently 1) and no document says what changes it; planning even
names a public `SCHWAYSTATION_ABI_VERSION` that does not exist
(`.planning/preparation/DECISIONS.md:143`).

## Acceptance Criteria

- Every boundary struct has an `offsetof`/`sizeof` pin in the API test for the version that introduced it.
- One test links a translation unit compiled against a *released* header prefix against the current library and
  exercises at least one call per pinned struct — the old-binary direction, which nothing covers today.
- `docs/embedding.md` states what `abi` means and when it changes; if the answer is "it never has and it is
  reserved", say that rather than leaving it undefined.
- `tests/cmake/api_version.cmake` keeps its name-coverage gate and the line budget stays inside 5,500.

## Binding

Bind to the first change that adds a field to a public struct, or to the first release after 1.0 — whichever
comes first. Do not land it as bookkeeping during an unrelated ship.
