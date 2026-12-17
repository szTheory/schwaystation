---
title: "State whether one instance may be used from several host threads"
status: pending
priority: P3
resolves_phase: 23
source: "v4.0 close-out, embedder compatibility review"
created: 2026-12-16
theme: core
---

## Goal

Give an embedder a definite answer to "may two of my threads call this instance?" instead of leaving it to
guesswork.

## Context

`docs/embedding.md:4` says the core starts no threads and that two instances share nothing, which tells an
embedder about cross-instance safety but not about a single instance used concurrently. No test covers the
question. Every other guarantee in that document is precise, so the silence reads as an omission rather than a
deliberate "unsupported".

## Acceptance Criteria

- `docs/embedding.md` states plainly whether a single instance may be called concurrently, and if not, which
  calls may interleave with which.
- If the answer is "no, and it is not supported", that is a complete outcome — no test is needed for an
  unsupported guarantee.
- If the answer is "yes" for any subset, a test proves it, and the answer names what the caller must
  serialise.

## Binding

Bind to the first change that adds host-facing concurrency (a threaded libretro host, a streaming API), or to
any embedder question about it. Do not invent a threading model the project does not want.
