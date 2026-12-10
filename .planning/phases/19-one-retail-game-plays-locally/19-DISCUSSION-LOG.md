# Phase 19: One retail game plays locally - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-04
**Phase:** 19-one-retail-game-plays-locally
**Areas discussed:** retail title, local evidence boundary, boot diagnosis, CI efficiency

---

## Retail title

| Option | Description | Selected |
|--------|-------------|----------|
| Castlevania: Symphony of the Night (Europe) | Owner-selected first retail baseline | ✓ |
| Another title from the later smoke list | Defer until the baseline is playable | |

**User's choice:** Castlevania: Symphony of the Night (Europe).
**Notes:** The title is already available locally with the owner's retail BIOS and disc. Local paths and personal
identifiers are excluded from repository artifacts.

## Evidence and data boundary

| Option | Description | Selected |
|--------|-------------|----------|
| Include retail assets or captures in repository/CI | Would violate the asset policy | |
| Keep commercial material local and retain only allowed identity facts and predicates | Exact profile/media scope with measured results | ✓ |

**User's choice:** Keep BIOS, disc, paths and captures local; record only allowed evidence.
**Notes:** One title does not clear other compatibility rows or the experimental status.

## Boot and RetroArch diagnosis

| Option | Description | Selected |
|--------|-------------|----------|
| Assume the black frame is a display or RetroArch issue | No, video callbacks are valid and pixel output is black | |
| Investigate the first bus fault, while confirming the selected RetroArch hotkey | ✓ |

**User's choice:** Use the available diagnostics to get useful emulator signal and raise compatibility.
**Notes:** DEV0 absent-device behavior remains unproven; no value is guessed. The current menu binding is F1 with
Right Control as the hotkey modifier. No RetroArch configuration was changed.

## CI efficiency

| Option | Description | Selected |
|--------|-------------|----------|
| Keep repeating a full Main matrix after an identical green PR tree | Measured redundant work | |
| Add a fail-closed exact-tree fast path while preserving PR and Release gates | Agent recommendation grounded in Phase 18 evidence | ✓ |

**User's choice:** Follow the recommendation and preserve quality and full required coverage.
**Notes:** Any uncertainty about tree identity or required PR status must fall back to the full Main matrix.

## the agent's Discretion

The agent may choose the implementation details, smallest valid test seam, and local diagnostic steps that
preserve the stated evidence and asset boundaries.

## Deferred Ideas

The remaining owner-local smoke-test candidates are listed in PRODUCT-ROADMAP.md. They are not Phase 19 work,
CI inputs, or compatibility claims.
