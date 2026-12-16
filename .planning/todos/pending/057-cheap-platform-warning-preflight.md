---
title: "Surface platform warning-as-error failures without a full CI round"
status: pending
priority: P2
resolves_phase: 22
source: "Phase 22 ship, runs 49405040619, 49414314577, 49424692896, 49432618152"
created: 2026-12-15
theme: ci
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
---

## Goal

Make a platform-specific warning-as-error cost minutes instead of a full pipeline, so a one-line portability fix
does not have to wait behind the `be32` lane to be validated.

## Context

Phase 22 passed local verification and code review, then needed **four** post-verification CI rounds, each a
one-line fix to a warning that macOS cannot reproduce:

| Round | Head | Failure | Fix |
|---|---|---|---|
| 1 | eb708e77 | GCC 15 `-Werror=stringop-overflow` at `test_movie.c:330`, from an array-bound parameter | declare the buffer as a pointer |
| 2 | 37022e31 | MSVC C4996 on `strncpy` in `main.c` | `schway__movie_set_stop` |
| 3 | 12c0ba0e | MSVC C4996 on `strcpy` and `strcat` in `movie.c` and the test | `memcpy`/`memset` with compile-time sizes |
| 4 | 014edd8e | MSVC C4310, `(char)0x80` truncating under signed `char` | a `"\x80"` hex escape |

Each round cancelled the in-flight run through the concurrency group and restarted a pipeline whose critical path
is `be32` at 36-48 minutes, so roughly two and a half hours of CI wall time went to four one-line fixes. The
Windows job itself failed within 4-10 minutes every time; the cost was the restart, not the detection.

The compiler also discovers these one file at a time: the build stops at the first failing translation unit, so
`movie.c`, `main.c` and `test_movie.c` each cost a separate round even though the whole set could be found in one
pass.

## Acceptance Criteria

- A warning in any platform's build is reported by something cheaper than the full matrix, or the record shows
  why it cannot be.
- The cheapest shape is preferred: a compile-only job on the Windows and GCC legs, scoped to changed files where
  the build system allows it, that completes well inside the `be32` critical path.
- A single run surfaces warnings from **every** changed translation unit, not one per round; do not let the build
  stop at the first failing file when the purpose is to enumerate warnings.
- The check names the fault it prevents (a platform warning-as-error costing a full pipeline) and stays inside
  the repository-check line budget.
- No required coverage is dropped: the full Windows build and test stay required.

## Note

A large part of this is already available: `docker run gcc:15` reproduces the GCC diagnostics exactly, and was
used during Phase 22 to confirm the `stringop-overflow` diagnosis before pushing. The gap is MSVC, which has no
macOS equivalent, and the habit of compiling only the file that failed rather than all changed files.

## Binding

Bind this to the next phase that touches CI topology, alongside todo 054.
