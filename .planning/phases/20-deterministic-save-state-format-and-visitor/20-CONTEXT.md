# Phase 20: Deterministic save state format and visitor - Context

**Gathered:** 2026-12-11
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 20 closes the v4.0 state contract on the walk that already exists. A six-pass state walk (SIZE, WRITE,
VALIDATE, APPLY, RECORD, VISIT) with a 20-byte header, a public visitor, disc-identity matching, profile carry
and a hosted `state.bytes` producer already ships from earlier milestones. This phase adds: a distinct
behaviour-revision header field and a format bump; a cards-included mode for the two primary cards; a
disc-mismatch override; full visitor coverage of the header; and a per-frame fork test that proves continuation.
It does not add libretro serialization, rewind, run-ahead, movies or host CLI surface; those are phases 21-23.

</domain>

<decisions>
## Implementation Decisions

### Public state options API
- Add size-tagged `struct schway_state_options { uint32_t size; uint32_t flags; uint32_t reserved0; uint32_t reserved1; }` — **Reversibility:** costly — a public ABI struct and its function names are kept forever; a later removal is a breaking change.
- Define `SCHWAY_STATE_INCLUDE_CARDS` (allowed on size, save, load and visit) and `SCHWAY_STATE_LOAD_IGNORE_DISC` (allowed on load only). An unknown or not-allowed flag returns `SCHWAY_STATUS_ERR_ARGUMENT` before the instance is touched; a short `size` returns `SCHWAY_STATUS_ERR_STRUCT_SIZE`.
- Add `schway_state_size_with`, `schway_save_state_with`, `schway_load_state_with` and `schway_state_visit_with`; the existing four functions delegate with NULL options so their signatures and behaviour stay unchanged. `schway_state_size_with` returns 0 for NULL or invalid options because its return type is `size_t`.
- Bump `SCHWAY_API_VERSION` to 12 and add `tests/api/v12.c` touching every new name; change the v11 pin `_Static_assert` to `>= 11` and register `abi.api_v12` in the abi inventory and CMake.

### Header format and behaviour revision
- Grow the header from 20 to 24 bytes: magic 0-7, format 8-11, behaviour revision 12-15, total 16-19, body CRC-32 20-23. `SCHWAY__STATE_FORMAT` goes 21 to 22. — **Reversibility:** one-way — the persisted layout is published and a later change needs another format bump and rejects every format-22 state.
- Keep `SCHWAY__BEHAVIOUR_REVISION` at 21 because the body bytes and the body hash do not change; the behaviour revision tracks emulated behaviour and hash changes, not serialization framing. The header field carries it and is checked exactly.
- Load order: magic, header size, format, behaviour revision, total, body CRC, disc identity (unless overridden), VALIDATE, APPLY. The CRC stays body-only. A corrupted format or behaviour byte may therefore report version or behaviour rather than CRC; document that.
- A behaviour-revision mismatch returns a new append-only `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR` (15), with a `schway_status_string` case, a status-table row in `docs/embedding.md`, and a specific negative-control test. An older format returns `SCHWAY_STATUS_ERR_STATE_VERSION`.

### Visitor coverage
- `schway_state_visit` walks the whole header and then the body in WRITE order: `header.magic` (count 8, width 1), `header.format` (width 4), `header.behaviour_revision` (width 4), `header.total` (width 4), `header.crc` (width 4, visited as zero because that is the value WRITE stores before sealing), then every body field. — **Reversibility:** costly — the visited sequence is a documented public contract.
- Document the contract as: writing each visited value little-endian in visit order reproduces the saved bytes except the CRC slot, which the walk emits as zero and which a host recomputes from the body bytes. `header.format` and `header.behaviour_revision` must be passed to the visitor as width-4 typed locals, never as `uint64_t`, to keep the big-endian lane correct.
- RECORD keeps eight one-byte fixed magic records named `header.magic`, plus fixed `header.format`, `header.behaviour_revision`, `header.total` and unconstrained `header.crc`, so the rejection sweep keeps every magic byte and gains the new fixed fields. The header walk needs an explicit VISIT branch because `fixed()` routes through `schway__state_field_io`, whose VISIT case does not call the visitor.
- `schway_state_visit_with` adds the cards fields so the cards mode is publicly visitable and the six passes stay symmetric.

### Cards-included mode
- Include only the two primary cards: `card.slot[0]` (port 1 socket A, `SCHWAY_MEMORY_CARD1`) and `card.slot[4]` (port 2 socket A, `SCHWAY_MEMORY_CARD2`). Multitap sockets B-D and generation counters stay outside. — **Reversibility:** one-way — the cards layout is a persisted format; a later socket mask is a new format variant.
- Serialize a conditional section after the card-protocol walk and before SPU: `card.slot1.bytes` (raw block of 131,072 bytes), `card.slot1.fresh` (u32, 0 or 1), `card.slot2.bytes`, `card.slot2.fresh`. `fresh` is bit 3 of the slot flags; it is serialized because ordinary APPLY deliberately keeps it with the receiver and it is guest-visible. Cards APPLY sets bit 3 with an explicit mask and leaves the rest of the flag byte with the receiver.
- Add a raw block helper (`schway__state_block`): memcpy in WRITE and APPLY, advance the cursor in VALIDATE, count bytes in SIZE and RECORD, hand the pointer and count to VISIT. No per-byte range checks: every byte value is legal card data and the body CRC covers corruption, so validation stays O(1) beyond the CRC and allocates nothing.
- The cards mode uses format `SCHWAY__STATE_FORMAT | 0x80000000u`, compared exactly for the selected mode; a cross-mode load returns `SCHWAY_STATUS_ERR_STATE_VERSION` before any byte applies. Never mask the high bit when comparing.
- The cards size is `schway_state_size(inst) + 262,152` (two 131,072-byte blocks plus two 4-byte fresh fields). A test asserts it is at most 4,194,304 and equals the ordinary size plus 262,152; do not hardcode an absolute size.
- On cards-mode APPLY, bump both primary cards' generation counters so a host that persists cards writes the restored image; ordinary APPLY leaves generations alone. Document this in `docs/saves.md`.

### Disc identity override and load policy
- `SCHWAY_STATE_LOAD_IGNORE_DISC` skips both `ERR_STATE_DISC` checks; the receiver keeps its own disc identity and APPLY never adopts the saved identity, so the next save writes the receiver's real identity and a genuine mismatch is never masked. — **Reversibility:** costly — a public flag is kept forever.

### Fork determinism test
- No-content fork in `tests/core/test_state.c` with labels core, portable: run to K=30, drain audio fully with the runner's 887-pair capacity and assert dropped is zero, assert the audio count is zero, then save snapshot S. For frames K+1 through K+30, run instance A one frame, drain and hash that frame's PCM as 4 little-endian bytes per pair, and save and hash the body; restore S into instance B, compare B's post-load save with S, run B over the same frames, and compare frame hash, per-frame PCM hash and body bytes every frame.
- SPU-voice fork in `tests/fixtures/boot_tests.c` with label fixtures: the `spu_tone.exe` fixture, forked after the tone starts (K=60, N=30), same three oracles.
- Cards fork in the cards test: save in cards mode, complete a card write, load, and assert both card byte arrays, both fresh bits and the bumped generations are restored.
- CD-ROM and MDEC continuation stay covered by `tests/cdrom/model.c` and `tests/mdec/model.c`, which already save and load mid-stream; do not add a disc fork to a target that has no disc host.
- No public state-hash API: the runner's SHA-256 over the body remains canonical, and the fork test compares bytes directly (equality is stronger than a hash). Add one sentence to `docs/embedding.md` stating the hash is body-only and moves in the same change if the visit walk ever covers more.

### Format bump, ratchet and compatibility
- Bump the state format to 22 and reject older states; no cross-version load path. — **Reversibility:** one-way after release — a revert would reject every state saved under 22.
- Update `quality.json` `state.bytes` from a real producer measurement, never by deriving plus four: run `cmake --preset ci`, build `schwaystation-test-state`, run `state.stable_bytes`, record the exit status and the printed `state_bytes=` value (expected 3,757,758), set floor and ceiling together to that exact value, and add a dated reason naming the command. The hosted Linux x64 `Stable state size preflight` confirms on the same head and wins on any mismatch; add its run URL to the reason.
- Re-measure `quality.json` `size.wasm` from the hosted WASI producer in the same phase and update the bound from its exact measurement, because the new options plumbing, status case and cards branch are linked into the runner. Record the hosted-only producer.
- Keep one `state.bytes` metric: the cards size is a test assertion, not a second registry key, so DEC.86's one-ratchet shape holds.
- Assert that the existing `hashes.txt` body hashes are unchanged by the header growth; that stability is the point of a body-only hash.

### Documentation and decision records
- Update `docs/embedding.md` (24-byte header, layout offsets, status table, visit contract, API 12, format 22, behaviour 21), `docs/runner.md`, `docs/cheats.md` and `docs/saves.md` (cards mode, rollback hazard, generation bump).
- Record a dated amendment to DEC.62 and DEC.67 in `.planning/preparation/DECISIONS.md`: ordinary states still exclude card bytes and generations; the explicit cards-included mode from STATE-04 includes the two primary cards' bytes and fresh bits and bumps both generations on load; multitap sockets B-D and generations remain outside.
- Update the preparation-doc line that says a cards-inside mode is not the released state contract, and cite STATE-04 as the new evidence.

### Stale-constant preflight
- Before execution, grep the tree for `SCHWAY_API_VERSION ==`, `STATE_HEADER_SIZE 20`, CRC writes at a hardcoded `+ 16u`, `H_TOTAL 12` and `H_BODY_CRC 16`, and fix every hit; replace hardcoded CRC offset writes in `tests/gpu/gpu_tests.c` and `tests/gpu/spans.c` with `schway__state_seal`.

### Decided autonomously
- [Fork test] Q: "Which helper produces the per-frame frame hash?" → Selected: "the existing `frame_hash` helper in `tests/core/test_state.c`, which reads VRAM" — a test-local helper change is cheap to undo.
- [Fork test] Q: "Where do the per-frame oracles live?" → Selected: "one static helper per test file, no shared library" — a local refactor is cheap to undo.
- [API] Q: "What does `schway_state_size_with` return for invalid options?" → Selected: "0, because its return type is `size_t`" — a return-value convention in one function is cheap to change.
- [Cards] Q: "Are card generations serialized?" → Selected: "no; they are host metadata, bumped on a cards-mode load" — a host-visible counter rule is cheap to adjust before release.
- [Tests] Q: "How are per-frame audio bytes compared?" → Selected: "raw PCM pairs, 4 little-endian bytes per pair, never host-endian integers" — a comparison detail inside one test is cheap to change.

### Claude's Discretion
- Exact fork frame counts and the SPU fork point may be tuned to the fixture's command schedule within the 30-minute plan budget.
- The exact wording of the docs paragraphs and the status string.

</decisions>

<code_context>
## Existing Code Insights

### Reusable Assets
- `src/state.c` and `src/state.h`: the six-pass walk, `schway__state_field_io`, `schway__state_record`, `schway__state_seal`, and the `schway__state_io` context that the options and cards flag extend.
- `src/card.c`: `slot_state_io` and `schway__card_state_io` already walk the card protocol; the cards byte section sits beside them and `slot->bytes` and `slot->flags` bit 3 are the fields to add.
- `tests/core/test_state.c`: `make`, `make_board`, `run_to`, `save`, `frame_hash`, `state_bytes_hash`, `on_field` and the record-sweep harness.
- `tests/fixtures/boot_tests.c`: the PS-EXE fixture runner that the SPU fork extends.
- `runner/main.c`: `print_state_hash` (SHA-256 over the body) and `hash_audio_frame` (4 little-endian bytes per pair) are the canonical hash and audio shapes to copy.
- `tests/api/v11.c`: the size-tagged struct, status and visitor pattern that `tests/api/v12.c` follows.

### Established Patterns
- One field list drives every pass; a struct is never copied whole; every multi-byte value is written one byte at a time, least significant first.
- Size-tagged structs, append-only statuses, caller-owned buffers and validate-then-apply (DEC.75).
- The body CRC covers every byte after the header; `schway__state_seal` is the only CRC writer.
- Tests register a named case per behaviour in `tests/<dir>/tests.cmake` and a line in `tests/<dir>/inventory.txt`; rule 14 requires plan 1 to land the CMake skeleton and every touched inventory.

### Integration Points
- `include/schwaystation.h`: the options struct, two flags, four `_with` prototypes, the new status, `SCHWAY_API_VERSION`.
- `src/state.h` and `src/state.c`: header size and offsets, the options and cards fields on `schway__state_io`, the header VISIT branch, the cards section and the load order.
- `src/internal.h`: `SCHWAY__STATE_FORMAT` and `SCHWAY__BEHAVIOUR_REVISION`.
- `src/instance.c`: the `schway_status_string` case.
- `runner/main.c`: `STATE_HEADER_SIZE` 20 to 24.
- `tests/core/test_state.c`, `tests/core/test_run.c`, `tests/gpu/*`, `tests/fixtures/boot_tests.c`, `tests/api/v11.c`, `tests/api/v12.c`, `tests/abi/*`, `tests/header/*`, the per-directory inventories, `quality.json`, `docs/*`, and `.planning/preparation/DECISIONS.md`.

</code_context>

<specifics>
## Specific Ideas

The docs already promise the split the header now implements: state formats track the serialized layout and behaviour revisions track deterministic behaviour and hash changes. The phase keeps that promise rather than inventing a new compatibility story. The header growth is the cheapest moment for it, before the format freezes and before phase 21 stages the `.info` deterministic claim.

</specifics>

<deferred>
## Deferred Ideas

- A multitap socket mask or all eight card sockets in the cards mode: over the 4,194,304 ceiling and not exercised by standard TAS practice; new evidence would justify a separate cards-format variant.
- A public `schway_state_hash`: no host consumer, and it would duplicate the runner's SHA-256 and add core surface.
- A header CRC: equality and fixed checks already refuse every header corruption; a header CRC would only change the reported status and needs a format bump.
- A runner `--state-cards` flag and other host CLI surface: phase 21 or later.

</deferred>
