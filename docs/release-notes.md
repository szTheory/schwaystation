# Release-notes compatibility block

Every release body must carry the block below, so an embedder can read one release and learn whether anything
they depend on moved. The block is maintained here; automation that appends it to the published body is recorded
as a todo rather than guessed at (see `.planning/todos/pending/`), because the first attempt broke the release
rehearsal and the release path is the wrong place to experiment.

**Update this file in the same pull request as any change to one of the five lines.** If nothing moved, leave
the line saying `unchanged` and carry the same version forward — that sentence is the answer a pinned consumer
is looking for, and it is worth stating every release rather than leaving it out.

## The block

### Compatibility

- **API:** 12 — unchanged.
- **ABI:** 1 — unchanged.
- **Behaviour revision:** 21 — unchanged.
- **Video format:** unchanged — 15-bit `0BBBBBGGGGGRRRRR` `uint16_t` host-order, or packed 24-bit RGB, at the
  emulated display resolution.
- **Audio timing:** unchanged — 44,100 stereo pairs per second, one pair per 768 CPU cycles.

## What each line means

- **API** is `SCHWAY_API_VERSION` in `include/schwaystation.h`. A change means a name was added or a size-tagged
  field was appended; a program built against an earlier header still runs. State the new number and what
  changed.
- **ABI** is reported by `schway_get_versions`. Say what changed if it ever does.
- **Behaviour revision** is the internal value that moves when the same inputs give different frames, audio or
  states. **A change here invalidates saved states and recorded movies**, so it matters more to a consumer than
  any other line; say the new number and what moved.
- **Video format** covers pixel layout, channel order and the mask bit, and the frame dimensions a host should
  expect. The format prose lives in `embedding.md`.
- **Audio timing** covers the sample rate, the cycle cost of a stereo pair, and the per-frame queue. The timing
  prose lives in `embedding.md`.

## Where it appears

`docs/maintaining.md` § "How a release happens" carries the step. The release body is the only place a consumer
sees it: `CHANGELOG.md` is generated from commit subjects and cannot carry prose that no commit wrote.
