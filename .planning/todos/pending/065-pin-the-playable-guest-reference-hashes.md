---
title: "Pin the playable guest's frame and audio reference hashes"
status: pending
priority: P1
resolves_phase: 23
source: "v4.0 close-out, third-party SDK consumer request"
created: 2026-12-16
theme: core
---

## Goal

Make a change to the playable guest's output a deliberate, visible act instead of something that slips through.

## Context

`cmake/PlayableFixture.cmake:393` writes `reference.txt` with `frame_sha256`, `audio_sha256` and the stereo-pair
counts for `tests/fixtures/src/playable.asm`. Nothing compares those to a committed value: the four
`fixtures.playable.*` cases check self-consistency within a run and non-silence, so a timing, SPU, SIO or
scheduler change can alter the guest's frame and audio output while every test still passes.

The test card already has the right shape — `tests/testcard_pins.cmake` holds literal hashes with the comment
"a changed card changes them only together with the behaviour revision" — and the playable guest is the fixture
a third-party consumer is using as its reference program.

## Acceptance Criteria

- The pinned values live in one file beside `tests/testcard_pins.cmake`, with a comment saying what they cover
  and that they move only together with `SCHWAY__BEHAVIOUR_REVISION`.
- A test fails, naming the guest and the field, when the frame hash, audio hash or stereo-pair count changes.
- The pins are produced by the existing producer (`reference.txt`), not recomputed by hand from this code.
- The four existing `fixtures.playable.*` cases keep their current assertions; this adds a comparison, it does
  not replace one.

## Binding

Bind it to the first change that touches the scheduler, SPU, SIO or GPU timing, or to the next behaviour-revision
bump, whichever comes first — that is when the pins earn their cost.
