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
MOVIE_FRAMES = 59
MAX_MOVIE_FRAMES = 1500
MAX_MOVIE_EVENTS = 32
EVENT_SIZE = 8
JOY_IDS = tuple(range(16))
BUTTON_TO_RETRO_ID = {
    "X": 0, "Q": 1, "s": 2, "S": 3, "U": 4, "D": 5,
    "L": 6, "R": 7, "O": 8, "T": 9, "1": 10, "2": 11,
    "3": 12, "4": 13, "<": 14, ">": 15,
}
# These are zero-based Matroska frame indices; their runner references use frames 601 and 1201.
GAME_VIDEO_FRAMES = (600, 1200)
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

def parse_movie(source, require_neutral=False):
    source = Path(source)
    require(54 <= source.stat().st_size <= MOVIE_LIMIT, "BSV size is outside the bound")
    data = bytearray(read_bounded(source, MOVIE_LIMIT, "BSV"))
    require(len(data) <= MOVIE_LIMIT, "BSV size is outside the bound")
    require(len(data) >= 54, "truncated replay header")
    frame_count = struct.unpack_from("<I", data, 24)[0]
    checks = (
        (data[:4] == b"2VSB" and struct.unpack_from("<I", data, 4)[0] == 2, "expected RetroArch replay v2"),
        (20 <= struct.unpack_from("<I", data, 12)[0] <= CHECKPOINT_LIMIT, "invalid replay state size"),
        (struct.unpack_from("<I", data, 20)[0] == 0 and
         1 <= frame_count <= MAX_MOVIE_FRAMES and not any(data[28:40]),
         "unexpected replay header fields"),
        (data[40:42] == b"\x02\x00", "unexpected checkpoint codec"))
    for valid, reason in checks:
        require(valid, reason)
    raw_size, packed_size, checkpoint_size = struct.unpack_from("<III", data, 42)
    require(0 < raw_size <= CHECKPOINT_LIMIT and 0 < packed_size <= CHECKPOINT_LIMIT and 0 < checkpoint_size <= CHECKPOINT_LIMIT, "invalid checkpoint lengths")
    cursor = 54 + checkpoint_size
    require(cursor <= len(data), "unexpected replay record bounds")
    frames = []
    previous_size = None
    expected_ids = [set(JOY_IDS), set(JOY_IDS)]
    for frame in range(frame_count):
        require(cursor + 8 <= len(data), f"truncated replay frame header {frame + 1}")
        backref = struct.unpack_from("<I", data, cursor)[0]
        flags = data[cursor + 4]
        event_count = struct.unpack_from("<H", data, cursor + 5)[0]
        require(flags == 0 and event_count <= MAX_MOVIE_EVENTS, f"invalid replay frame header {frame + 1}")
        record_size = 8 + event_count * EVENT_SIZE
        end = cursor + record_size
        require(end <= len(data), f"truncated replay frame {frame + 1}")
        require(data[end - 1:end] == b"f", f"invalid replay frame terminator {frame + 1}")
        require(backref == (0 if frame == 0 else previous_size), f"invalid replay checkpoint back-reference {frame + 1}")
        ids = [set(), set()]
        events = []
        for item, (port, device, index, reserved, ident, value) in enumerate(
                struct.iter_unpack("<BBBBHh", data[cursor + 7:end - 1])):
            require(port in (0, 1) and device == 1 and index == 0 and reserved == 0, f"unexpected joypad event in frame {frame + 1}")
            require(ident < len(JOY_IDS), f"unexpected joypad id in frame {frame + 1}")
            require(ident not in ids[port], f"duplicate joypad id in frame {frame + 1}")
            ids[port].add(ident)
            require(value in (0, 1), f"invalid joypad value in frame {frame + 1}")
            if require_neutral:
                require(value == 0, f"recording already has pressed input in frame {frame + 1}")
            events.append((port, ident, value, cursor + 7 + item * EVENT_SIZE + 6))
        require(ids == expected_ids, f"incomplete joypad event set in frame {frame + 1}")
        frames.append(events)
        previous_size = record_size
        cursor = end
    require(cursor == len(data), "unexpected replay record bounds")
    return data, frames

def patch_movie(source, destination):
    data, frames = parse_movie(source, require_neutral=True)
    require(len(frames) == MOVIE_FRAMES, "unexpected replay frame count")
    target = next((offset for port, ident, _value, offset in frames[-1]
                   if port == 0 and ident == 0), None)
    require(target is not None, "expected one port-0 Cross event in final replay frame")
    changed = bytearray(data)
    require(changed[target:target + 2] == b"\x00\x00", "Cross was not released")
    changed[target:target + 2] = b"\x01\x00"
    differences = [i for i, (before, after) in enumerate(zip(data, changed)) if before != after]
    require(differences == [target], "replay edit changed bytes outside final Cross value")
    Path(destination).write_bytes(changed)
    print(f"replay v2: changed only frame {MOVIE_FRAMES} Cross from 0 to 1")

def read_schedule(path):
    path = Path(path)
    require(path.stat().st_size <= 64 * 1024 * 1024, "input schedule exceeds byte limit")
    try:
        lines = read_bounded(path, 64 * 1024 * 1024, "input schedule").decode("ascii").splitlines()
    except UnicodeDecodeError as error:
        raise ValueError("input schedule is not ASCII") from error
    schedule = []
    previous_frame = 0
    for number, raw in enumerate(lines, 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        fields = line.split()
        require(len(fields) == 3, f"input schedule line {number} needs frame, p1 and p2")
        require(fields[0].isascii() and fields[0].isdigit(), f"invalid input frame on line {number}")
        frame = int(fields[0])
        require(1 <= frame <= 1000000 and frame >= previous_frame,
                f"input frames are invalid or unsorted on line {number}")
        snapshots = []
        for port, field in enumerate(fields[1:]):
            require(field.startswith(f"p{port + 1}="), f"input schedule line {number} needs p1 then p2")
            value = field[3:]
            buttons = set()
            if value != ".":
                parts = value.split(":")
                require(len(parts) == 3 and parts[0] == "digital",
                        f"input schedule line {number} must use digital pads for BSV replay")
                symbols = parts[1]
                require(bool(symbols), f"input schedule line {number} has an empty button field")
                for symbol in ("" if symbols == "." else symbols):
                    require(symbol in BUTTON_TO_RETRO_ID,
                            f"input schedule line {number} has an unsupported button {symbol!r}")
                    button_id = BUTTON_TO_RETRO_ID[symbol]
                    require(button_id not in buttons,
                            f"input schedule line {number} repeats button {symbol!r}")
                    buttons.add(button_id)
                axes = parts[2].split(",")
                require(len(axes) == 4 and all(axis.isascii() and axis.isdigit() and 0 <= int(axis) <= 255 for axis in axes),
                        f"input schedule line {number} has invalid axes")
            snapshots.append(tuple(1 if ident in buttons else 0 for ident in JOY_IDS))
        schedule.append((frame, tuple(snapshots)))
        previous_frame = frame
    require(bool(schedule), "input schedule has no records")
    return schedule

def expected_movie_snapshots(schedule, frame_count, input_frame_offset):
    require(-MAX_MOVIE_FRAMES <= input_frame_offset <= MAX_MOVIE_FRAMES,
            "input frame offset is outside the bounded movie")
    snapshots = []
    event_index = 0
    current = ((0,) * len(JOY_IDS), (0,) * len(JOY_IDS))
    for movie_frame in range(1, frame_count + 1):
        runner_frame = movie_frame + input_frame_offset
        while event_index < len(schedule) and schedule[event_index][0] <= runner_frame:
            current = schedule[event_index][1]
            event_index += 1
        snapshots.append(current)
    require(event_index == len(schedule), "input schedule contains a frame beyond the replay bound")
    return snapshots

def normalized_movie_snapshots(frames):
    snapshots = []
    for events in frames:
        ports = [[0] * len(JOY_IDS), [0] * len(JOY_IDS)]
        for port, ident, value, _offset in events:
            ports[port][ident] = value
        snapshots.append(tuple(tuple(values) for values in ports))
    return snapshots

def compare_movie_schedule(frames, schedule, input_frame_offset):
    expected = expected_movie_snapshots(schedule, len(frames), input_frame_offset)
    actual = normalized_movie_snapshots(frames)
    for frame_index, (wanted, got) in enumerate(zip(expected, actual), 1):
        for port in range(2):
            for ident in JOY_IDS:
                if wanted[port][ident] != got[port][ident]:
                    raise ValueError(
                        f"input snapshot differs at movie frame {frame_index}, "
                        f"runner frame {frame_index + input_frame_offset}, "
                        f"port {port + 1} id {ident}: expected {wanted[port][ident]}, got {got[port][ident]}"
                    )
    digest = hashlib.sha256(bytes(value for frame in actual for port in frame for value in port)).hexdigest()
    return digest

def schedule_bsv(source, inputs_path, destination, input_frame_offset, expected_frame_count):
    require(Path(source).resolve() != Path(destination).resolve(), "neutral BSV seed and replay destination must differ")
    data, frames = parse_movie(source, require_neutral=True)
    require(len(frames) == expected_frame_count,
            f"unexpected replay frame count: expected {expected_frame_count}, got {len(frames)}")
    schedule = read_schedule(inputs_path)
    expected = expected_movie_snapshots(schedule, len(frames), input_frame_offset)
    changed = bytearray(data)
    mutable = set()
    for frame_index, events in enumerate(frames):
        for port, ident, _value, offset in events:
            mutable.update((offset, offset + 1))
            struct.pack_into("<h", changed, offset, expected[frame_index][port][ident])
    differences = [index for index, (before, after) in enumerate(zip(data, changed)) if before != after]
    require(all(index in mutable for index in differences), "replay edit changed bytes outside validated joypad values")
    Path(destination).write_bytes(changed)
    _data, scheduled_frames = parse_movie(destination)
    digest = compare_movie_schedule(scheduled_frames, schedule, input_frame_offset)
    first_cross = next((frame for frame, snapshot in schedule if snapshot[0][0] == 1), None)
    require(first_cross is not None, "input schedule has no port-1 Cross press")
    print(f"replay v2: frames={len(frames)} input_frame_offset={input_frame_offset} changed_values={len(differences)} first_cross_frame={first_cross} snapshots_sha256={digest}")

def normalize_bsv(source, inputs_path, input_frame_offset, expected_frame_count):
    _data, frames = parse_movie(source)
    require(len(frames) == expected_frame_count,
            f"unexpected replay frame count: expected {expected_frame_count}, got {len(frames)}")
    schedule = read_schedule(inputs_path)
    digest = compare_movie_schedule(frames, schedule, input_frame_offset)
    print(f"replay v2: frames={len(frames)} input_frame_offset={input_frame_offset} snapshots_sha256={digest}")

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

def pcm_single_insertion_summary(data, reference, excess_frames):
    expected_frames = len(reference) // PCM_ALIGN
    prefix_frames = 0
    while prefix_frames < expected_frames:
        offset = prefix_frames * PCM_ALIGN
        if data[offset:offset + PCM_ALIGN] != reference[offset:offset + PCM_ALIGN]:
            break
        prefix_frames += 1
    suffix_frames = 0
    while suffix_frames < expected_frames:
        data_offset = len(data) - (suffix_frames + 1) * PCM_ALIGN
        reference_offset = len(reference) - (suffix_frames + 1) * PCM_ALIGN
        if data[data_offset:data_offset + PCM_ALIGN] != reference[reference_offset:reference_offset + PCM_ALIGN]:
            break
        suffix_frames += 1
    first_candidate = max(0, expected_frames - suffix_frames)
    last_candidate = min(expected_frames, prefix_frames)
    if first_candidate <= last_candidate:
        summary = f"single_insert_exact=yes,inserted_stereo_sample_frames={excess_frames}"
        if first_candidate == last_candidate:
            return f"{summary},candidate_insert_frame={first_candidate}"
        return f"{summary},candidate_insert_frames={first_candidate}-{last_candidate}"
    return f"single_insert_exact=no,inserted_stereo_sample_frames={excess_frames}"

def capture_pcm_window(data, reference, max_bytes):
    expected_bytes = len(reference)
    require(PCM_ALIGN <= expected_bytes <= max_bytes and expected_bytes % PCM_ALIGN == 0,
            "runner PCM reference size is invalid")
    require(len(data) <= max_bytes, "raw PCM capture exceeds byte limit")
    if len(data) not in (expected_bytes, expected_bytes + PCM_ALIGN):
        size_error = (f"raw PCM size is {len(data)}, expected {expected_bytes} or one extra "
                      "stereo sample frame")
        if len(data) > expected_bytes and (len(data) - expected_bytes) % PCM_ALIGN == 0:
            excess_bytes = len(data) - expected_bytes
            start_window = data[:expected_bytes]
            end_window = data[excess_bytes:]
            at_start = start_window == reference
            at_end = end_window == reference
            size_error += (
                f"; excess_stereo_sample_frames={excess_bytes // PCM_ALIGN}"
                f"; reference_at_capture_start={'yes' if at_start else 'no'}"
                f"; reference_at_capture_end={'yes' if at_end else 'no'}"
            )
            size_error += f"; {pcm_single_insertion_summary(data, reference, excess_bytes // PCM_ALIGN)}"
            if not at_start and not at_end:
                size_error += (
                    f"; capture_start[{pcm_difference_summary(start_window, reference)}]"
                    f"; capture_end[{pcm_difference_summary(end_window, reference)}]"
                )
        raise ValueError(size_error)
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

def fixed_pcm_prefix(data, reference, sample_prefix_frames, max_bytes):
    require(0 <= sample_prefix_frames <= 1, "fixed PCM prefix must be zero or one stereo sample frame")
    expected_bytes = len(reference)
    require(PCM_ALIGN <= expected_bytes <= max_bytes and expected_bytes % PCM_ALIGN == 0,
            "runner PCM reference size is invalid")
    expected_capture_bytes = expected_bytes + sample_prefix_frames * PCM_ALIGN
    require(len(data) == expected_capture_bytes,
            f"raw PCM byte count is {len(data)}, expected {expected_capture_bytes} for fixed prefix {sample_prefix_frames}")
    selected = data[sample_prefix_frames * PCM_ALIGN:]
    require(selected == reference, "captured PCM differs from the runner reference at the fixed sample prefix")
    return selected

def read_game_manifest(path):
    try:
        lines = read_bounded(path, 4096, "game predicate summary").decode("ascii").splitlines()
    except UnicodeDecodeError as error:
        raise ValueError("game predicate summary is not ASCII") from error
    manifest = {}
    for line in lines:
        require("=" in line, "invalid game predicate summary line")
        key, value = line.split("=", 1)
        require(key and value and key not in manifest, "invalid or duplicate game predicate summary field")
        manifest[key] = value
    expected_keys = {
        "schema", "frontend_frames", "input_frame_offset", "capture_frame_offset",
        "video_index_offset", "sample_prefix_frames",
        "first_cross_frame", "edge_capture_frames", "edge_runner_frames",
        "normal_disc_boot", "canonical_inputs",
        "edge_alignment", "shifted_control", "video_motion", "session_audio",
    }
    require(set(manifest) == expected_keys, "game predicate summary fields differ from the contract")
    return manifest

def game_results(inputs_path, game_a_dir, game_b_dir, runner_dir, reference_pcm_path,
                 frontend_frames, input_frame_offset, capture_frame_offset,
                 video_index_offset, sample_prefix_frames, output_dir):
    require(1201 <= frontend_frames <= MAX_MOVIE_FRAMES,
            "game result frontend frame count is outside the bounded capture")
    require(-MAX_MOVIE_FRAMES <= input_frame_offset <= MAX_MOVIE_FRAMES,
            "input frame offset is outside the bounded movie")
    require(0 <= capture_frame_offset <= MAX_MOVIE_FRAMES,
            "capture frame offset is outside the bounded movie")
    require(0 <= video_index_offset <= MAX_MOVIE_FRAMES,
            "video index offset is outside the bounded movie")
    require(0 <= sample_prefix_frames <= 1,
            "fixed PCM prefix must be zero or one stereo sample frame")
    expected_movie_frames = frontend_frames - 1
    schedule = read_schedule(inputs_path)
    first_cross = next((frame for frame, snapshot in schedule if snapshot[0][0] == 1), None)
    require(first_cross is not None and first_cross > 1,
            "canonical schedule has no bounded port-1 Cross edge")
    first_cross_capture = first_cross - input_frame_offset + 1
    require(2 <= first_cross_capture <= frontend_frames,
            "first Cross does not map to a bounded capture frame with a preceding frame")
    expected_edge_capture_frames = f"{first_cross_capture - 1},{first_cross_capture}"
    expected_edge_runner_frames = ",".join(
        str(frame + capture_frame_offset)
        for frame in (first_cross_capture - 1, first_cross_capture)
    )
    expected_manifest = {
        "schema": "1",
        "frontend_frames": str(frontend_frames),
        "input_frame_offset": str(input_frame_offset),
        "capture_frame_offset": str(capture_frame_offset),
        "video_index_offset": str(video_index_offset),
        "sample_prefix_frames": str(sample_prefix_frames),
        "first_cross_frame": str(first_cross),
        "edge_capture_frames": expected_edge_capture_frames,
        "edge_runner_frames": expected_edge_runner_frames,
    }
    expected_predicates = (
        "normal_disc_boot", "canonical_inputs", "edge_alignment",
        "shifted_control", "video_motion", "session_audio",
    )
    reference = read_bounded(reference_pcm_path, PCM_LIMIT, "runner PCM reference")
    max_audio_bytes = frontend_frames * 887 * PCM_ALIGN + 4096
    require(len(reference) <= max_audio_bytes, "runner PCM reference exceeds the bounded game capture")
    selected_audio = {}
    input_digests = {}
    video_pixels = {}
    for label, directory in (("game-a", Path(game_a_dir)), ("game-b", Path(game_b_dir))):
        manifest = read_game_manifest(directory / "game-predicates.txt")
        for key, expected in expected_manifest.items():
            require(manifest[key] == expected,
                    f"{label} game predicate summary has wrong {key}: expected {expected}, got {manifest[key]}")
        for predicate in expected_predicates:
            require(manifest[predicate] == "pass",
                    f"{label} game predicate failed: {predicate}={manifest[predicate]}")
        _movie_data, movie_frames = parse_movie(directory / "playable.bsv")
        require(len(movie_frames) == expected_movie_frames,
                f"{label} BSV frame count is {len(movie_frames)}, expected {expected_movie_frames}")
        input_digests[label] = compare_movie_schedule(movie_frames, schedule, input_frame_offset)
        raw_audio = read_bounded(directory / "game.pcm", max_audio_bytes, f"{label} raw PCM")
        selected = fixed_pcm_prefix(raw_audio, reference, sample_prefix_frames, max_audio_bytes)
        require(any(sample != 0 for (sample,) in struct.iter_unpack("<h", selected)),
                f"{label} game PCM is silent")
        selected_audio[label] = selected
        for frame in GAME_VIDEO_FRAMES:
            image_path = directory / f"game.{frame}.bmp"
            _data, width, height, _depth, _offset, _stride, _top_down, pixels = bmp(image_path)
            require((width, height) == (320, 240),
                    f"{label} video frame {frame} has dimensions {width}x{height}, expected 320x240")
            video_pixels[(label, frame)] = pixels
    require(input_digests["game-a"] == input_digests["game-b"],
            "repeated game input snapshots differ")
    require(selected_audio["game-a"] == selected_audio["game-b"],
            "repeated game PCM differs")
    require(selected_audio["game-a"] == reference,
            "game PCM differs from the runner reference")
    for frame in GAME_VIDEO_FRAMES:
        runner_path = Path(runner_dir) / f"runner.{frame}.bmp"
        _data, width, height, _depth, _offset, _stride, _top_down, pixels = bmp(runner_path)
        require((width, height) == (320, 240),
                f"runner video frame {frame} has dimensions {width}x{height}, expected 320x240")
        require(video_pixels[("game-a", frame)] == video_pixels[("game-b", frame)],
                f"repeated game video differs at frame {frame}")
        require(video_pixels[("game-a", frame)] == pixels,
                f"game video differs from the runner at frame {frame}")
    require(video_pixels[("game-a", GAME_VIDEO_FRAMES[0])] !=
            video_pixels[("game-a", GAME_VIDEO_FRAMES[1])],
            "game video frames are not distinct")

    output = Path(output_dir)
    output.mkdir(parents=True, exist_ok=True)
    audio_digest = hashlib.sha256(reference).hexdigest()
    hashes = [
        f"{input_digests['game-a']}  input_snapshots_sha256",
        f"{audio_digest}  native_pcm_sha256",
    ]
    for frame in GAME_VIDEO_FRAMES:
        digest = hashlib.sha256(video_pixels[("game-a", frame)]).hexdigest()
        hashes.append(f"{digest}  video_frame_index_{frame}_rgb_sha256")
    (output / "game-results.sha256").write_text("\n".join(hashes) + "\n", encoding="ascii")
    predicate_lines = [
        f"frontend_frames={frontend_frames}",
        f"bsv_movie_frames={expected_movie_frames}",
        f"input_frame_offset={input_frame_offset}",
        f"capture_frame_offset={capture_frame_offset}",
        f"video_index_offset={video_index_offset}",
        f"sample_prefix_frames={sample_prefix_frames}",
        f"native_pcm_samples={len(reference) // PCM_ALIGN}",
        f"edge_capture_frames={expected_edge_capture_frames}",
        f"edge_runner_frames={expected_edge_runner_frames}",
        f"video_frame_indices={GAME_VIDEO_FRAMES[0]},{GAME_VIDEO_FRAMES[1]}",
        f"runner_global_frames={GAME_VIDEO_FRAMES[0] + video_index_offset},{GAME_VIDEO_FRAMES[1] + video_index_offset}",
    ]
    predicate_lines.extend(f"{predicate}=pass" for predicate in expected_predicates)
    predicate_lines.extend((
        "repeat_input_equality=pass", "repeat_video_equality=pass",
        "repeat_audio_equality=pass", "runner_video_equality=pass",
        "runner_audio_equality=pass", "gameplay_motion=pass",
    ))
    (output / "game-predicates.txt").write_text("\n".join(predicate_lines) + "\n", encoding="ascii")
    print(
        f"game-results: frames={frontend_frames} movie_frames={expected_movie_frames} "
        f"input_frame_offset={input_frame_offset} capture_frame_offset={capture_frame_offset} "
        f"video_index_offset={video_index_offset} "
        f"sample_prefix_frames={sample_prefix_frames} "
        f"audio_samples={len(reference) // PCM_ALIGN} audio_sha256={audio_digest} "
        f"input_snapshots_sha256={input_digests['game-a']} "
        + " ".join(f"video_{frame}_sha256={hashlib.sha256(video_pixels[('game-a', frame)]).hexdigest()}"
                   for frame in GAME_VIDEO_FRAMES)
    )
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
    expect_rejection(lambda: capture_pcm_window(reference[:-PCM_ALIGN], reference, 1024),
                     "raw PCM size")
    expect_rejection(lambda: capture_pcm_window(reference + edge + edge, reference, 1024),
                     "reference_at_capture_start=yes")
    expect_rejection(lambda: capture_pcm_window(edge + edge + reference, reference, 1024),
                     "reference_at_capture_end=yes")
    expect_rejection(lambda: capture_pcm_window(edge + reference + edge, reference, 1024),
                     "capture_start[diff_frames=")
    long_reference = b"".join(struct.pack("<HH", frame, frame ^ 0xA55A) for frame in range(1024))
    inserted_batch = struct.pack("<HH", 0xFFFF, 0x5AA5) * 738
    inserted_capture = long_reference[:512 * PCM_ALIGN] + inserted_batch + long_reference[512 * PCM_ALIGN:]
    expect_rejection(lambda: capture_pcm_window(inserted_capture, long_reference, 8192),
                     "single_insert_exact=yes,inserted_stereo_sample_frames=738,candidate_insert_frame=512")
    changed_inserted_capture = bytearray(inserted_capture)
    changed_inserted_capture[-1] ^= 1
    expect_rejection(lambda: capture_pcm_window(changed_inserted_capture, long_reference, 8192),
                     "single_insert_exact=no,inserted_stereo_sample_frames=738")
    expect_rejection(lambda: capture_pcm_window(edge + bytes(len(reference)), reference, 1024),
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

def synthetic_movie(frame_count, checkpoint=b"c", missing_event=None):
    header = bytearray(54)
    header[:4], header[40:42] = b"2VSB", b"\x02\0"
    for offset, value in ((4, 2), (12, 20), (20, 0), (24, frame_count),
                          (42, 20), (46, len(checkpoint)), (50, len(checkpoint))):
        struct.pack_into("<I", header, offset, value)
    records = bytearray()
    previous_size = None
    for frame in range(frame_count):
        omitted = missing_event if missing_event is not None and missing_event[0] == frame else None
        event_count = 2 * len(JOY_IDS) - (1 if omitted is not None else 0)
        record_size = 8 + event_count * EVENT_SIZE
        records.extend(struct.pack("<IBH", 0 if frame == 0 else previous_size, 0, event_count))
        for port in range(2):
            for ident in JOY_IDS:
                if omitted == (frame, port, ident):
                    continue
                records.extend(struct.pack("<BBBBHh", port, 1, 0, 0, ident, 0))
        records.extend(b"f")
        previous_size = record_size
    return bytes(header) + checkpoint + bytes(records)

def event_value_offset(frames, frame_index, port, ident):
    return next(offset for event_port, event_id, _value, offset in frames[frame_index]
                if event_port == port and event_id == ident)

def input_mapping_self_test(inputs_path):
    schedule = read_schedule(inputs_path)
    with tempfile.TemporaryDirectory(prefix="schway-retroarch-input-map-") as directory:
        root = Path(directory)
        neutral = root / "neutral.bsv"
        replay = root / "canonical.bsv"
        bad = root / "bad.bsv"
        all_inputs = root / "all-buttons.inputs"
        all_seed = root / "all-buttons-neutral.bsv"
        all_replay = root / "all-buttons.bsv"
        all_symbols = "XQsSUDLR1234TO<>"
        all_inputs.write_text(
            "1 p1=digital:.:128,128,128,128 p2=.\n"
            f"2 p1=digital:{all_symbols}:128,128,128,128 p2=.\n"
            f"3 p1=digital:{all_symbols}:128,128,128,128 p2=.\n"
            "4 p1=digital:.:128,128,128,128 p2=.\n",
            encoding="ascii")
        all_seed.write_bytes(synthetic_movie(4))
        schedule_bsv(all_seed, all_inputs, all_replay, 1, 4)
        normalize_bsv(all_replay, all_inputs, 1, 4)

        neutral.write_bytes(synthetic_movie(MAX_MOVIE_FRAMES - 1, checkpoint=b"varied checkpoint"))
        schedule_bsv(neutral, inputs_path, replay, 1, MAX_MOVIE_FRAMES - 1)
        normalize_bsv(replay, inputs_path, 1, MAX_MOVIE_FRAMES - 1)

        expect_rejection(lambda: normalize_bsv(replay, inputs_path, 0, MAX_MOVIE_FRAMES - 1),
                         "input snapshot differs at movie frame")
        frames_data, frames = parse_movie(replay)
        extra = bytearray(frames_data)
        struct.pack_into("<h", extra, event_value_offset(frames, 0, 0, 0), 1)
        bad.write_bytes(extra)
        expect_rejection(lambda: normalize_bsv(bad, inputs_path, 1, MAX_MOVIE_FRAMES - 1),
                         "input snapshot differs at movie frame 1")
        missing = bytearray(frames_data)
        press_frame = next(index for index, snapshot in enumerate(
            expected_movie_snapshots(schedule, len(frames), 1), 1) if snapshot[0][0] == 1)
        struct.pack_into("<h", missing, event_value_offset(frames, press_frame - 1, 0, 0), 0)
        bad.write_bytes(missing)
        expect_rejection(lambda: normalize_bsv(bad, inputs_path, 1, MAX_MOVIE_FRAMES - 1),
                         f"input snapshot differs at movie frame {press_frame}")

        short = root / "short.bsv"
        short.write_bytes(synthetic_movie(729))
        expect_rejection(lambda: normalize_bsv(short, inputs_path, 1, MAX_MOVIE_FRAMES - 1),
                         "unexpected replay frame count: expected 1499, got 729")

        truncated = synthetic_movie(2)
        truncated_header = bytearray(truncated)
        struct.pack_into("<I", truncated_header, 24, 3)
        bad.write_bytes(truncated_header)
        expect_rejection(lambda: parse_movie(bad), "truncated replay frame header 3")

        incomplete = synthetic_movie(2, missing_event=(0, 1, 15))
        bad.write_bytes(incomplete)
        expect_rejection(lambda: parse_movie(bad), "incomplete joypad event set in frame 1")

        duplicate = bytearray(synthetic_movie(2))
        event_start = 54 + struct.unpack_from("<I", duplicate, 50)[0] + 7
        struct.pack_into("<H", duplicate, event_start + EVENT_SIZE + 4, 0)
        bad.write_bytes(duplicate)
        expect_rejection(lambda: parse_movie(bad), "duplicate joypad id in frame 1")

        unknown = bytearray(synthetic_movie(2))
        struct.pack_into("<H", unknown, event_start + 4, 16)
        bad.write_bytes(unknown)
        expect_rejection(lambda: parse_movie(bad), "unexpected joypad id in frame 1")

        checkpoint = bytearray(synthetic_movie(2))
        struct.pack_into("<I", checkpoint, 50, 0)
        bad.write_bytes(checkpoint)
        expect_rejection(lambda: parse_movie(bad), "invalid checkpoint lengths")

        legacy = root / "legacy-neutral.bsv"
        legacy_patched = root / "legacy-cross.bsv"
        legacy.write_bytes(synthetic_movie(MOVIE_FRAMES))
        patch_movie(legacy, legacy_patched)
        legacy_data, legacy_frames = parse_movie(legacy_patched)
        differences = [index for index, (before, after) in enumerate(zip(legacy.read_bytes(), legacy_data))
                       if before != after]
        require(len(differences) == 1, "legacy final-Cross control changed more than one byte")
        require(legacy_frames[-1][0][:3] == (0, 0, 1), "legacy final-Cross edit changed the wrong event")
    print("RetroArch input mapping controls passed")

def write_synthetic_bmp(path, rgb):
    width, height = 320, 240
    row = bytes((rgb[2], rgb[1], rgb[0])) * width
    pixels = row * height
    image_size = len(pixels)
    header = struct.pack("<2sIHHI", b"BM", 54 + image_size, 0, 0, 54)
    dib = struct.pack("<IiiHHIIiiII", 40, width, height, 1, 24, 0, image_size, 0, 0, 0, 0)
    Path(path).write_bytes(header + dib + pixels)

def write_game_manifest(directory, inputs_path, input_frame_offset, capture_frame_offset,
                        video_index_offset, sample_prefix_frames):
    first_cross = next(frame for frame, snapshot in read_schedule(inputs_path)
                       if snapshot[0][0] == 1)
    values = (
        ("schema", "1"), ("frontend_frames", str(MAX_MOVIE_FRAMES)),
        ("input_frame_offset", str(input_frame_offset)),
        ("capture_frame_offset", str(capture_frame_offset)),
        ("video_index_offset", str(video_index_offset)),
        ("sample_prefix_frames", str(sample_prefix_frames)),
        ("first_cross_frame", str(first_cross)),
        ("edge_capture_frames",
         f"{first_cross - input_frame_offset},{first_cross - input_frame_offset + 1}"),
        ("edge_runner_frames",
         f"{first_cross - input_frame_offset + capture_frame_offset},"
         f"{first_cross - input_frame_offset + 1 + capture_frame_offset}"),
        ("normal_disc_boot", "pass"), ("canonical_inputs", "pass"),
        ("edge_alignment", "pass"), ("shifted_control", "pass"),
        ("video_motion", "pass"), ("session_audio", "pass"),
    )
    Path(directory, "game-predicates.txt").write_text(
        "".join(f"{key}={value}\n" for key, value in values), encoding="ascii")

def prepare_game_result_fixture(root, inputs_path, reference, sample_prefix_frames=0):
    root = Path(root)
    game_a, game_b, runner = (root / name for name in ("game-a", "game-b", "runner"))
    for directory in (game_a, game_b, runner):
        directory.mkdir(parents=True, exist_ok=True)
    reference_path = root / "reference.pcm"
    reference_path.write_bytes(reference)
    for directory in (game_a, game_b):
        (directory / "neutral.bsv").write_bytes(
            synthetic_movie(MAX_MOVIE_FRAMES - 1, checkpoint=b"game result controls"))
        with redirect_stdout(io.StringIO()):
            schedule_bsv(directory / "neutral.bsv", inputs_path, directory / "playable.bsv",
                         2, MAX_MOVIE_FRAMES - 1)
        raw_audio = reference
        if sample_prefix_frames:
            raw_audio = struct.pack("<2h", -31, 47) + reference
        (directory / "game.pcm").write_bytes(raw_audio)
        write_synthetic_bmp(directory / "game.600.bmp", (12, 34, 56))
        write_synthetic_bmp(directory / "game.1200.bmp", (78, 90, 12))
        write_game_manifest(directory, inputs_path, 2, 1, 2, sample_prefix_frames)
    write_synthetic_bmp(runner / "runner.600.bmp", (12, 34, 56))
    write_synthetic_bmp(runner / "runner.1200.bmp", (78, 90, 12))
    return game_a, game_b, runner, reference_path, root / "results"

def game_results_self_test(inputs_path):
    reference = struct.pack("<16h", -31, 47, -5, 9, 0, 1, -2, 3,
                            17, -19, 23, -29, 31, -37, 41, -43)
    with tempfile.TemporaryDirectory(prefix="schway-retroarch-results-") as directory:
        root = Path(directory)
        game_a, game_b, runner, reference_path, output = prepare_game_result_fixture(
            root, inputs_path, reference)
        with redirect_stdout(io.StringIO()):
            game_results(inputs_path, game_a, game_b, runner, reference_path,
                         MAX_MOVIE_FRAMES, 2, 1, 2, 0, output)
        result_hashes = (output / "game-results.sha256").read_text(encoding="ascii")
        predicates = (output / "game-predicates.txt").read_text(encoding="ascii")
        require("video_frame_index_600_rgb_sha256" in result_hashes and
                "video_frame_index_1200_rgb_sha256" in result_hashes and
                "native_pcm_sha256" in result_hashes,
                "game result summary omitted a named result")
        require("input_frame_offset=2" in predicates and
                "capture_frame_offset=1" in predicates and
                "video_index_offset=2" in predicates and
                "edge_capture_frames=518,519" in predicates and
                "edge_runner_frames=519,520" in predicates and
                "runner_global_frames=602,1202" in predicates and
                "runner_audio_equality=pass" in predicates and
                "repeat_video_equality=pass" in predicates,
                "game predicate summary omitted a required equality")
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 1, 1, 2, 0, output),
                         "game-a game predicate summary has wrong input_frame_offset")
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 2, 2, 0, output),
                         "game-a game predicate summary has wrong capture_frame_offset")
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 1, 0, output),
                         "game-a game predicate summary has wrong video_index_offset")

        movie_path = game_a / "playable.bsv"
        movie_data = movie_path.read_bytes()
        movie_path.write_bytes(synthetic_movie(729))
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "game-a BSV frame count is 729, expected 1499")
        movie_path.write_bytes(movie_data)

        audio_path = game_a / "game.pcm"
        audio_path.write_bytes(reference[:-PCM_ALIGN])
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "raw PCM byte count")
        audio_path.write_bytes(reference)

        audio_path.write_bytes(struct.pack("<2h", -31, 47) + reference)
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "raw PCM byte count")
        audio_path.write_bytes(reference)

        changed_audio = bytearray(reference)
        changed_audio[-1] ^= 1
        audio_path.write_bytes(changed_audio)
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "captured PCM differs from the runner reference")
        audio_path.write_bytes(reference)
        wrong_reference = root / "altered-runner-reference.pcm"
        wrong_reference.write_bytes(changed_audio)
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, wrong_reference,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "captured PCM differs from the runner reference")

        frame_path = game_b / "game.600.bmp"
        frame_data = bytearray(frame_path.read_bytes())
        frame_data[-1] ^= 0xFF
        frame_path.write_bytes(frame_data)
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "repeated game video differs at frame 600")
        write_synthetic_bmp(frame_path, (12, 34, 56))

        runner_frame = runner / "runner.1200.bmp"
        write_synthetic_bmp(runner_frame, (78, 90, 13))
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "game video differs from the runner at frame 1200")
        write_synthetic_bmp(runner_frame, (78, 90, 12))

        movie_path = game_b / "playable.bsv"
        movie_data, movie_frames = parse_movie(movie_path)
        changed_movie = bytearray(movie_data)
        struct.pack_into("<h", changed_movie,
                         event_value_offset(movie_frames, 520 - 2 - 1, 0, 0), 0)
        movie_path.write_bytes(changed_movie)
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "input snapshot differs at movie frame 518")
        movie_path.write_bytes(movie_data)

        game_a, game_b, runner, reference_path, output = prepare_game_result_fixture(
            root / "fixed-prefix", inputs_path, reference, sample_prefix_frames=1)
        with redirect_stdout(io.StringIO()):
            game_results(inputs_path, game_a, game_b, runner, reference_path,
                         MAX_MOVIE_FRAMES, 2, 1, 2, 1, output)
        audio_path = game_a / "game.pcm"
        audio_path.write_bytes(reference + struct.pack("<2h", -2, 3))
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 1, output),
                         "captured PCM differs from the runner reference at the fixed sample prefix")

        silent_root = root / "silent"
        game_a, game_b, runner, reference_path, output = prepare_game_result_fixture(
            silent_root, inputs_path, bytes(len(reference)))
        expect_rejection(lambda: game_results(inputs_path, game_a, game_b, runner, reference_path,
                                              MAX_MOVIE_FRAMES, 2, 1, 2, 0, output),
                         "game-a game PCM is silent")
    print("RetroArch game result controls passed")

def self_test():
    with tempfile.TemporaryDirectory(prefix="schway-retroarch-self-test-") as directory:
        movie = Path(directory) / "movie.bsv"
        header = bytearray(synthetic_movie(MOVIE_FRAMES))[:54]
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
    usage = "usage: verify.py self-test|input-mapping-self-test|game-results-self-test|game-results|schedule-bsv|normalize-bsv|compare|pixel-control|dimension-control|distinct|patch|capture-pcm ..."
    commands = {
        "self-test": (0, lambda a: self_test()), "compare": (4, lambda a: compare(a[0], a[1], (int(a[2]), int(a[3])))),
        "pixel-control": (3, lambda a: pixel_control(a[0], *map(int, a[1:]))), "dimension-control": (3, lambda a: dimension_control(a[0], *map(int, a[1:]))),
        "distinct": (2, lambda a: distinct(a[0], a[1])), "patch": (2, lambda a: patch_movie(a[0], a[1])),
        "capture-pcm": (3, lambda a: raw_pcm_capture(a[0], a[1], int(a[2]))),
        "input-mapping-self-test": (1, lambda a: input_mapping_self_test(a[0])),
        "game-results-self-test": (1, lambda a: game_results_self_test(a[0])),
        "game-results": (11, lambda a: game_results(a[0], a[1], a[2], a[3], a[4],
                                                      int(a[5]), int(a[6]), int(a[7]),
                                                      int(a[8]), int(a[9]), a[10])),
        "schedule-bsv": (5, lambda a: schedule_bsv(a[0], a[1], a[2], int(a[3]), int(a[4]))),
        "normalize-bsv": (4, lambda a: normalize_bsv(a[0], a[1], int(a[2]), int(a[3])))}
    require(bool(args) and args[0] in commands and len(args[1:]) == commands[args[0]][0], usage)
    return commands[args[0]][1](args[1:]) or 0

if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, struct.error, ValueError) as error:
        sys.exit(f"verify: {error}")
