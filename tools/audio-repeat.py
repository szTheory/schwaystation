#!/usr/bin/env python3
"""Find repeated audio in a 44.1 kHz stereo s16le capture.

Why: a repeating jingle can come from the emulated sound state, from the game's
own loop, or from a frontend replaying a buffer. The headless runner's captured
PCM is the emulated stream; if a repeat is absent there, the core did not produce
it.

Three detectors, cheapest first, because they fail differently:
  1. exact block duplicates at the PAL per-frame size (887 stereo pairs): a
     frontend that replays a buffer emits bit-identical samples.
  2. fingerprint repeats: 20 ms frames described by an RMS bucket and a
     zero-crossing bucket, hashed in 0.5 s runs. Catches near-identical repeats.
  3. lagged correlation, only over the candidates 2 proposes, so cost stays
     linear in candidates rather than quadratic in the audio.

Silence is excluded: silence matching silence is not a repeat.

Capture with a test-hook runner (SCHWAY_RUN_TEST_HOOKS), which is the only build
that exposes the PCM dump:

  schwaystation-run-test --bios BIOS --disc DISC --frames N \
      --hash-audio --test-audio-file out.pcm
  python3 tools/audio-repeat.py out.pcm
  python3 tools/audio-repeat.py --self-test

The self-test plants a repeat and requires detection. Run it before trusting a
negative result: an earlier version of this detector silently missed an exact
repeat because its window grid was not aligned to the copy.
"""
import hashlib
import random
import sys
import tempfile
from array import array

SR = 44100
PAL_PAIRS = 887
HOP = 882          # 20 ms
RUN = 25           # 0.5 s of frames


def load(path):
    a = array("h")
    with open(path, "rb") as f:
        a.frombytes(f.read())
    if sys.byteorder == "big":
        a.byteswap()
    return a


def exact_blocks(stereo):
    n = PAL_PAIRS * 2
    seen = {}
    dups = []
    for i in range(0, len(stereo) - n + 1, n):
        block = stereo[i:i + n]
        if not any(block):
            continue
        h = hashlib.sha1(block.tobytes()).hexdigest()
        t = i / (SR * 2)
        if h in seen:
            dups.append((seen[h], t))
        else:
            seen[h] = t
    return dups


def features(mono):
    out = []
    for s in range(0, len(mono) - HOP + 1, HOP):
        seg = mono[s:s + HOP]
        e = (sum(v * v for v in seg) / HOP) ** 0.5
        b = 0 if e < 16 else int(e).bit_length()
        zc = 0
        prev = seg[0]
        for v in seg[1:]:
            if (v >= 0) != (prev >= 0):
                zc += 1
            prev = v
        out.append((b, zc // 8))
    return out


def fingerprint_repeats(mono, min_gap=0.5):
    f = features(mono)
    seen = {}
    pairs = []
    for i in range(0, len(f) - RUN + 1):
        run = f[i:i + RUN]
        if max(b for b, _ in run) < 5:
            continue
        h = hash(tuple(run))
        t = i * HOP / SR
        if h in seen:
            j = seen[h]
            if t - j >= min_gap:
                pairs.append((j, t))
        else:
            seen[h] = t
    return pairs


def lagged(mono, t1, t2, win=0.25, max_lag=400):
    w = int(win * SR)
    i = int(t1 * SR)
    j = int(t2 * SR)
    a = mono[i:i + w]
    if len(a) < w or j + w > len(mono):
        return 0.0, 0
    best = -1.0
    best_lag = 0
    for lag in range(-max_lag, max_lag + 1, 2):
        b0 = j + lag
        if b0 < 0 or b0 + w > len(mono):
            continue
        b = mono[b0:b0 + w]
        num = sa = sb = 0
        for k in range(0, w, 3):
            x = a[k]
            y = b[k]
            num += x * y
            sa += x * x
            sb += y * y
        if sa and sb:
            c = num / ((sa ** 0.5) * (sb ** 0.5))
            if c > best:
                best = c
                best_lag = lag
    return best, best_lag


def report(path):
    stereo = load(path)
    mono = stereo[0::2]
    print(f"# {path}: {len(mono)} mono samples, {len(mono) / SR:.2f}s")
    d = exact_blocks(stereo)
    print(f"# exact {PAL_PAIRS}-pair block duplicates: {len(d)}")
    for a, b in d[:8]:
        print(f"  {a:7.3f}s == {b:7.3f}s")
    cand = fingerprint_repeats(mono)
    print(f"# fingerprint repeat candidates: {len(cand)}")
    confirmed = []
    for t1, t2 in cand[:10]:
        c, lag = lagged(mono, t1, t2)
        if c > 0.90:
            confirmed.append((c, t1, t2, lag))
    confirmed.sort(reverse=True)
    print(f"# confirmed (corr > 0.90): {len(confirmed)}")
    for c, t1, t2, lag in confirmed[:10]:
        print(f"  corr={c:.4f} {t1:7.2f}s {t2:7.2f}s gap={t2 - t1:6.2f}s lag={lag}")
    return len(d), len(confirmed)


def self_test():
    random.seed(7)
    n = 6 * SR
    base = [random.randint(-8000, 8000) for _ in range(n)]
    base[4 * SR:5 * SR] = base[2 * SR:3 * SR]
    st = array("h")
    for v in base:
        st.append(v)
        st.append(v)
    with tempfile.NamedTemporaryFile(suffix=".pcm", delete=False) as fh:
        fh.write(st.tobytes())
        path = fh.name
    d, c = report(path)
    ok = c >= 1
    print("self-test:", "PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    if "--self-test" in sys.argv:
        sys.exit(0 if self_test() else 1)
    if len(sys.argv) != 2:
        print("usage: audio-repeat.py FILE | --self-test", file=sys.stderr)
        sys.exit(2)
    report(sys.argv[1])
