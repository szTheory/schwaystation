---
phase: 23-bk2-and-pjm-import
reviewed: 2026-12-15T21:05:00Z
depth: standard
files_reviewed: 10
files_reviewed_list:
  - runner/import.c
  - runner/import.h
  - runner/main.c
  - runner/CMakeLists.txt
  - tests/runner/test_import.c
  - tests/runner/tests.cmake
  - tests/runner/inventory.txt
  - docs/runner.md
  - docs/importing-movies.md
  - README.md
findings:
  critical: 0
  warning: 3
  info: 4
  total: 7
  necessity: 0
status: issues_found
---

# Phase 23: Code Review Report

**Reviewed:** 2026-12-15T21:05:00Z
**Depth:** standard
**Files Reviewed:** 10
**Status:** issues_found

## Summary

The runner-side importers were reviewed at standard depth: the BK2 zip container and LogKey/record
parsers, the PJM header/record parser, the shared-grammar translation, memory ownership, and the
CLI/exit-status wiring. The untrusted-input arithmetic was traced specifically for bounds and 32-bit
overflow: every archive offset/size addition is widened to `uint64_t` before comparison; the local
header, central directory, and decoded-entry windows are checked before use; the PJM record loop is
bounded by `required <= size - controller_offset`; the deflate output buffer is sized to the declared,
capped uncompressed size and its result is required to equal that size. No out-of-bounds read/write or
memory-safety defect was found in either importer, and error paths free every allocation.

The defects found are in the phase's integration tests and in project-convention compliance. The most
material one is that many BK2/PJM refusal assertions match the expected token against the whole stderr
stream, which includes the generated file path; several fixtures are named with the very token being
asserted, so those assertions pass even if the refusal message is wrong or absent from the message. One
case is also asserting the wrong control byte.

No necessity findings were recorded (the reference rubric was read; the redundant bound checks are
trust-boundary/defense-in-depth, which the rubric's negative space excludes).

## Warnings

### WR-01: Refusal assertions match the generated file path, so they are vacuous

**File:** `tests/runner/tests.cmake:2669-2675, 2891-2898`
**Issue:** Both `refused()` helpers in the `import_bk2` and `import_refusals` cases test
`fragment.lower() not in result.stderr.lower()`. The runner prints `invalid movie <path> at line ...:
<reason>` to stderr, so the path is part of the string being searched. Many fixtures are named with
the expected token, making the assertion vacuous:

- `tests/runner/tests.cmake:2935-2936` `savestate-flag.pjm` / `savestate-offset.pjm` vs `"savestate"`
- `tests/runner/tests.cmake:2937` `text-format.pjm` vs `"text"`
- `tests/runner/tests.cmake:2987,2991` `savestate-entry.bk2` / `savestate-header.bk2` vs `"savestate"`
- `tests/runner/tests.cmake:3004` `platform-gb.bk2` vs `"GB"`
- `tests/runner/tests.cmake:3014` `bad-axis.bk2` vs `"axis"`
- `tests/runner/tests.cmake:3021` `duplicate-header.bk2` vs `"duplicate"`
- `tests/runner/tests.cmake:3068-3074` `zip64.bk2`, `encrypted.bk2`, `method.bk2` vs `"ZIP64"`, `"encrypt"`, `"method"`
- `tests/runner/tests.cmake:2689` `savestate.bk2` vs `"savestate"`; `tests/runner/tests.cmake:2841-2848`
  the same metadata filenames; `tests/runner/tests.cmake:2853` `reset.bk2` vs `"Reset"`

For example `bad-axis.bk2` contains `axis`, so the test would pass even if the refusal were an
unrelated message. The phase's own comment says these refusals must "name the offending token,
feature or field"; the checks do not prove that.
**Fix:** Match against the message only, not the path. Either assert a message-specific substring
(e.g. `"BK2 axis value is malformed"`, `"PJM control function"`), or strip the path from stderr
before matching, or give fixtures neutral names that do not contain any expected fragment.

### WR-02: `control-reset` integration case uses the wrong control byte, masked by the path match

**File:** `tests/runner/tests.cmake:2942`
**Issue:** `refuse_pjm("control-reset", pjm_bytes(1, records=((0, 0, 2),)), "Reset")` builds a PJM
record whose control byte is `2`. `control_name` maps bit 0 to `Reset` and bit 1 to `lid`
(`runner/import.c:186-196`), so the runner actually reports `PJM control function lid is unsupported`.
The assertion still passes only because the temporary path `control-reset.pjm` contains `reset`
(WR-01). Verified by running the built runner on the generated fixture: the message is
`PJM control function lid is unsupported` with exit 9. The integration test therefore does not
exercise the Reset naming it claims to, and would fail once the path-match defect is fixed.
**Fix:** Use control byte `1` (bit 0 = Reset) for the `control-reset` case, or assert the `lid`
message for byte `2`, and apply the path-stripping fix from WR-01 so the assertion is real.

### WR-03: Planning-artifact IDs referenced in code comments violate the project style rule

**File:** `runner/import.c:27, 32, 113, 145, 183, 547`
**Issue:** Six comments cite `23-RESEARCH.md section 1` (for example
`/* Header flag bits. Source: PSXjin PsxCommon.h MOVIE_FLAG_*, cited in 23-RESEARCH.md section 1. */`).
The project style rule says: "No planning IDs or other emulators' identifiers in code, test names or
user docs," and the sanctioned source-citation form is "a document, or a `.planning/preparation`
section." `23-RESEARCH.md` is a phase artifact, not a document or a `.planning/preparation` section.
**Fix:** Cite the external source directly (e.g. "PSXjin PsxCommon.h MOVIE_FLAG_*", "BizHawk
PSXSchema.cs / Nymashock.cs at fc90c78", "TASVideos EmulatorResources/PSXjin/PJM") or move the
research-doc pointers into `docs/importing-movies.md`, which is where the format contract is published.

## Info

### IN-01: "Source record i applies before frame i+1" is ambiguous about the index base

**File:** `docs/importing-movies.md:11-12` (also `docs/runner.md:328-329`)
**Issue:** The docs say "source record *i* is applied before our frame *i+1*". The code maps the
first source record to frame 1 (`runner/import.c:340` uses `index + 1`; `runner/import.c:1125` uses
`record_number`, which starts at 1), i.e. the formula holds only for a **0-based** `i`. A reader who
takes "record i" as 1-based (the natural reading, and the convention the input-script `FRAME` column
uses) will expect a one-frame shift that does not happen.
**Fix:** Say explicitly "source record 0 (the first) applies before frame 1; in general record *i*
(0-based) applies before frame *i+1*", matching the wording used for the input-script snapshot.

### IN-02: Redundant/unreachable bounds branches

**File:** `runner/import.c:505-507, 786-787`
**Issue:** `if (group_index >= BK2_MAX_GROUPS)` inside `bk2_parse_logkey` is unreachable: `group_total`
was already rejected when `> BK2_MAX_GROUPS` (`runner/import.c:489-493`), and the outer loop runs at
most once per `#`, so `group_index <= group_total <= 3`. Separately, in `bk2_read_entries`
`(uint64_t)at + 46u > (uint64_t)size` is implied by the preceding `... > central_end` check, because
`central_end <= size` was already established at `runner/import.c:779-782`.
**Fix:** Remove the dead group-count branch (keep the earlier check) and the redundant size comparison;
or leave a one-line comment saying the earlier check makes them unreachable, so a future reader does
not assume they guard a real state.

### IN-03: BK2 record parsing treats `|` as ignorable noise and never validates group delimiters

**File:** `runner/import.c:644-646, 695-700`
**Issue:** Before every control the parser skips any run of `|`, and after the controls it skips any
remaining trailing `|`. The doc says a frame line "carries one `|` after each group's values", but the
parser accepts records with missing or extra group delimiters (values are read by token count, not by
delimiter position). A malformed record is imported rather than refused, and a `|` placed inside a
boolean run is skipped instead of being read as a (pressed) value.
**Fix:** Count and consume exactly one group delimiter before each group's first control, and require
the expected number of `|` separators between groups, so a record whose delimiter structure does not
match the LogKey is refused by name instead of being silently reinterpreted.

### IN-04: Encryption check inspects only general-purpose flag bit 0 of the central directory

**File:** `runner/import.c:1182-1185` (with `runner/import.c:793`)
**Issue:** The reader refuses only when bit 0 of the central-directory general-purpose flags is set.
Strong encryption (bit 6) and the "patched data" bit (bit 5) are not considered, and the local
header's flags/method are never compared with the central directory's. A ZIP using strong encryption
would be treated as ordinary stored/deflated data and refused later with a misleading format message
(e.g. "BK2 LogKey has no control groups") rather than "entry is encrypted". This is a diagnostics
gap, not a memory-safety issue, since decode is still bounds-checked and size-checked.
**Fix:** Refuse when `(flags & 0x0040u)` (strong encryption) or `(flags & 0x0020u)` (patched) is set,
and reject a local-header method/flags that disagrees with the central directory before decoding.

---

_Reviewed: 2026-12-15T21:05:00Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
