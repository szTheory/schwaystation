#!/usr/bin/env python3
import struct
import sys
import tempfile
import io
import hashlib
from contextlib import redirect_stdout
from pathlib import Path

BMP_LIMIT = MOVIE_LIMIT = 16 * 1024 * 1024
DIM_LIMIT = 16384
CHECKPOINT_LIMIT = 64 * 1024 * 1024
MOVIE_FRAMES, RECORD_SIZE = 59, 264
PCM_RATE, PCM_CHANNELS, PCM_BITS, PCM_ALIGN = 44100, 2, 16, 4
PCM_LIMIT = 16 * 1024 * 1024

def require(ok, message):
    if not ok:
        raise ValueError(message)

def bmp(path):
    path = Path(path)
    require(path.stat().st_size <= BMP_LIMIT, f"BMP exceeds size limit: {path}")
    data = path.read_bytes()
    require(70 <= len(data) <= BMP_LIMIT and data[:2] == b"BM", f"not a bounded BMP: {path}")
    offset, header, width, signed_height, planes, depth, compression = struct.unpack_from("<IIiiHHI", data, 10)
    rows, top_down = abs(signed_height), signed_height < 0
    require(header in (40, 108, 124) and planes == 1, f"unsupported BMP header: {path}")
    require(0 < width <= DIM_LIMIT and 0 < rows <= DIM_LIMIT, f"invalid BMP dimensions: {path}")
    require(offset >= 14 + header and offset <= len(data), f"invalid BMP data offset: {path}")
    masks = depth == 32 and compression == 3
    if masks:
        require(offset >= 66, f"truncated BMP channel masks: {path}")
        require(struct.unpack_from("<III", data, 54) == (0xFF0000, 0xFF00, 0xFF), f"unsupported BMP channel masks: {path}")
    require(masks or (depth in (24, 32) and compression == 0), f"unsupported BMP pixels: {path}")
    stride = ((width * depth + 31) // 32) * 4
    require(offset + stride * rows <= len(data), f"truncated BMP pixels: {path}")
    rgb = bytearray(width * rows * 3)
    for y in range(rows):
        source = offset + stride * (y if top_down else rows - 1 - y)
        start = y * width * 3
        rgb[start:start + width * 3] = bytes(
            channel for x in range(width)
            for channel in data[source + x * (depth // 8) + 2:source + x * (depth // 8) - 1:-1])
    return data, width, rows, depth, offset, stride, top_down, bytes(rgb)

def compare(expected, actual, size=None):
    expected, actual = bmp(expected), bmp(actual)
    _, ew, eh, _, _, _, _, ergb = expected
    _, aw, ah, _, _, _, _, argb = actual
    wanted = size or (ew, eh)
    if (aw, ah) != wanted or (ew, eh) != wanted:
        print(f"size differs: expected {wanted[0]}x{wanted[1]}, actual {aw}x{ah}")
        return 1
    for pos in range(0, len(ergb), 3):
        if ergb[pos:pos + 3] != argb[pos:pos + 3]:
            pixel = pos // 3
            x, y = pixel % ew, pixel // ew
            print(f"first difference at {x},{y}: expected {ergb[pos:pos + 3].hex().upper()}, actual {argb[pos:pos + 3].hex().upper()}")
            return 1
    print(f"{ew}x{eh}, every pixel equal")
    return 0

def compare_control(label, left, right, prefix, size=None, error="comparison control was accepted"):
    message = io.StringIO()
    with redirect_stdout(message):
        result = compare(left, right, size)
    output = message.getvalue().strip()
    print(f"{label}: compare exited {result}: {output}")
    require(result == 1 and output.startswith(prefix), error)

def pixel_control(path, x, y):
    data, width, height, depth, offset, stride, top_down, _ = bmp(path)
    require(0 <= x < width and 0 <= y < height, "pixel control is outside the image")
    changed = bytearray(data)
    pos = offset + (y if top_down else height - 1 - y) * stride + x * (depth // 8)
    changed[pos] ^= 0xFF
    with tempfile.NamedTemporaryFile(dir=Path(path).parent, suffix=".bmp") as out:
        out.write(changed)
        out.flush()
        compare_control("pixel control", path, out.name, f"first difference at {x},{y}: ", error="pixel mutation was not rejected at the expected coordinate")

def dimension_control(path, width, height):
    compare_control("dimension control", path, path, "size differs:", (width, height), "wrong dimensions were accepted")

def distinct(left, right):
    (_, lw, lh, _, _, _, _, lp), (_, rw, rh, _, _, _, _, rp) = bmp(left), bmp(right)
    require((lw, lh) == (rw, rh), "frame geometry differs")
    if lp == rp:
        pixels = [lp[offset:offset + 3] for offset in range(0, len(lp), 3)]
        colors = len(set(pixels))
        nonblack = sum(pixel != b"\0\0\0" for pixel in pixels)
        digest = hashlib.sha256(lp).hexdigest()
        raise ValueError(f"captured frames are identical: sha256={digest}, colors={colors}, nonblack_pixels={nonblack}, size={lw}x{lh}")
    print(f"{lw}x{lh}, frames are distinct")

def patch_movie(source, destination):
    source = Path(source)
    require(54 <= source.stat().st_size <= MOVIE_LIMIT, "BSV size is outside the bound")
    data = bytearray(source.read_bytes())
    checks = (
        (data[:4] == b"2VSB" and struct.unpack_from("<I", data, 4)[0] == 2, "expected RetroArch replay v2"),
        (20 <= struct.unpack_from("<I", data, 12)[0] <= CHECKPOINT_LIMIT, "invalid replay state size"),
        (struct.unpack_from("<I", data, 20)[0] == 0 and
         struct.unpack_from("<I", data, 24)[0] == MOVIE_FRAMES and not any(data[28:40]),
         "unexpected replay header fields"),
        (data[40:42] == b"\x02\x00", "unexpected checkpoint codec"))
    for valid, reason in checks:
        require(valid, reason)
    raw_size, packed_size, checkpoint_size = struct.unpack_from("<III", data, 42)
    require(0 < raw_size <= CHECKPOINT_LIMIT and 0 < packed_size <= CHECKPOINT_LIMIT and 0 < checkpoint_size <= CHECKPOINT_LIMIT, "invalid checkpoint lengths")
    records = 54 + checkpoint_size
    require(records + MOVIE_FRAMES * RECORD_SIZE == len(data), "unexpected replay record bounds")
    target = None
    expected_ids = [set(range(16)), set(range(16))]
    for frame, start in enumerate(range(records, records + MOVIE_FRAMES * RECORD_SIZE, RECORD_SIZE)):
        record = data[start:start + RECORD_SIZE]
        require(record[4:7] == b"\x00\x20\x00" and record[-1:] == b"f", f"invalid replay frame header {frame + 1}")
        require(struct.unpack_from("<I", record)[0] == (0 if frame == 0 else RECORD_SIZE), f"invalid replay checkpoint back-reference {frame + 1}")
        cross = 0
        ids = [set(), set()]
        for item, (port, device, index, reserved, ident, value) in enumerate(struct.iter_unpack("<BBBBHh", record[7:263])):
            require(port in (0, 1) and device == 1 and index == 0 and reserved == 0, f"unexpected joypad event in frame {frame + 1}")
            require(ident < 16 and ident not in ids[port], f"duplicate joypad id in frame {frame + 1}")
            ids[port].add(ident)
            require(value == 0, f"recording already has pressed input in frame {frame + 1}")
            cross += port == 0 and ident == 0
            if port == 0 and ident == 0 and frame == MOVIE_FRAMES - 1:
                target = start + 13 + item * 8
        require(cross == 1, f"expected one port-0 Cross event in frame {frame + 1}")
        require(ids == expected_ids, f"incomplete joypad event set in frame {frame + 1}")
    require(target is not None and data[target:target + 2] == b"\x00\x00", "Cross was not released")
    changed = bytearray(data)
    changed[target:target + 2] = b"\x01\x00"
    differences = [i for i, (before, after) in enumerate(zip(data, changed)) if before != after]
    require(differences == [target], "replay edit changed bytes outside final Cross value")
    Path(destination).write_bytes(changed)
    print(f"replay v2: changed only frame {MOVIE_FRAMES} Cross from 0 to 1")

def expect_rejection(action, reason):
    try:
        action()
    except (OSError, struct.error, ValueError) as error:
        require(reason in str(error), f"expected {reason!r}, got {error!r}")
    else:
        raise ValueError(f"accepted malformed input; expected {reason}")

def pcm_difference_summary(left, right):
    first, last, count = None, None, 0
    for offset in range(0, len(right), PCM_ALIGN):
        if left[offset:offset + PCM_ALIGN] != right[offset:offset + PCM_ALIGN]:
            frame = offset // PCM_ALIGN
            if first is None:
                first = frame
            last = frame
            count += 1
    return f"diff_frames={count},first_diff_frame={first},last_diff_frame={last}"

def capture_pcm_window(data, reference, max_bytes):
    expected_bytes = len(reference)
    require(PCM_ALIGN <= expected_bytes <= max_bytes and expected_bytes % PCM_ALIGN == 0,
            "runner PCM reference size is invalid")
    require(len(data) in (expected_bytes, expected_bytes + PCM_ALIGN) and len(data) <= max_bytes,
            f"raw PCM size is {len(data)}, expected {expected_bytes} or one extra stereo sample frame")
    if len(data) == expected_bytes:
        require(data == reference, "captured PCM differs from the runner reference")
        return data, "exact-count"
    leading_window, trailing_window = data[PCM_ALIGN:], data[:-PCM_ALIGN]
    leading_match, trailing_match = leading_window == reference, trailing_window == reference
    if not leading_match and not trailing_match:
        captured_digest = hashlib.sha256(data).hexdigest()
        reference_digest = hashlib.sha256(reference).hexdigest()
        leading_summary = pcm_difference_summary(leading_window, reference)
        trailing_summary = pcm_difference_summary(trailing_window, reference)
        raise ValueError(
            "one-extra-frame PCM has no exact window matching the runner reference; "
            f"captured_bytes={len(data)}, reference_bytes={expected_bytes}, "
            f"captured_sha256={captured_digest}, reference_sha256={reference_digest}, "
            f"leading_window[{leading_summary}], trailing_window[{trailing_summary}]"
        )
    if leading_match:
        return leading_window, "one-extra-leading-frame"
    return trailing_window, "one-extra-trailing-frame"

def read_bounded(path, max_bytes, description):
    with Path(path).open("rb") as source:
        data = source.read(max_bytes + 1)
    require(len(data) <= max_bytes, f"{description} exceeds byte limit {max_bytes}")
    return data

def raw_pcm_capture(path, reference_path, max_bytes):
    path, reference_path = Path(path), Path(reference_path)
    require(PCM_ALIGN <= max_bytes <= PCM_LIMIT, "raw PCM capture limit is invalid")
    data = read_bounded(path, max_bytes, "raw PCM capture")
    reference = read_bounded(reference_path, max_bytes, "runner PCM reference")
    selected, alignment = capture_pcm_window(data, reference, max_bytes)
    require(any(sample != 0 for (sample,) in struct.iter_unpack("<h", selected)), "raw PCM is silent")
    digest = hashlib.sha256(selected).hexdigest()
    print(f"audio pcm rate={PCM_RATE} channels={PCM_CHANNELS} bits={PCM_BITS} samples={len(selected) // PCM_ALIGN} bytes={len(selected)} source_bytes={len(data)} alignment={alignment} sha256={digest} nonzero=yes")
    return 0

def raw_pcm_self_test():
    reference = struct.pack("<4h", -1, 1, 0, 7)
    edge = struct.pack("<2h", -9, 13)
    selected, alignment = capture_pcm_window(reference, reference, 1024)
    require(selected == reference and alignment == "exact-count", "exact PCM count control differs")
    selected, alignment = capture_pcm_window(edge + reference, reference, 1024)
    require(selected == reference and alignment == "one-extra-leading-frame", "leading PCM frame alignment differs")
    selected, alignment = capture_pcm_window(reference + edge, reference, 1024)
    require(selected == reference and alignment == "one-extra-trailing-frame", "trailing PCM frame alignment differs")
    for data in (reference[:-PCM_ALIGN], reference + edge + edge,
                 edge + bytes(len(reference))):
        expect_rejection(lambda: capture_pcm_window(data, reference, 1024),
                         "raw PCM size" if len(data) != len(reference) + PCM_ALIGN else
                         "one-extra-frame PCM has no exact window matching the runner reference")
    changed = bytearray(reference)
    changed[-1] ^= 1
    expect_rejection(lambda: capture_pcm_window(changed, reference, 1024),
                     "captured PCM differs from the runner reference")
    expect_rejection(lambda: capture_pcm_window(reference, b"abc", 1024),
                     "runner PCM reference size")
    with tempfile.TemporaryDirectory(prefix="schway-retroarch-pcm-") as directory:
        path = Path(directory) / "capture.pcm"
        reference_path = Path(directory) / "reference.pcm"
        silent = bytes(len(reference))
        reference_path.write_bytes(silent)
        path.write_bytes(silent)
        expect_rejection(lambda: raw_pcm_capture(path, reference_path, 1024), "raw PCM is silent")
        path.write_bytes(bytes(1025))
        expect_rejection(lambda: raw_pcm_capture(path, reference_path, 1024), "raw PCM capture exceeds byte limit")
        path.write_bytes(reference)
        reference_path.write_bytes(bytes(1025))
        expect_rejection(lambda: raw_pcm_capture(path, reference_path, 1024), "runner PCM reference exceeds byte limit")
    print("RetroArch raw PCM capture self-test passed")

def self_test():
    with tempfile.TemporaryDirectory(prefix="schway-retroarch-self-test-") as directory:
        movie = Path(directory) / "movie.bsv"
        header = bytearray(54)
        header[:4], header[40:42] = b"2VSB", b"\x02\0"
        for offset, value in ((4, 2), (12, 20), (24, MOVIE_FRAMES), (42, 1), (46, 1), (50, 1)):
            struct.pack_into("<I", header, offset, value)
        cases = (
            (0, b"bad!", "expected RetroArch replay v2"), (4, struct.pack("<I", 3), "expected RetroArch replay v2"),
            (12, b"\0" * 4, "invalid replay state size"), (24, b"\0" * 4, "unexpected replay header fields"),
            (28, b"\1", "unexpected replay header fields"), (40, b"\0\0", "unexpected checkpoint codec"),
            (42, b"\0" * 4, "invalid checkpoint lengths"))
        for offset, value, reason in cases:
            movie.write_bytes(header[:offset] + value + header[offset + len(value):])
            expect_rejection(lambda: patch_movie(movie, movie), reason)
        movie.write_bytes(header)
        expect_rejection(lambda: patch_movie(movie, movie), "unexpected replay record bounds")
        for size in (53, MOVIE_LIMIT + 1):
            with movie.open("wb") as output:
                output.truncate(size)
            expect_rejection(lambda: patch_movie(movie, movie), "BSV size is outside the bound")
    print("RetroArch parser self-test passed")
    raw_pcm_self_test()

def main(args):
    usage = "usage: verify.py self-test|compare|pixel-control|dimension-control|distinct|patch|capture-pcm ..."
    commands = {
        "self-test": (0, lambda a: self_test()), "compare": (4, lambda a: compare(a[0], a[1], (int(a[2]), int(a[3])))),
        "pixel-control": (3, lambda a: pixel_control(a[0], *map(int, a[1:]))), "dimension-control": (3, lambda a: dimension_control(a[0], *map(int, a[1:]))),
        "distinct": (2, lambda a: distinct(a[0], a[1])), "patch": (2, lambda a: patch_movie(a[0], a[1])),
        "capture-pcm": (3, lambda a: raw_pcm_capture(a[0], a[1], int(a[2])))}
    require(bool(args) and args[0] in commands and len(args[1:]) == commands[args[0]][0], usage)
    return commands[args[0]][1](args[1:]) or 0

if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, struct.error, ValueError) as error:
        sys.exit(f"verify: {error}")
