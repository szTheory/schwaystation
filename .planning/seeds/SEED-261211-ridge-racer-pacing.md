---
id: SEED-261211-ridge-racer-pacing
status: dormant
planted: 2026-12-11
planted_during: v0.19.0 Steam Deck smoke test
trigger_when: the next phase that touches the frame scheduler, timers or host pacing
scope: medium
audit_acknowledged:
  milestone: v4.0
  at: 2026-12-16
  status: dormant
---

# SEED-261211: Gameplay pace and response anomalies in two playable titles

## Why This Matters

Two titles reached gameplay but did not feel right on v0.19.0:

- Ridge Racer: the 3-2-1 countdown took unusually long, and race visuals repeatedly sped up and slowed down while
  the frontend overlay stayed near 50 FPS; music and effects sounded steady, and no title music was heard.
- Pool Hustler: the cue ball barely moved over several seconds while the overlay read near 50 FPS.

The overlay FPS is the frontend's presented rate, not the guest's emulated rate, so it does not establish game
speed. Phase 19's retail probe already noted a tick-rate anomaly (~0.74 tick/frame instead of 1.0) on one title;
that measurement should be checked against these observations before assuming a new cause.

## First Step

Measure, don't infer: time the Ridge Racer countdown against wall time, then compare the lap clock, the count of
distinct video frames and the audio in the same scene. For Pool Hustler, compare the guest's pad poll count and the
ball's on-screen displacement per emulated frame. A runner trace on the owner's media can answer both without
retaining commercial bytes.
