# Phase 20: Deterministic save state format and visitor - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-11
**Phase:** 20-deterministic-save-state-format-and-visitor
**Areas discussed:** Public state options API, Header format and behaviour revision, Visitor coverage, Cards-included mode, Disc identity override, Fork determinism test, Format bump and ratchet, Documentation and decision records

Method: five advisors researched one decision area each against the code and the preparation pack; one adversarial
reviewer then attacked the synthesis against the real files. The owner's standing autonomous-discuss authorization
(`.planning/AUTONOMOUS.md`) was followed: recommendations were accepted without a separate confirmation prompt.

---

## Public state options API

| Option | Description | Selected |
|--------|-------------|----------|
| Size-tagged `schway_state_options` plus a `_with` family | Matches DEC.75; one struct carries both modes; existing functions delegate with NULL | ✓ |
| Dedicated `_cards` functions | Explicit names, but one pair per future mode and no composition | |
| Create-time flag in `schway_config` | No new functions, but every save on the instance becomes cards-included and libretro rewind cost rises | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** Adversarial pass required fixing the v11 API pin, adding `abi.api_v12`, and defining invalid-option returns.

---

## Header format and behaviour revision

| Option | Description | Selected |
|--------|-------------|----------|
| Distinct u32 behaviour revision; format changes only on layout, behaviour on emulation | Matches the documented meanings; precise refusal reason; header 24 bytes | ✓ |
| Keep one number (format equals behaviour) | No layout change now, but every accuracy fix rejects saves as wrong format | |
| Distinct field, informational only | Old saves survive, but the field has no teeth and cannot refuse a real mismatch | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** Behaviour revision stays 21 because the body and body hash do not change; format goes to 22. A behaviour mismatch returns the new append-only status 15 rather than reusing the format status, so phase 22 movies can name the reason.

---

## Visitor coverage

| Option | Description | Selected |
|--------|-------------|----------|
| Visit the whole header then the body, CRC visited as zero | Satisfies every field in WRITE order; host recomputes the CRC; one documented exception | ✓ |
| Body only, whole header documented as framing | No contract change, but leaves the literal requirement unmet | |
| Identity, body, then total and CRC last | Visits every word but breaks WRITE order | |
| Buffer-based visit variant | Can include a real CRC, but adds a second walk that can drift | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** `fixed()` cannot visit, so the header needs an explicit VISIT branch. RECORD keeps per-byte magic records so the rejection sweep keeps all eight magic probes.

---

## Cards-included mode

| Option | Description | Selected |
|--------|-------------|----------|
| Two primary cards, bytes plus fresh bits, conditional section | Fits the ceiling with ~174 KB headroom; matches STATE-04 wording; TAS-faithful flag byte | ✓ |
| All eight multitap sockets | Complete coverage, but ~612 KB over the settled ceiling and reopens DEC.96 | |
| Bytes only, no fresh bits | Literal minimum, but a TAS rewinding across a first card write can see a different flag byte | |
| Separate cards walk | Append-only, but two walks can drift, defeating STATE-05 | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** Cards format carries the high bit so a cross-mode load is named `ERR_STATE_VERSION`. A cards-mode load bumps both primary generations so hosts persist the restored image. Adversarial pass corrected the size arithmetic to ordinary plus 262,152 and required the generation bump.

---

## Disc identity override

| Option | Description | Selected |
|--------|-------------|----------|
| Load flag `SCHWAY_STATE_LOAD_IGNORE_DISC`; keep the receiver's identity | Matches DEC.63; the next save writes the true identity, so a real mismatch is never masked | ✓ |
| Adopt the saved identity | Preserves provenance, but the instance claims a disc it is not reading | |
| Per-call identity pointer | Can assert an identity, but lets a host mask a real mismatch | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** Both existing disc checks are gated by the flag; APPLY already never adopts the saved identity.

---

## Fork determinism test

| Option | Description | Selected |
|--------|-------------|----------|
| Three oracles every frame: frame hash, per-frame PCM, body bytes | Exactly matches STATE-01; names the first divergent frame and oracle | ✓ |
| Frame and audio every frame, state bytes at the endpoints | Cheaper, but a serialized divergence can hide | |
| Endpoint-only | Cheapest and already exists, but does not compare every frame | |
| State bytes only | Cannot catch an omitted field because both instances omit it | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** No-content fork in `tests/core`, SPU fork in `tests/fixtures`, cards fork in the cards test; CD-ROM and MDEC continuation already covered by their device models. Adversarial pass found the disc fork infeasible in `boot_tests.c` and removed it. No public state-hash API.

---

## Format bump and ratchet

| Option | Description | Selected |
|--------|-------------|----------|
| Bump to 22 and reject older states | Honest version signal, no shim, matches the 20-to-21 precedent | ✓ |
| Keep 21 and accept a compatible append | Two layouts behind one version; a compatibility shim no consumer needs | |
| Bump to 22 and accept 21 on load | Largest surface for a contract never published as stable | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** `state.bytes` is updated from a local producer measurement and confirmed by the hosted preflight, never derived. `size.wasm` must be re-measured from the hosted WASI producer in the same phase. One state metric only.

---

## Documentation and decision records

| Option | Description | Selected |
|--------|-------------|----------|
| Amend DEC.62 and DEC.67 and update the preparation doc | Records STATE-04 as the new evidence for an explicit cards mode | ✓ |
| Leave the decision record unchanged | Contradicts the settled-choice rule and leaves a stale policy line | |

**User's choice:** Accepted recommendation (autonomous discuss authorization).
**Notes:** Ordinary states still exclude card bytes; only the explicit mode includes the two primary cards.

---

## Claude's Discretion

- Exact fork frame counts and the SPU fork point, tuned to the fixture command schedule within the plan budget.
- Docs and status-string wording.

## Decided autonomously

[auto] [Fork test] — Q: "Which helper produces the per-frame frame hash?" → Selected: "the existing frame_hash helper in tests/core/test_state.c, which reads VRAM" (reversible technical — decided autonomously: a test-local helper change is cheap to undo)
[auto] [Fork test] — Q: "Where do the per-frame oracles live?" → Selected: "one static helper per test file, no shared library" (reversible technical — decided autonomously: a local refactor is cheap to undo)
[auto] [API] — Q: "What does schway_state_size_with return for invalid options?" → Selected: "0, because its return type is size_t" (reversible technical — decided autonomously: a return-value convention in one function is cheap to change)
[auto] [Cards] — Q: "Are card generations serialized?" → Selected: "no; they are host metadata, bumped on a cards-mode load" (reversible technical — decided autonomously: a host-visible counter rule is cheap to adjust before release)
[auto] [Tests] — Q: "How are per-frame audio bytes compared?" → Selected: "raw PCM pairs, 4 little-endian bytes per pair, never host-endian integers" (reversible technical — decided autonomously: a comparison detail inside one test is cheap to change)

## Deferred Ideas

- Multitap socket mask or all eight card sockets in the cards mode.
- A public `schway_state_hash`.
- A header CRC.
- A runner `--state-cards` flag and other host CLI surface.
