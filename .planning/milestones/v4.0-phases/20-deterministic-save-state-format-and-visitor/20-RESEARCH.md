# Phase 20: Deterministic save state format and visitor - Research

**Researched:** 2026-12-11
**Domain:** C emulator core; binary state serialization, public ABI, determinism testing
**Confidence:** HIGH (all findings read from the repository this session; no external packages)

## Summary

Phase 20 is a delta on a six-pass state walk that already ships. The work is almost entirely
mechanical and localized to `src/state.c`, `src/state.h`, `include/schwaystation.h`,
`src/internal.h`, `src/instance.c`, `runner/main.c`, and a known set of tests. There are no new
dependencies, no new files required, and no network or host integration.

The three subtle parts are: (1) the header VISIT branch, because `fixed()` routes through
`schway__state_field_io`, whose `VISIT` case returns the value without calling the visitor;
(2) the visitor-offset ripple, because `schway_state_visit` today walks the **body only** and four
test helpers add `SCHWAY__STATE_HEADER_SIZE` to a visitor-derived cursor — once VISIT covers the
header those offsets become absolute and the extra add must be removed; and (3) the quality
ratchet, which needs a local producer measurement for `state.bytes` plus a hosted producer
measurement for `size.wasm`.

**Primary recommendation:** Land the format/API/cards code and every stale constant in one
sequential plan (with the new tests), then a second plan for docs, the decision-record amendment
and the two `quality.json` ratchets. Do not attempt parallel waves: every plan touches
`src/state.c`, the public header, or a shared behavior, and the phase is short.

## User Constraints (from CONTEXT.md)

### Locked Decisions

#### Public state options API
- Add size-tagged `struct schway_state_options { uint32_t size; uint32_t flags; uint32_t reserved0; uint32_t reserved1; }` — **Reversibility:** costly — a public ABI struct and its function names are kept forever; a later removal is a breaking change.
- Define `SCHWAY_STATE_INCLUDE_CARDS` (allowed on size, save, load and visit) and `SCHWAY_STATE_LOAD_IGNORE_DISC` (allowed on load only). An unknown or not-allowed flag returns `SCHWAY_STATUS_ERR_ARGUMENT` before the instance is touched; a short `size` returns `SCHWAY_STATUS_ERR_STRUCT_SIZE`.
- Add `schway_state_size_with`, `schway_save_state_with`, `schway_load_state_with` and `schway_state_visit_with`; the existing four functions delegate with NULL options so their signatures and behaviour stay unchanged. `schway_state_size_with` returns 0 for NULL or invalid options because its return type is `size_t`.
- Bump `SCHWAY_API_VERSION` to 12 and add `tests/api/v12.c` touching every new name; change the v11 pin `_Static_assert` to `>= 11` and register `abi.api_v12` in the abi inventory and CMake.

#### Header format and behaviour revision
- Grow the header from 20 to 24 bytes: magic 0-7, format 8-11, behaviour revision 12-15, total 16-19, body CRC-32 20-23. `SCHWAY__STATE_FORMAT` goes 21 to 22. — **Reversibility:** one-way — the persisted layout is published and a later change needs another format bump and rejects every format-22 state.
- Keep `SCHWAY__BEHAVIOUR_REVISION` at 21 because the body bytes and the body hash do not change; the behaviour revision tracks emulated behaviour and hash changes, not serialization framing. The header field carries it and is checked exactly.
- Load order: magic, header size, format, behaviour revision, total, body CRC, disc identity (unless overridden), VALIDATE, APPLY. The CRC stays body-only. A corrupted format or behaviour byte may therefore report version or behaviour rather than CRC; document that.
- A behaviour-revision mismatch returns a new append-only `SCHWAY_STATUS_ERR_STATE_BEHAVIOUR` (15), with a `schway_status_string` case, a status-table row in `docs/embedding.md`, and a specific negative-control test. An older format returns `SCHWAY_STATUS_ERR_STATE_VERSION`.

#### Visitor coverage
- `schway_state_visit` walks the whole header and then the body in WRITE order: `header.magic` (count 8, width 1), `header.format` (width 4), `header.behaviour_revision` (width 4), `header.total` (width 4), `header.crc` (width 4, visited as zero because that is the value WRITE stores before sealing), then every body field. — **Reversibility:** costly — the visited sequence is a documented public contract.
- Document the contract as: writing each visited value little-endian in visit order reproduces the saved bytes except the CRC slot, which the walk emits as zero and which a host recomputes from the body bytes. `header.format` and `header.behaviour_revision` must be passed to the visitor as width-4 typed locals, never as `uint64_t`, to keep the big-endian lane correct.
- RECORD keeps eight one-byte fixed magic records named `header.magic`, plus fixed `header.format`, `header.behaviour_revision`, `header.total` and unconstrained `header.crc`, so the rejection sweep keeps every magic byte and gains the new fixed fields. The header walk needs an explicit VISIT branch because `fixed()` routes through `schway__state_field_io`, whose VISIT case does not call the visitor.
- `schway_state_visit_with` adds the cards fields so the cards mode is publicly visitable and the six passes stay symmetric.

#### Cards-included mode
- Include only the two primary cards: `card.slot[0]` (port 1 socket A, `SCHWAY_MEMORY_CARD1`) and `card.slot[4]` (port 2 socket A, `SCHWAY_MEMORY_CARD2`). Multitap sockets B-D and generation counters stay outside. — **Reversibility:** one-way — the cards layout is a persisted format; a later socket mask is a new format variant.
- Serialize a conditional section after the card-protocol walk and before SPU: `card.slot1.bytes` (raw block of 131,072 bytes), `card.slot1.fresh` (u32, 0 or 1), `card.slot2.bytes`, `card.slot2.fresh`. `fresh` is bit 3 of the slot flags; it is serialized because ordinary APPLY deliberately keeps it with the receiver and it is guest-visible. Cards APPLY sets bit 3 with an explicit mask and leaves the rest of the flag byte with the receiver.
- Add a raw block helper (`schway__state_block`): memcpy in WRITE and APPLY, advance the cursor in VALIDATE, count bytes in SIZE and RECORD, hand the pointer and count to VISIT. No per-byte range checks: every byte value is legal card data and the body CRC covers corruption, so validation stays O(1) beyond the CRC and allocates nothing.
- The cards mode uses format `SCHWAY__STATE_FORMAT | 0x80000000u`, compared exactly for the selected mode; a cross-mode load returns `SCHWAY_STATUS_ERR_STATE_VERSION` before any byte applies. Never mask the high bit when comparing.
- The cards size is `schway_state_size(inst) + 262,152` (two 131,072-byte blocks plus two 4-byte fresh fields). A test asserts it is at most 4,194,304 and equals the ordinary size plus 262,152; do not hardcode an absolute size.
- On cards-mode APPLY, bump both primary cards' generation counters so a host that persists cards writes the restored image; ordinary APPLY leaves generations alone. Document this in `docs/saves.md`.

#### Disc identity override and load policy
- `SCHWAY_STATE_LOAD_IGNORE_DISC` skips both `ERR_STATE_DISC` checks; the receiver keeps its own disc identity and APPLY never adopts the saved identity, so the next save writes the receiver's real identity and a genuine mismatch is never masked. — **Reversibility:** costly — a public flag is kept forever.

#### Fork determinism test
- No-content fork in `tests/core/test_state.c` with labels core, portable: run to K=30, drain audio fully with the runner's 887-pair capacity and assert dropped is zero, assert the audio count is zero, then save snapshot S. For frames K+1 through K+30, run instance A one frame, drain and hash that frame's PCM as 4 little-endian bytes per pair, and save and hash the body; restore S into instance B, compare B's post-load save with S, run B over the same frames, and compare frame hash, per-frame PCM hash and body bytes every frame.
- SPU-voice fork in `tests/fixtures/boot_tests.c` with label fixtures: the `spu_tone.exe` fixture, forked after the tone starts (K=60, N=30), same three oracles.
- Cards fork in the cards test: save in cards mode, complete a card write, load, and assert both card byte arrays, both fresh bits and the bumped generations are restored.
- CD-ROM and MDEC continuation stay covered by `tests/cdrom/model.c` and `tests/mdec/model.c`, which already save and load mid-stream; do not add a disc fork to a target that has no disc host.
- No public state-hash API: the runner's SHA-256 over the body remains canonical, and the fork test compares bytes directly (equality is stronger than a hash). Add one sentence to `docs/embedding.md` stating the hash is body-only and moves in the same change if the visit walk ever covers more.

#### Format bump, ratchet and compatibility
- Bump the state format to 22 and reject older states; no cross-version load path. — **Reversibility:** one-way after release — a revert would reject every state saved under 22.
- Update `quality.json` `state.bytes` from a real producer measurement, never by deriving plus four: run `cmake --preset ci`, build `schwaystation-test-state`, run `state.stable_bytes`, record the exit status and the printed `state_bytes=` value (expected 3,757,758), set floor and ceiling together to that exact value, and add a dated reason naming the command. The hosted Linux x64 `Stable state size preflight` confirms on the same head and wins on any mismatch; add its run URL to the reason.
- Re-measure `quality.json` `size.wasm` from the hosted WASI producer in the same phase and update the bound from its exact measurement, because the new options plumbing, status case and cards branch are linked into the runner. Record the hosted-only producer.
- Keep one `state.bytes` metric: the cards size is a test assertion, not a second registry key, so DEC.86's one-ratchet shape holds.
- Assert that the existing `hashes.txt` body hashes are unchanged by the header growth; that stability is the point of a body-only hash.

#### Documentation and decision records
- Update `docs/embedding.md` (24-byte header, layout offsets, status table, visit contract, API 12, format 22, behaviour 21), `docs/runner.md`, `docs/cheats.md` and `docs/saves.md` (cards mode, rollback hazard, generation bump).
- Record a dated amendment to DEC.62 and DEC.67 in `.planning/preparation/DECISIONS.md`: ordinary states still exclude card bytes and generations; the explicit cards-included mode from STATE-04 includes the two primary cards' bytes and fresh bits and bumps both generations on load; multitap sockets B-D and generations remain outside.
- Update the preparation-doc line that says a cards-inside mode is not the released state contract, and cite STATE-04 as the new evidence.

#### Stale-constant preflight
- Before execution, grep the tree for `SCHWAY_API_VERSION ==`, `STATE_HEADER_SIZE 20`, CRC writes at a hardcoded `+ 16u`, `H_TOTAL 12` and `H_BODY_CRC 16`, and fix every hit; replace hardcoded CRC offset writes in `tests/gpu/gpu_tests.c` and `tests/gpu/spans.c` with `schway__state_seal`.

### Claude's Discretion
- Exact fork frame counts and the SPU fork point may be tuned to the fixture's command schedule within the 30-minute plan budget.
- The exact wording of the docs paragraphs and the status string.

### Deferred Ideas (OUT OF SCOPE)
- A multitap socket mask or all eight card sockets in the cards mode: over the 4,194,304 ceiling and not exercised by standard TAS practice; new evidence would justify a separate cards-format variant.
- A public `schway_state_hash`: no host consumer, and it would duplicate the runner's SHA-256 and add core surface.
- A header CRC: equality and fixed checks already refuse every header corruption; a header CRC would only change the reported status and needs a format bump.
- A runner `--state-cards` flag and other host CLI surface: phase 21 or later.

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| STATE-01 | Restored instance continues exactly as an uninterrupted run, hashes match every frame | Fork-test design below; existing `frame_hash`, `run_to`, `save`, audio-drain API; `tests/fixtures/boot_tests.c` dispatcher and `spu_tone.exe` |
| STATE-02 | Fixed-size versioned header (magic, format, total, CRC-32) + behaviour revision; refuse before apply; validate without allocating | Exact 24-byte offsets, load order, VISIT/RECORD branch, `schway__state_seal`, options validation rules |
| STATE-03 | Carries profile and disc identity; `ERR_STATE_DISC` unless overridden | Existing disc identity walk `[VERIFIED: src/state.h:333-367]`; `LOAD_IGNORE_DISC` skips both checks |
| STATE-04 | Cards outside the ordinary state; explicit cards-included mode for both 128 KB cards | `slot_state_io` flags handling and `schway__card_state_io`; `schway__state_block`; format high bit; generation bump |
| STATE-05 | Public visit exposes every field with a dotted path; save/load/size/hash use the same walk | Header VISIT branch; offset-ripple fixes in four test files; `test_visit` update |
| STATE-06 | Under 4,194,304 bytes; measured size recorded in `quality.json` from the hosted producer | Local `state.stable_bytes` producer expected 3,757,758; hosted `Stable state size preflight`; cards size 4,019,910; `size.wasm` hosted producer |
</phase_requirements>

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| State layout, CRC, header validation | Core (`src/state.c`) | — | One field list drives all six passes; no host involvement |
| Header/body field exposure | Core VISIT callback | Host (consumer) | Core calls `schway_state_visitor`; host interprets names/values |
| Options/flags validation | Public API boundary (`include/schwaystation.h`, `src/state.c`) | — | Size-tagged structs are validated before the instance is touched (DEC.75) |
| Cards bytes serialization | Core (`src/state.c` + `src/card.h`) | — | Card slots are instance-owned; host persists files outside the core |
| State-size ratchet | Hosted CI producer + `quality.json` | Local producer (preflight) | DEC.86 one ratchet; hosted producer authoritative |
| Fork determinism oracle | Tests (`tests/core`, `tests/fixtures`) | — | Byte equality is stronger than the runner's body hash |

## Standard Stack

No external libraries or packages are added. The phase uses the existing C17 core, the existing
CMake test harness, and the existing hosted producers.

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| C17 core (`src/`) | in-tree | state walk and public API | Existing six-pass architecture `[VERIFIED: src/state.h:1-11]` |
| CMake / CTest | existing presets | build and test registration | `cmake --workflow --preset ci` is rule 5's gate |
| `tests/cmake/quality.cmake` | in-tree | ratchet check | DEC.86 one registry |
| `schway__crc32_update` | in-tree | body CRC-32 | `src/internal.h:520-523` |

### Package Legitimacy Audit

Not applicable: this phase installs no external packages. No registry, dependency, or
`postinstall` surface changes.

## Verbatim Constants and Offsets (source of truth)

These are the discrete values the executor must change. Quotes are verbatim from the files.

| Value | Current | Target | Source |
|-------|---------|--------|--------|
| `SCHWAY__STATE_HEADER_SIZE` | `20u` | `24u` | `[VERIFIED: src/state.h:23]` `#define SCHWAY__STATE_HEADER_SIZE 20u` |
| `SCHWAY__STATE_FORMAT` | `21u` | `22u` | `[VERIFIED: src/internal.h:26]` `#define SCHWAY__STATE_FORMAT 21u` |
| `SCHWAY__BEHAVIOUR_REVISION` | `21u` | unchanged `21u` | `[VERIFIED: src/internal.h:25]` `#define SCHWAY__BEHAVIOUR_REVISION 21u` |
| `H_FORMAT` | `8u` | unchanged `8u` | `[VERIFIED: src/state.c:22]` `#define H_FORMAT 8u` |
| `H_TOTAL` | `12u` | `16u` | `[VERIFIED: src/state.c:23]` `#define H_TOTAL 12u` |
| body CRC offset | `16u` | `20u` | `[VERIFIED: src/state.c:24]` `#define H_BODY_CRC 16u` |
| new behaviour offset | — | `12u` | layout decision, CONTEXT |
| `SCHWAY_API_VERSION` | `11` | `12` | `[VERIFIED: include/schwaystation.h:14]` `#define SCHWAY_API_VERSION 11` |
| newest status | `ERR_STATE_DISC` `14u` | append `ERR_STATE_BEHAVIOUR` `15u` | `[VERIFIED: include/schwaystation.h:31]` `#define SCHWAY_STATUS_ERR_STATE_DISC 14u` |
| runner header size | `20u` | `24u` | `[VERIFIED: runner/main.c:1675]` `#define STATE_HEADER_SIZE 20u` |
| card raw size | `131072u` | unchanged | `[VERIFIED: include/schwaystation.h:73]` `#define SCHWAY_MEMCARD_SIZE 131072u`; `[VERIFIED: src/card.h:11]` `#define SCHWAY__CARD_SIZE SCHWAY_MEMCARD_SIZE` |
| `state.bytes` bound | `3757754` | `3757758` (producer) | `[VERIFIED: quality.json:10]` `"bytes": {"floor": 3757754, "ceiling": 3757754}` |
| `size.wasm` bound | `1006803` | re-measured hosted | `[VERIFIED: quality.json:7]` `"wasm": {"floor": 1006803, "ceiling": 1006803}` |
| cards size delta | — | `262152` | derived: `2*131072 + 2*4`; CONTEXT states the same |
| cards absolute size | — | `3757758 + 262152 = 4019910` | derived; under 4,194,304 by 174,394 |

## Architecture Patterns

### The six-pass walk (existing)

`schway__state_io` carries `mode`, write/read cursors `w`/`r`, byte counter `n`, validation
state, RECORD output and VISIT callback `[VERIFIED: src/state.h:53-81]`. One field list drives
SIZE, WRITE, VALIDATE, APPLY, RECORD and VISIT `[VERIFIED: src/state.h:1-11]`. Every multi-byte
value is written one byte at a time, least significant first
`[VERIFIED: src/state.h:139-142]`.

`schway_state_size` → `state_io` SIZE `[VERIFIED: src/state.c:174-184]`;
`schway__state_record` → RECORD `[VERIFIED: src/state.c:186-199]`;
`schway__state_seal` writes CRC at `H_BODY_CRC` `[VERIFIED: src/state.c:201-211]`;
`schway_save_state` → WRITE + seal `[VERIFIED: src/state.c:213-232]`;
`schway__state_load_diagnostic` → pre-checks, VALIDATE, APPLY
`[VERIFIED: src/state.c:234-292]`;
`schway_state_visit` → `body_io` only `[VERIFIED: src/state.c:299-311]`.

### Header IO: the VISIT branch is mandatory

Current header walk `[VERIFIED: src/state.c:53-68]`:

```c
static void fixed(struct schway__state_io *io, uint64_t v, uint32_t width)
{
    (void)schway__state_field_io(io, name_header, v, width, v, v);
}
static void header_io(struct schway__state_io *io, uint32_t total)
{
    for (uint32_t i = 0; i < sizeof state_magic; i++) {
        fixed(io, state_magic[i], 1u);
    }
    fixed(io, SCHWAY__STATE_FORMAT, 4u);
    fixed(io, total, 4u);
    (void)schway__state_field_io(io, name_header, 0u, 4u, 0u, UINT32_MAX);
}
```

`schway__state_field_io`'s VISIT case returns without calling the visitor
`[VERIFIED: src/state.h:136-137]` `case SCHWAY__STATE_VISIT: return v;`. `schway__state_u32`
does call the visitor in VISIT `[VERIFIED: src/state.h:171-174]`, but `fixed()` bypasses it.
Therefore:

```c
/* Add one named fixed field for every pass but VISIT. */
static void fixed_named(struct schway__state_io *io, const char *name, uint64_t v, uint32_t width)
{
    (void)schway__state_field_io(io, name, v, width, v, v);
}

static void header_io(struct schway__state_io *io, uint32_t total)
{
    uint32_t format = SCHWAY__STATE_FORMAT |
                      ((io->flags & SCHWAY_STATE_INCLUDE_CARDS) != 0u ? 0x80000000u : 0u);
    uint32_t behaviour = SCHWAY__BEHAVIOUR_REVISION;
    uint32_t crc = 0u; /* WRITE stores zero here; a host recomputes it from the body. */
    if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, "header.magic", state_magic, 8u, 1u);
        io->visitor(io->user, "header.format", &format, 1u, 4u);
        io->visitor(io->user, "header.behaviour_revision", &behaviour, 1u, 4u);
        io->visitor(io->user, "header.total", &total, 1u, 4u);
        io->visitor(io->user, "header.crc", &crc, 1u, 4u);
        return;
    }
    for (uint32_t i = 0; i < sizeof state_magic; i++) {
        fixed_named(io, "header.magic", state_magic[i], 1u);
    }
    fixed_named(io, "header.format", format, 4u);
    fixed_named(io, "header.behaviour_revision", behaviour, 4u);
    fixed_named(io, "header.total", total, 4u);
    (void)schway__state_field_io(io, "header.crc", 0u, 4u, 0u, UINT32_MAX);
}
```

Width discipline: `format`, `behaviour`, `total` and `crc` are `uint32_t` locals, never
`uint64_t`, so a big-endian host receives the correct four bytes. Magic is one VISIT call with
count 8 (matching the documented contract) but eight RECORD entries.

### `schway_state_visit` becomes full-state

Change `schway_state_visit`/`_with` to compute `total` with the same flags and call `state_io`,
not `body_io`:

```c
size_t total = state_size_flags(inst, flags);
io.mode = SCHWAY__STATE_VISIT;
io.flags = flags;
io.visitor = visitor;
io.user = user;
state_io(&io, walkable(inst), (uint32_t)total);
```

This is the ripple: `tests/gpu/gpu_tests.c:105,113`, `tests/gpu/spans.c:96,104`,
`tests/gpu/transfers.c:121,129`, and `tests/fuzz/memcard.c:177,190` start their visitor cursor at
zero and then index `buf + SCHWAY__STATE_HEADER_SIZE + field.offset`. After the change the cursor
already includes the 24 header bytes, so these become `buf + field.offset`. The two GPU files also
write the CRC at hardcoded `+ 16u` (`[VERIFIED: tests/gpu/gpu_tests.c:114-116]`,
`[VERIFIED: tests/gpu/spans.c:105-107]`); replace both with `schway__state_seal(candidate, size)`.
`tests/gpu/transfers.c:129-130` already uses `schway__state_seal` and only needs the offset fix.

`tests/core/test_state.c` uses RECORD offsets (absolute, include the header) and is unaffected by
this ripple; it needs its VISIT expectations updated instead: `test_visit` at
`[VERIFIED: tests/core/test_state.c:1074-1076]` and `test_spu_state_continuation` at
`[VERIFIED: tests/core/test_state.c:1693-1699]` assert `c.n == n - SCHWAY__STATE_HEADER_SIZE` and
compare `stream` to the body. Change to `c.n == n`, compare `stream[0..20)` and `stream[24..n)` to
the saved bytes, and assert `stream[20..24)` is zero.

### Options plumbing

Add `uint32_t flags;` (internal normalized flags) to `struct schway__state_io`. Keep the public
struct and validation at the API boundary:

```c
struct schway_state_options { uint32_t size; uint32_t flags; uint32_t reserved0; uint32_t reserved1; };
#define SCHWAY_STATE_INCLUDE_CARDS 1u
#define SCHWAY_STATE_LOAD_IGNORE_DISC 2u
```

Validation rule: follow the existing size-tag pattern. `schway__instance_check_size` accepts a
size tag `>= first` and `<= SIZE_TAG_MAX` and requires every byte past `ours` to be zero
`[VERIFIED: src/instance.c:88-102]`. Declare
`#define SCHWAY__STATE_OPTIONS_SIZE_FIRST 16u` and assert it equals `sizeof`. A short `size`
returns `ERR_STRUCT_SIZE`; an unknown flag bit or a nonzero `reserved0`/`reserved1` returns
`ERR_ARGUMENT`; a not-allowed flag (e.g. `LOAD_IGNORE_DISC` on save/size/visit) returns
`ERR_ARGUMENT` before the instance is touched.

Allowed masks: size = `INCLUDE_CARDS`; save = `INCLUDE_CARDS`; load =
`INCLUDE_CARDS | LOAD_IGNORE_DISC`; visit = `INCLUDE_CARDS`.

Delegation rule that resolves the NULL ambiguity: `schway_state_size(inst)` calls an internal
`state_size_flags(inst, 0u)`. `schway_state_size_with` returns `0` for NULL or invalid options.
The other three `_with` functions treat NULL as "default flags" and delegate to the unchanged
ordinary entry points; invalid options return the status above. This keeps the existing four
signatures and behaviour identical.

Internal load path: extend `schway__state_load_diagnostic` with a `uint32_t flags` parameter (or
add a sibling), because `tests/core/test_state.c:1131,1158` call it directly. Update those call
sites. `schway_load_state` passes `0u`; `schway_load_state_with` passes the validated flags.

### Load order and new status

```
if size < 8 or memcmp magic            -> ERR_STATE_MAGIC
if size < 24                           -> ERR_STATE_FIELD
format = get_u32(b+8); want = 22 | (cards ? 0x80000000u : 0u)
if format != want                      -> ERR_STATE_VERSION
if get_u32(b+12) != 21                 -> ERR_STATE_BEHAVIOUR   (new, 15)
need = state_size_flags(inst, flags)
if size != need or get_u32(b+16) != need -> ERR_STATE_FIELD
if get_u32(b+20) != body_crc(b, size)  -> ERR_STATE_CRC
if !ignore_disc and attached and !identity_valid -> ERR_STATE_DISC
VALIDATE ...
if !ignore_disc and io.disc_mismatch   -> ERR_STATE_DISC
APPLY ...
```

`body_crc` uses `SCHWAY__STATE_HEADER_SIZE`, so it moves automatically to 24
`[VERIFIED: src/state.c:168-172]`. Disc identity already never applies to the receiver (APPLY just
advances the cursor) `[VERIFIED: src/state.h:364-366]`; `LOAD_IGNORE_DISC` only skips the two
checks.

### Cards section

Add `schway__state_block` to `src/state.h` (no per-byte range check):

```c
static inline void schway__state_block(struct schway__state_io *io, const char *name,
                                       uint8_t *a, uint32_t count)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, 1u, count, 0u, UINT8_MAX);
        io->n += count; return;
    case SCHWAY__STATE_SIZE: io->n += count; return;
    case SCHWAY__STATE_VISIT: io->visitor(io->user, name, a, count, 1u); return;
    case SCHWAY__STATE_WRITE: memcpy(io->w, a, count); io->w += count; return;
    case SCHWAY__STATE_VALIDATE: io->r += count; return;
    default: memcpy(a, io->r, count); io->r += count; return; /* APPLY */
    }
}
```

Insert in `body_io` between the card-protocol walk and SPU
`[VERIFIED: src/state.c:139-140]`:

```c
schway__card_state_io(io, inst);
cards_io(io, inst);
schway__spu_state_io(io, inst, ticks);
```

`cards_io` serializes `slot[0]` and `slot[4]` bytes, then the fresh bits (bit 3, value `0x08`,
as `u32` 0/1) `[VERIFIED: src/card.h:28-31]` `[VERIFIED: src/card.c:349]`
`slot->flags = 0x08u;`. On APPLY set bit 3 with an explicit mask and leave the other bits with the
receiver, then bump both generations:

```c
inst->card.slot[0].flags = (inst->card.slot[0].flags & ~0x08u) | (fresh1 << 3);
inst->card.slot[4].flags = (inst->card.slot[4].flags & ~0x08u) | (fresh2 << 3);
inst->card.slot[0].generation++;
inst->card.slot[4].generation++;
```

This composes with `slot_state_io`'s APPLY line
`[VERIFIED: src/card.c:402]` `slot->flags = (slot->flags & ~0x04u) | (error_pending << 2);`,
which only touches bit 2. Existing generation increments are explicit
`[VERIFIED: src/card.c:670]` `slot->generation++;`.

Size accounting is automatic through `io.n`, giving the `+262152` delta. Use
`SCHWAY_STATE_INCLUDE_CARDS` to gate both the section and the format high bit.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Body integrity | a header CRC or a second hash | existing `schway__state_seal` / CRC-32 `[VERIFIED: src/state.c:201-211]` | Header equality and fixed checks already catch header corruption; a header CRC needs a format bump |
| Card raw bytes | per-byte min/max validation | `schway__state_block` | Every byte value is legal; the body CRC covers corruption; O(1) validation stays allocation-free |
| Options validation | ad-hoc size/flag checks | `schway__instance_check_size` pattern `[VERIFIED: src/instance.c:88-102]` | DEC.75 size-tagged rule, already tested |
| Status text | a switch in every file | `schway_status_string` case `[VERIFIED: src/instance.c:670-700]` | One table, append-only |
| Per-frame PCM oracle | host-endian integers | 4 little-endian bytes per pair, matching `runner/main.c:1644-1652` | Deterministic across hosts |

**Key insight:** this phase adds no algorithm; it extends a walk that is already the single source
of truth. The cheapest correct change is to route every new mode through the same helpers.

## Common Pitfalls

### Pitfall 1: Visitor cursor double-counts the header
**What goes wrong:** after `schway_state_visit` walks the header, helpers that add
`SCHWAY__STATE_HEADER_SIZE` to a visitor-derived offset corrupt byte 24-47 instead of the intended
body field, so a corruption test passes or fails for the wrong reason.
**Why it happens:** today VISIT walks only the body, so `field.offset` is body-relative.
**How to avoid:** remove the add in `tests/gpu/gpu_tests.c:113`, `tests/gpu/spans.c:104`,
`tests/gpu/transfers.c:129`, `tests/fuzz/memcard.c:190`; keep RECORD offsets (already absolute).
**Warning signs:** a GPU state test suddenly reports the wrong status, or `memcmp` of before/after
passes while the intended byte was never changed.

### Pitfall 2: `fixed()` silently does not visit
**What goes wrong:** adding `fixed(io, SCHWAY__BEHAVIOUR_REVISION, 4u)` in `header_io` compiles and
sizes correctly but VISIT emits nothing.
**Why it happens:** `schway__state_field_io` returns without calling the visitor in VISIT
`[VERIFIED: src/state.h:136-137]`.
**How to avoid:** explicit `if (io->mode == SCHWAY__STATE_VISIT)` branch with typed `uint32_t`
locals and direct `io->visitor` calls.
**Warning signs:** `test_visit` sees fewer calls than `n` bytes.

### Pitfall 3: a stale hardcoded CRC offset
**What goes wrong:** a test writes the CRC at `+16u` (now the total-size word) and the load fails
with `ERR_STATE_FIELD` or `ERR_STATE_CRC` instead of the expected field status.
**Why it happens:** `H_BODY_CRC` moved from 16 to 20.
**How to avoid:** the preflight grep below; replace every hardcoded write with
`schway__state_seal`.
**Warning signs:** `state.rejects` / `gpu.state.*` fail with CRC where a field error was expected.

### Pitfall 4: big-endian width error in VISIT
**What goes wrong:** `header.format` or `header.behaviour_revision` is visited through a
`uint64_t`, so the big-endian lane gets different bytes.
**Why it happens:** a `uint64_t` local is easy to reach for.
**How to avoid:** `uint32_t` locals, width 4, exactly as CONTEXT says; exercise the `be` lane in
CI (existing matrix).
**Warning signs:** only the big-endian lane's visit test fails.

### Pitfall 5: cards-mode format compared with the high bit masked
**What goes wrong:** an ordinary load accepts a cards state or vice versa.
**Why it happens:** an `& 0x7FFFFFFF` convenience.
**How to avoid:** compare the full word exactly to `SCHWAY__STATE_FORMAT | 0x80000000u` or
`SCHWAY__STATE_FORMAT`.
**Warning signs:** cross-mode load returns OK and corrupts card state.

### Pitfall 6: ratchet set by derivation
**What goes wrong:** `state.bytes` is set to `3757754 + 4` without running the producer, and the
hosted preflight rejects it on the first head.
**Why it happens:** the arithmetic is obvious.
**How to avoid:** run the producer command and record `state_bytes=`; the expected value is
3,757,758, but evidence is the command, exit status and output.
**Warning signs:** `Stable state size preflight` fails.

## Code Examples

### Size-tagged options validation (follow `src/instance.c`)

```c
uint32_t flags = 0u;
if (options != NULL) {
    if (schway__instance_check_size(options, SCHWAY__STATE_OPTIONS_SIZE_FIRST,
                                    (uint32_t)sizeof *options) != SCHWAY_STATUS_OK) {
        return SCHWAY_STATUS_ERR_STRUCT_SIZE;
    }
    if (options->reserved0 != 0u || options->reserved1 != 0u ||
        (options->flags & ~allowed) != 0u) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    flags = options->flags;
}
```

### Body CRC moves automatically

```c
static uint32_t body_crc(const uint8_t *b, size_t size)
{
    return schway__crc32_update(0u, b + SCHWAY__STATE_HEADER_SIZE,
                                size - SCHWAY__STATE_HEADER_SIZE);
}
```
Source `[VERIFIED: src/state.c:168-172]`. Changing the header-size macro is sufficient.

### Fork oracle (verbatim shapes to copy)

- `frame_hash` reads VRAM via `schway_get_video` `[VERIFIED: tests/core/test_state.c:177-191]`.
- `save` sizes from `schway_state_size` `[VERIFIED: tests/core/test_state.c:165-174]`.
- PCM drain with capacity: `schway_get_audio` with `audio.capacity` and read `written`/`dropped`
  `[VERIFIED: tests/core/test_run.c:325-335]`; the runner's canonical frame buffers are 887 pairs
  (`SCHWAY__PAL_MAX_PAIRS`) `[VERIFIED: src/internal.h:52]` `#define SCHWAY__PAL_MAX_PAIRS 887u`.
- Runner's per-pair little-endian bytes `[VERIFIED: runner/main.c:1644-1652]`.

Fork test shape (no-content, `tests/core/test_state.c`): two instances A and B. Run A to K=30,
drain with capacity 887, assert `dropped == 0` and a second drain writes 0, save S. Restore S into
B and assert `save(B) == S`. For each of the next 30 frames: run A one frame, drain into a local
buffer, hash the PCM bytes (4 LE bytes per pair), `save(A)` and hash the body; run B one frame,
drain and hash, `save(B)` and hash; assert frame hash, PCM hash and body bytes equal every frame.

SPU fork (`tests/fixtures/boot_tests.c`): add a dispatcher case that reads `spu_tone.exe`, runs to
K=60, then applies the same three oracles for N=30 frames. The dispatcher is a plain `strcmp`
chain ending in `CHECK_DONE()` `[VERIFIED: tests/fixtures/boot_tests.c:1551-1605]`; `run_frame`,
`read_file`, `make` already exist. Register it as `fixtures.boot.spu_fork` in
`tests/fixtures/tests.cmake` next to the other `schwaystation-test-boot` cases
`[VERIFIED: tests/fixtures/tests.cmake:1081-1104]` and in `tests/fixtures/inventory.txt` (sorted).

Cards fork: save with `schway_state_options{INCLUDE_CARDS}`, perform a completed card write (the
existing card tests use the SIO byte path and `schway_load_memcard`), load, then assert
`slot[0].bytes`, `slot[4].bytes`, fresh bits and `schway_memcard_generation` for slots 1 and 2.

## Runtime State Inventory

Not a rename/refactor/migration phase. No stored strings, live service config, OS registrations,
secret names or build artifacts embed a renamed identity. One persisted binary format changes
(format 21 → 22), which is the intended one-way break; no data migration path is added (older
states are rejected).

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | The expected ordinary size after the header growth is 3,757,758 (3,757,754 + 4) | Verbatim constants; ratchet | If the producer prints another value, set the bound to the producer's exact value; the producer wins |
| A2 | The cards absolute size is 3,757,758 + 262,152 = 4,019,910 | Cards section | The test must derive it from `schway_state_size`, not hardcode; only the ceiling assertion uses 4,194,304 |
| A3 | Body bytes and therefore `hashes.txt` state hashes are unchanged by the header growth | Fork/ratchet | If a body field is accidentally moved, hashes change and every lane disagrees; the fork/visit tests catch it |

## Open Questions (RESOLVED)

1. **Will the hosted `size.wasm` value be known before the change is pushed?**
   - What we know: the hosted WASI producer is authoritative and runs before fixtures
     `[VERIFIED: .github/workflows/ci.yml:878-882]`; a local task container is only an estimate.
   - What's unclear: the exact new byte count.
   - Recommendation: push with the old bound, read the measured value from the failed producer job,
     then update floor/ceiling and the dated reason with that run URL.
   - **Resolved:** plan 20-05 records the hosted WASI measurement from the producer run; the old bound
     is pushed first and the measured value replaces it with the run URL in the reason.

2. **Should the fork tests be new cases or assertions inside existing cases?**
   - What we know: CONTEXT says the no-content fork lives in `tests/core/test_state.c` and the SPU
     fork in `tests/fixtures/boot_tests.c`; rule 14 wants inventories landed early.
   - What's unclear: whether per-plan CI is run (a registered case with no body exits 2).
   - Recommendation: write the two new cases in the same plan that registers them; extend
     `state.round_trip` for the cards fork to avoid a third inventory line.
   - **Resolved:** plan 20-02 adds `core.state.fork_no_content` and `fixtures.boot.spu_fork` with
     their bodies, registrations and inventory lines in the same change; the cards fork extends
     `state.round_trip` in plan 20-04.

3. **Does the `_with` family need NULL-options tests beyond `size_with` returning 0?**
   - What we know: CONTEXT fixes `size_with(NULL) == 0`; the other three delegate.
   - Recommendation: cover NULL, short size, unknown flag and not-allowed flag for all four in
     `tests/api/v12.c`.
   - **Resolved:** plan 20-03 extends `tests/api/v12.c` with NULL, short-size, unknown-flag and
     not-allowed-flag coverage for all four entry points, including the locked convention that
     `schway_state_size_with` returns 0 for every invalid option.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| CMake ≥ 3.25 | build/test | ✓ (repo presets) | see `CMakePresets.json` | — |
| C compiler (C17) | build | ✓ | project default | — |
| CTest | tests | ✓ | part of CMake | — |
| Hosted GitHub runner | `state.bytes` / `size.wasm` ratchets | ✓ | ubuntu-26.04 x64 / WASI | Local producer for `state.bytes` preflight; `size.wasm` is hosted-only |
| `act` | optional local workflow routing | not checked | — | hosted run remains required |

No missing dependency blocks the phase. The only hosted-only producer is `size.wasm`.

## Validation Architecture

Nyquist validation is disabled for this project; this section is included only because it adds
concrete value for the planner.

### Test Framework
| Property | Value |
|----------|-------|
| Framework | CTest + in-tree `CHECK` macros (`tests/check.h`) |
| Config file | `CMakePresets.json` / `cmake --workflow --preset ci` |
| Quick run command | `cmake --preset ci && cmake --build build/ci --target schwaystation-test-state schwaystation-test-run && build/ci/tests/schwaystation-test-state state.rejects` |
| Full suite command | `cmake --workflow --preset ci` |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| STATE-01 | fork continuation | unit | `build/ci/tests/schwaystation-test-state state.fork_no_content` | ❌ Wave 0 (new case) |
| STATE-01 | SPU continuation | unit | `build/ci/tests/schwaystation-test-boot spu_fork <fixtures>` | ❌ Wave 0 (new case) |
| STATE-02 | header/version/behaviour/CRC refusals | unit | `... test-state state.rejects` | ✅ |
| STATE-02 | visit covers header | unit | `... test-state state.visit` | ✅ (update) |
| STATE-03 | disc mismatch + override | unit | `tests/api/v12.c`, `test-state state.rejects` | ❌ v12 / partial |
| STATE-04 | cards mode + size delta + generation | unit | `... test-state state.round_trip` (extended) | ✅ (extend) |
| STATE-05 | record sweep + visit equality | unit | `... test-state state.record_sweep state.visit` | ✅ (update) |
| STATE-06 | size ratchet | hosted | `Stable state size preflight` workflow step | ✅ |

### Sampling Rate
- **Per task commit:** build the touched targets and run the touched cases.
- **Per wave merge:** `ctest --test-dir build/ci -R 'core.state|gpu.state|gpu.transfer|abi.api_v12|fixtures.gpu_motion'`.
- **Phase gate:** full `cmake --workflow --preset ci` green plus the hosted preflights.

### Wave 0 Gaps
- [ ] `tests/core/test_state.c` new fork case + registration.
- [ ] `tests/fixtures/boot_tests.c` SPU fork case + registration.
- [ ] `tests/api/v12.c` + `tests/abi/tests.cmake` block + `tests/abi/inventory.txt` line.
- [ ] `tests/core/inventory.txt` / `tests/fixtures/inventory.txt` new lines (sorted).
- [ ] `tests/header/header.c` and `header.cpp` pins for the new names and struct.

## Plan Decomposition (rule 14, 30-minute budget)

All plans are **sequential**: they share `src/state.c`, `include/schwaystation.h`, or a behavior
that must land before the next test can pass. There is no safe parallel wave in this phase.

**Plan 01 — v22 format, options API and cards code ("skeleton", sequential)**
- `include/schwaystation.h`: options struct, two flags, four `_with` prototypes, status 15, API 12.
- `src/internal.h`: `SCHWAY__STATE_FORMAT 22u`; add `SCHWAY__STATE_OPTIONS_SIZE_FIRST 16u` and
  layout asserts.
- `src/state.h`: header size 24; `flags` on `schway__state_io`; `schway__state_block`; typed
  header names.
- `src/state.c`: header offsets, header VISIT/RECORD branch, options validation, `_with` family,
  load order + behaviour check + `LOAD_IGNORE_DISC`, cards section + generation bump, format high
  bit.
- `src/instance.c`: `schway_status_string` case.
- `runner/main.c`: `STATE_HEADER_SIZE 24`.
- `tests/gpu/gpu_tests.c`, `tests/gpu/spans.c`: `schway__state_seal` + offset fix;
  `transfers.c` offset fix; `tests/fuzz/memcard.c` offset fix.
- Existing test constants: `H_TOTAL 16`, `H_BODY_CRC 20`, new `H_BEHAVIOUR 12`; public versions
  22/21; `test_visit`/SPU visit expectations.
- `tests/api/v11.c` pins `>= 11`; new `tests/api/v12.c`; `tests/abi/tests.cmake` block;
  `tests/abi/inventory.txt` line; `tests/header/header.c`/`.cpp` pins.
- `docs/embedding.md`: 24-byte layout, status table, visit contract, API 12/format 22/behaviour 21.
- CMake registration + inventory for the two new fork cases (bodies written here, since they need
  only the ordinary save/load that already works).
- Preflight: the stale-constant grep; build and run the touched cases.
This plan is the largest; if measured over 30 minutes, split at the `src/state.h`/`src/state.c`
seam and keep the cards section (and its tests) in the second half.

**Plan 02 — cards tests, fork coverage and docs**
- Extend `state.round_trip` (or add `core.state.cards`) for the cards fork: save with cards, write
  a card, load, assert bytes, fresh bits and bumped generations.
- Add the cards visit/reject negative controls (`state.visit`, `state.rejects`, `state.record_sweep`).
- `docs/saves.md`: cards mode, rollback hazard, generation bump.
- `.planning/preparation/DECISIONS.md`: dated DEC.62/DEC.67 amendment.
- `.planning/preparation/PSX-PERIPHERALS-AND-SAVES.md:197`: amend the "not the released contract"
  sentence and cite STATE-04.
- `docs/runner.md:566`, `docs/cheats.md:52`: 24-byte header.

**Plan 03 — ratchet and phase verification**
- Local producer: `cmake --preset ci`, build `schwaystation-test-state`, run `state.stable_bytes`,
  record exit status + `state_bytes=`; set `quality.json` `state.bytes` floor=ceiling and add a
  dated reason naming the command.
- Hosted `Stable state size preflight` on the same head; if it disagrees, its value wins; add the
  run URL to the reason.
- Hosted WASI producer: read its measured `size.wasm`, update floor=ceiling and add a dated reason
  with the run URL.
- Confirm `hashes.txt` state hashes are unchanged by the header growth.
- Full `cmake --workflow --preset ci` and phase gate.

## Highest-Risk Step and Cheapest Preflight

**Highest risk:** the VISIT contract change. It is a public documented sequence, it forces four
offset-using test helpers to change, and a stale `H_TOTAL`/`H_BODY_CRC` constant silently writes
the wrong word. A mistake surfaces as a confusing status mismatch in a GPU or card test, not at
compile time.

**Cheapest preflight (run before any hosted run):**

```sh
grep -rnE 'SCHWAY_API_VERSION ==|STATE_HEADER_SIZE 20|#define H_TOTAL 12|#define H_BODY_CRC 16|\+ 16u' src runner tests include
```

then build and run the touched cases locally:

```sh
cmake --preset ci
cmake --build build/ci --target schwaystation-test-state schwaystation-test-run \
  schwaystation-test-gpu schwaystation-test-gpu-transfer schwaystation-test-gpu-spans
build/ci/tests/schwaystation-test-state state.rejects
build/ci/tests/schwaystation-test-state state.visit
build/ci/tests/schwaystation-test-state state.stable_bytes
```

This catches a stale constant in seconds; the hosted matrix is only needed for the two ratchet
measurements and the big-endian lane.

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| One format number for layout and behaviour | separate behaviour revision in the header | Phase 20 | A body-preserving format bump no longer claims a behaviour change |
| Cards always outside states | explicit `INCLUDE_CARDS` mode | Phase 20 | TAS hosts can fork card state; ordinary states stay small and rollback-safe |
| Visitor covers the body only | visitor covers header + body | Phase 20 | Hosts can reproduce the whole buffer except the CRC slot |

**Deprecated/outdated:** format 21 states are rejected; there is no cross-version load path by
design.

## Sources

### Primary (HIGH confidence)
- `src/state.c`, `src/state.h`, `src/internal.h`, `src/card.c`, `src/card.h`, `src/instance.c`,
  `include/schwaystation.h` — read this session; line-cited throughout.
- `runner/main.c:1644-1719`, `1673-1675` — audio and state hashing shapes; header size.
- `tests/core/test_state.c`, `tests/core/test_run.c`, `tests/gpu/*.c`, `tests/fixtures/boot_tests.c`,
  `tests/api/v11.c`, `tests/header/header.c`/`.cpp`, `tests/abi/*`, `tests/cmake/*.cmake` — read
  this session.
- `quality.json`; `.github/workflows/ci.yml:502-518,878-882`.
- `docs/embedding.md:658-715,726-727`; `docs/runner.md:566`; `docs/cheats.md:52`;
  `docs/saves.md:17-31`; `.planning/preparation/DECISIONS.md:126,131,171`;
  `.planning/preparation/PSX-PERIPHERALS-AND-SAVES.md:197`.
- `.planning/phases/20-deterministic-save-state-format-and-visitor/20-CONTEXT.md`.

### Secondary (MEDIUM confidence)
- None needed; this phase adds no external API surface.

### Tertiary (LOW confidence)
- None.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — no dependencies; all use is in-tree and line-verified.
- Architecture: HIGH — the walk, options pattern, cards fields and load order are all read from
  the current source.
- Pitfalls: HIGH — the VISIT-branch and offset-ripple pitfalls are visible in the current code and
  its callers.

**Research date:** 2026-12-11
**Valid until:** 2027-01-10 (stable in-tree API; re-check if `src/state.c` changes before execution)
