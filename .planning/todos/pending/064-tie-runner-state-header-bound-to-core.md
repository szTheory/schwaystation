---
title: "Tie the runner's state-header bound to the core's constant"
status: pending
priority: P1
resolves_phase: 23
source: "v4.0 milestone audit, integration check WARNING 2"
created: 2026-12-16
theme: core
---

## Goal

Make it impossible for the runner's state hash boundary and the core's state header to drift apart without a
test failing.

## Context

`runner/main.c:1841` defines `STATE_HEADER_SIZE 24u` and hashes `buf + STATE_HEADER_SIZE`
(`runner/main.c:1849-1871`). The core's source of truth is `src/state.h:24`
`SCHWAY__STATE_HEADER_SIZE 24u`. The production runner target has no `src/` include path
(`runner/CMakeLists.txt:33-39`), so the value is a hand copy.

They agree today, and phase 20 updated the copy when the header moved from 20 to 24 bytes. But nothing ties
them: a future header change would make `--hash-state` and the movie trailer's `state=` hash cover different
bytes, while record/replay tests still pass because they compare within one build. It is the only coupling in
the state-hash path that is not derived from the phase-20 visitor walk.

## Acceptance Criteria

- A test fails if the runner's boundary and `SCHWAY__STATE_HEADER_SIZE` ever disagree, and it fails for the
  right reason (a named assertion, not a hash mismatch three layers away).
- The public header stays unchanged; `SCHWAY__STATE_HEADER_SIZE` is internal and must not become API.
- The chosen mechanism either gives the runner target the internal include path or exports the value through
  an existing generated header — whichever adds fewer lines and no new dependency.
- The full `ci` workflow stays green and `docs.budgets` is unchanged.

## Binding

Small, self-contained, and independent of any milestone. Bind it to the first change that touches the state
header or the runner's hash path; do not fold it into an unrelated ship.
