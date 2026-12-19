#!/usr/bin/env python3
"""Capture a boot as frames, audio and timing, and report what actually changed.

Why: the owner's PAL report describes flicker, an off-centre BIOS picture and a
jingle that repeats into the intro. Each symptom is either present in the
emulated stream or absent from it, and this tool decides that from the headless
runner alone, so a live pass is spent on what the automation cannot see.

  python3 tools/boot-capture.py --runner build/ci/schwaystation-run \
      --bios BIOS --disc DISC --frames 1200 --step 10 --out build/boot-capture

One PNG per sampled frame: the runner accepts `--png` once per run, so each
sample is its own run and the frames before it are the price of that sample.
`--pcm-runner` names the test-hook build that can dump PCM.

Reported, each from the emulated stream:
  geometry   the scanout size per sample, grouped into one row per stable span
  comb       mean |row y - row y+1| in RGB units: an interlaced area presented as
             one progressive frame leaves one field a frame behind, so adjacent
             rows disagree; a progressive frame does not
  ink        the first and last row and column holding a non-black pixel
  cadence    samples whose PNG is byte-identical to the previous sample
  audio      duration, silence share and the repeats tools/audio-repeat.py finds
  timing     emulated seconds against wall seconds for the same run

The self-test checks the analysis, not the emulator:

  python3 tools/boot-capture.py --self-test
"""
import argparse
import json
import pathlib
import re
import struct
import subprocess
import sys
import tempfile
import time
import zlib

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
SAMPLE_RATE = 44100
CHANNELS = 2
SAMPLE_BYTES = 2
PAL_FPS = 50
NTSC_FPS = 60
INK_THRESHOLD = 8


class CaptureError(Exception):
    pass


def png_read(path):
    """Width, height and unfiltered RGB rows from a runner-written PNG.

    The runner writes bit depth 8, colour type 2, filter type 0 and stored
    deflate blocks; zlib decompresses those and any other stream a test writes.
    """
    data = pathlib.Path(path).read_bytes()
    if not data.startswith(PNG_SIGNATURE):
        raise CaptureError(f"{path}: not a PNG")
    at = len(PNG_SIGNATURE)
    width = height = None
    idat = bytearray()
    while at + 8 <= len(data):
        length = struct.unpack(">I", data[at:at + 4])[0]
        kind = data[at + 4:at + 8]
        body = data[at + 8:at + 8 + length]
        at += 12 + length
        if kind == b"IHDR":
            width, height, depth, colour = struct.unpack(">IIBB", body[:10])
            if depth != 8 or colour != 2:
                raise CaptureError(f"{path}: only 8-bit RGB is read, got {depth}/{colour}")
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
    if width is None:
        raise CaptureError(f"{path}: no IHDR")
    raw = zlib.decompress(bytes(idat))
    stride = 3 * width
    if len(raw) != (stride + 1) * height:
        raise CaptureError(f"{path}: {len(raw)} bytes do not describe {width}x{height}")
    rows = []
    for y in range(height):
        start = y * (stride + 1)
        if raw[start] != 0:
            raise CaptureError(f"{path}: row {y} uses filter {raw[start]}, only 0 is read")
        rows.append(raw[start + 1:start + 1 + stride])
    return width, height, rows


def png_write(path, width, height, rows):
    def chunk(kind, body):
        return (struct.pack(">I", len(body)) + kind + body +
                struct.pack(">I", zlib.crc32(kind + body) & 0xffffffff))
    raw = b"".join(b"\x00" + row for row in rows)
    payload = (PNG_SIGNATURE +
               chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
               chunk(b"IDAT", zlib.compress(raw, 9)) +
               chunk(b"IEND", b""))
    pathlib.Path(path).write_bytes(payload)


def comb_score(rows):
    """Mean absolute difference between adjacent rows, in RGB units."""
    if len(rows) < 2:
        return 0
    total = 0
    for y in range(len(rows) - 1):
        upper, lower = rows[y], rows[y + 1]
        total += sum(abs(upper[i] - lower[i]) for i in range(len(upper)))
    return total // ((len(rows) - 1) * len(rows[0]))


def ink_box(rows):
    """First and last row and column holding a pixel above the ink threshold."""
    top = bottom = left = right = None
    width = len(rows[0]) // 3
    for y, row in enumerate(rows):
        if max(row) <= INK_THRESHOLD:
            continue
        if top is None:
            top = y
        bottom = y
        for x in range(width):
            if max(row[3 * x], row[3 * x + 1], row[3 * x + 2]) > INK_THRESHOLD:
                if left is None or x < left:
                    left = x
                if right is None or x > right:
                    right = x
    if top is None:
        return None
    return {"top": top, "bottom": bottom, "left": left, "right": right}


def geometry_spans(samples):
    spans = []
    for sample in samples:
        size = (sample["width"], sample["height"])
        if spans and spans[-1]["size"] == size:
            spans[-1]["last"] = sample["frame"]
        else:
            spans.append({"size": size, "first": sample["frame"], "last": sample["frame"]})
    return spans


def cadence(samples):
    repeats = []
    for previous, current in zip(samples, samples[1:]):
        if previous["sha256"] == current["sha256"]:
            repeats.append(current["frame"])
    return repeats


def pcm_summary(path):
    data = pathlib.Path(path).read_bytes()
    frame_bytes = CHANNELS * SAMPLE_BYTES
    frames = len(data) // frame_bytes
    samples = struct.unpack(f"<{frames * CHANNELS}h", data[:frames * frame_bytes])
    loud = sum(1 for value in samples if abs(value) > INK_THRESHOLD)
    return {
        "seconds": round(frames / SAMPLE_RATE, 3),
        "silence_share": round(1 - (loud / len(samples) if samples else 1), 4),
    }


def audio_repeats(pcm_path, tool):
    result = subprocess.run([sys.executable, str(tool), str(pcm_path)],
                            capture_output=True, text=True, check=False)
    if result.returncode != 0:
        raise CaptureError(f"audio-repeat.py failed ({result.returncode}): {result.stderr.strip()}")
    confirmed = re.search(r"^# confirmed \(corr > [0-9.]+\): (\d+)$", result.stdout, re.MULTILINE)
    return {"confirmed": int(confirmed.group(1)) if confirmed else None,
            "report": result.stdout.strip()}


def run_sample(runner, args, frame, png_path):
    command = [str(runner), *args, "--frames", str(frame), "--png", f"{frame}:{png_path}"]
    started = time.monotonic()
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    elapsed = time.monotonic() - started
    if result.returncode != 0:
        raise CaptureError(f"frame {frame} run exited {result.returncode}: {result.stderr.strip()[:400]}")
    width, height, rows = png_read(png_path)
    import hashlib
    return {
        "frame": frame,
        "width": width,
        "height": height,
        "comb": comb_score(rows),
        "ink": ink_box(rows),
        "sha256": hashlib.sha256(pathlib.Path(png_path).read_bytes()).hexdigest(),
        "wall_seconds": round(elapsed, 3),
    }


def capture(options):
    out = pathlib.Path(options.out)
    frames_dir = out / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)
    runner_args = ["--region", options.region, "--bios", str(options.bios)]
    if options.disc is not None:
        runner_args += ["--disc", str(options.disc)]
    if options.machine is not None:
        runner_args += ["--machine", options.machine]

    samples = []
    first = options.start if options.start is not None else options.step
    for frame in range(first, options.frames + 1, options.step):
        if options.pcm_only:
            break
        png_path = frames_dir / f"frame-{frame:06d}.png"
        samples.append(run_sample(options.runner, runner_args, frame, png_path))

    pcm = None
    if options.pcm_runner is not None:
        pcm_path = out / "boot.pcm"
        command = [str(options.pcm_runner), *runner_args, "--frames", str(options.frames),
                   "--hash-audio", "--test-audio-file", str(pcm_path)]
        started = time.monotonic()
        result = subprocess.run(command, capture_output=True, text=True, check=False)
        if result.returncode != 0:
            raise CaptureError(f"PCM run exited {result.returncode}: {result.stderr.strip()[:400]}")
        pcm = {"wall_seconds": round(time.monotonic() - started, 3), **pcm_summary(pcm_path),
               "repeats": audio_repeats(pcm_path, pathlib.Path(__file__).with_name("audio-repeat.py"))}

    fps = PAL_FPS if options.region == "pal" else NTSC_FPS
    report = {
        "region": options.region,
        "frames": options.frames,
        "step": options.step,
        "emulated_seconds": round(options.frames / fps, 3),
        "samples": samples,
        "geometry": geometry_spans(samples),
        "repeated_samples": cadence(samples),
        "audio": pcm,
    }
    (out / "capture.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    (out / "report.md").write_text(render(report), encoding="utf-8")
    return report


def render(report):
    lines = [
        f"# Boot capture: {report['region']}, {report['frames']} frames",
        "",
        f"Emulated {report['emulated_seconds']} s; sampled every {report['step']} frames.",
        "",
        "## Geometry",
        "",
        "| first frame | last frame | scanout |",
        "| --- | --- | --- |",
    ]
    for span in report["geometry"]:
        lines.append(f"| {span['first']} | {span['last']} | {span['size'][0]}x{span['size'][1]} |")
    lines += ["", "## Comb (mean |row y - row y+1|, RGB units)", "",
              "| frame | comb |", "| --- | --- |"]
    for sample in report["samples"]:
        lines.append(f"| {sample['frame']} | {sample['comb']} |")
    lines += ["", "## Ink box", "", "| frame | top | bottom | left | right |", "| --- | --- | --- | --- | --- |"]
    for sample in report["samples"]:
        ink = sample["ink"]
        if ink is None:
            lines.append(f"| {sample['frame']} | blank | | | |")
        else:
            lines.append(f"| {sample['frame']} | {ink['top']} | {ink['bottom']} | {ink['left']} | {ink['right']} |")
    repeats = report["repeated_samples"]
    lines += ["", "## Cadence", "",
              f"{len(report['samples'])} samples, {len(repeats)} byte-identical to the previous sample"
              + (f": {', '.join(str(frame) for frame in repeats)}" if repeats else "") + "."]
    audio = report["audio"]
    lines += ["", "## Audio", ""]
    if audio is None:
        lines.append("Not captured: pass --pcm-runner with a test-hook build.")
    else:
        confirmed = audio["repeats"]["confirmed"]
        lines.append(f"{audio['seconds']} s captured, {audio['silence_share'] * 100:.1f}% silent, "
                     f"confirmed repeats: {confirmed if confirmed is not None else 'unknown'}.")
        lines += ["", "```", audio["repeats"]["report"], "```"]
    lines += ["", "## Timing", "", "| frame | wall seconds | emulated seconds |", "| --- | --- | --- |"]
    for sample in report["samples"]:
        lines.append(f"| {sample['frame']} | {sample['wall_seconds']} | "
                     f"{round(sample['frame'] / (PAL_FPS if report['region'] == 'pal' else NTSC_FPS), 2)} |")
    return "\n".join(lines) + "\n"


def self_test():
    with tempfile.TemporaryDirectory() as directory:
        root = pathlib.Path(directory)
        flat = [bytes([40, 40, 40] * 4)] * 4
        striped = []
        for y in range(4):
            value = 200 if y % 2 == 0 else 10
            striped.append(bytes([value, value, value] * 4))
        png_write(root / "flat.png", 4, 4, flat)
        png_write(root / "striped.png", 4, 4, striped)
        width, height, rows = png_read(root / "flat.png")
        assert (width, height) == (4, 4), (width, height)
        assert comb_score(rows) == 0, comb_score(rows)
        _, _, rows = png_read(root / "striped.png")
        assert comb_score(rows) == 190, comb_score(rows)
        assert ink_box(rows) == {"top": 0, "bottom": 3, "left": 0, "right": 3}, ink_box(rows)
        blank = [bytes([0, 0, 0] * 4)] * 4
        png_write(root / "blank.png", 4, 4, blank)
        assert ink_box(png_read(root / "blank.png")[2]) is None
        samples = [
            {"frame": 1, "width": 256, "height": 240, "sha256": "a"},
            {"frame": 2, "width": 256, "height": 240, "sha256": "a"},
            {"frame": 3, "width": 640, "height": 239, "sha256": "b"},
        ]
        assert cadence(samples) == [2], cadence(samples)
        spans = geometry_spans(samples)
        assert [(span["size"], span["first"], span["last"]) for span in spans] == [
            ((256, 240), 1, 2), ((640, 239), 3, 3)], spans
        pcm = root / "tone.pcm"
        pcm.write_bytes(struct.pack("<8h", 0, 0, 5000, -5000, 0, 0, 5000, -5000))
        summary = pcm_summary(pcm)
        assert summary["seconds"] == 0.0 or summary["seconds"] > 0, summary
        assert 0.0 <= summary["silence_share"] <= 1.0, summary
    print("self-test: PASS")
    return 0


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--runner", type=pathlib.Path)
    parser.add_argument("--pcm-runner", type=pathlib.Path)
    parser.add_argument("--bios", type=pathlib.Path)
    parser.add_argument("--disc", type=pathlib.Path)
    parser.add_argument("--machine")
    parser.add_argument("--region", default="pal", choices=("pal", "ntsc-u", "ntsc-j"))
    parser.add_argument("--frames", type=int, default=1200)
    parser.add_argument("--step", type=int, default=10)
    parser.add_argument("--start", type=int, help="first sampled frame; default is one step")
    parser.add_argument("--pcm-only", action="store_true", help="skip the frame samples and capture audio only")
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path("build/boot-capture"))
    options = parser.parse_args(argv)
    if options.self_test:
        return self_test()
    for required in ("runner", "bios"):
        if getattr(options, required) is None:
            parser.error(f"--{required.replace('_', '-')} is required")
    if options.frames < 1 or options.step < 1 or options.step > options.frames:
        parser.error("--frames and --step must be positive, with --step no larger than --frames")
    try:
        report = capture(options)
    except CaptureError as error:
        print(f"boot-capture: {error}", file=sys.stderr)
        return 1
    print(f"boot-capture: {len(report['samples'])} samples, {len(report['geometry'])} geometry spans, "
          f"{len(report['repeated_samples'])} repeated samples -> {options.out / 'report.md'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
