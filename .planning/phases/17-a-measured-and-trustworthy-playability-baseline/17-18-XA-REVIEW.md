# Plan 17-18 XA normalization source review

**Verdict:** Clean; no findings.

**Reviewed source revision:** `c5f56e06aaaf00aed5bfd112f9958a446d062f03`.
**Test revision:** `cf32522b54bad5e3e884995fa50fdee395cce425`.
**Scope:** `tools/gen_disc.py`, `tests/fixtures/media_generator.py`,
`tests/fixtures/tests.cmake`, and `tools/gen_ecm.py` as the independent EDC reference.

The producer validates the complete input size and every duplicate coding-byte pair before writing the file. It
sets the existing coding fields first, zeros the complete 20-byte Form 2 padding range `[2312,2332)`, then
recomputes EDC over `[0,2332)` and stores its 32-bit value little-endian at `[2332,2336)`. The local integer
algorithm matches the existing reference in `tools/gen_ecm.py`: initial value zero and reflected polynomial
`0xD8018001`. The encoder subprocess completes before normalization; normalization still runs before media
coverage validation and manifest creation. The existing EOF submode bits and all 2,304 audio bytes remain intact.

The regression compares varied padding and stale EDC inputs against an oracle loaded from the existing ECM
implementation, checks every padding byte and EDC byte, mutates subheader and payload bytes, and checks idempotence.
It also verifies malformed lengths and a duplicate-coding mismatch in a later sector leave the input file
unchanged. The existing `fixtures.disc.media_normalize` name and command remain intact; only its fault-prevented
comment changed, so the portable CTest inventory is unchanged.

**Confidence and limits:** The source and regression establish deterministic normalization and preservation of
the specified fields. They do not establish hardware-tested behavior or claim that padding is semantically
unobservable on hardware; that remains a source-supported inference. No topology, quality-bound, or TUNE-10
completion claim is made here.
