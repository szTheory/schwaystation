---
title: "Get the compatibility block into the published release body"
status: pending
priority: P2
resolves_phase: 23
source: "v4.0 close-out; PR #89 rehearsal failures, runs 49952762922 and 49967542302"
created: 2026-12-17
theme: ci
---

## Goal

Make the compatibility block in `docs/release-notes.md` reach the published release body automatically, without
breaking the release path.

## What is already true

`docs/release-notes.md` holds the block and the current values, `docs/maintaining.md` requires it, and
`.planning/AUTONOMOUS.md` makes updating it part of every release. What is missing is the mechanism that puts it
in the release body — the only place a consumer reads.

`CHANGELOG.md` cannot carry it: release-please generates the release notes from the merged release pull request
body, which it builds from Conventional Commit subjects. A config-only footer sits outside the `---` delimiters
release-please parses, so it never reaches the body.

## The attempt that failed, and why it is recorded here

Appending the block inside `scripts/publish.sh` `upload()` — one line, reading the file, checking five headings,
PATCHing the draft body by ID — passed the hygiene tests (`policy.publish_notes` and its self-test) and failed the
release rehearsal twice, in runs 49952762922 and 49967542302. Both times the failure was in `verify`:

```
publish: schwaystation-runner-windows-x64.zip verifies; a copy with its last byte flipped fails, as expected
release not found
```

The rehearsal's release existed — `cleanup` deleted it by ID afterwards — but `verify` looks it up **by tag**, and
a draft has no tag to look up. So the publish step's `-F draft=false` did not take effect after the body PATCH,
for a reason not established from the logs available. It was reverted rather than guessed at: the release path is
the wrong place to experiment, and a stuck draft release is the failure this project has already paid for once.

## Acceptance Criteria

- The block appears in the published release body, proven by the rehearsal (`release.yml` and `ci.yml` both
  exercise it) before any real release depends on it.
- The mechanism is idempotent: a re-run of a failed release must not append the block twice.
- A missing or malformed block fails the run **before** anything is published, never after.
- No change to the asset set, the attestation flow or the `verify` checks; the 19 assets stay 19.
- The first real release after the change is checked by reading its body, and the result recorded here.

## Binding

Bind to the next change that touches the release path for another reason, so the rehearsal it already needs is
shared rather than paid for twice. Do not attempt it as a standalone experiment again.
