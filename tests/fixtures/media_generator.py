#!/usr/bin/env python3
"""Exercise deterministic fields in generated disc media."""

import argparse
import hashlib
import importlib.util
import json
import os
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile
import unittest
from unittest import mock


sys.dont_write_bytecode = True
PROJECT_ROOT = pathlib.Path(__file__).resolve().parents[2]
generator_path = (PROJECT_ROOT / "tools" / "gen_disc.py").resolve()
if len(sys.argv) < 2 or pathlib.Path(sys.argv[1]).resolve() != generator_path:
    raise SystemExit("media_generator.py requires the repository-owned tools/gen_disc.py input")


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise SystemExit(f"could not load {name}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


generator = load_module("schwaystation_gen_disc", generator_path)
edc_reference = load_module("schwaystation_gen_ecm", generator_path.with_name("gen_ecm.py"))
DEFAULT_WORK_ROOT = PROJECT_ROOT / "build" / "phase18-media-parity"
HISTORICAL_RUN = 48622795972
HISTORICAL_HEAD = "e6b1afedb5bd4117d22829a198478e4cd914e809"
HISTORICAL_ARTIFACT = "hashes-linux-x64"
HISTORICAL_ARTIFACT_ID = 16444902706
HISTORICAL_ARTIFACT_SHA256 = "062ac3b4f34649b21abcb93353f434df9e68e52b3a024017c0f538da0d9b9202"
HISTORICAL_OPENBIOS_JOB = 149425486159
HISTORICAL_LINUX_JOB = 149425696078
HISTORICAL_FIXTURE_PATHS = (
    "SYSTEM.CNF", "SYSTEM.CNF.playlist", "disc_boot.bin", "disc_boot.chd",
    "disc_boot.cue", "disc_boot.exe", "disc_boot.xml", "disc_boot_legacy.ccd",
    "disc_boot_legacy.img", "disc_boot_legacy.sub", "disc_boot_legacy_ccd.manifest",
    "disc_boot_legacy_ecm.manifest", "disc_boot_legacy_image.cue",
    "disc_boot_legacy_literal.cue", "disc_boot_legacy_literal.ecm",
    "disc_boot_legacy_modeled.cue", "disc_boot_legacy_modeled.ecm",
    "disc_boot_legacy_source.cue", "disc_boot_pbp.bin", "disc_boot_pbp.cue",
    "disc_boot_pbp.exe", "disc_boot_pbp.xml", "disc_boot_pbp_source.bin",
    "disc_boot_pbp_source.cue", "disc_boot_playlist.bin", "disc_boot_playlist.cue",
    "disc_boot_playlist.xml", "disc_boot_playlist_track02.bin", "disc_boot_runner.m3u",
    "disc_boot_selected_no_boot.m3u", "disc_boot_track02.bin", "dma_chain.exe",
    "exc_default.exe", "exc_handler.exe", "exc_matrix.exe", "exit_port.exe",
    "exit_port_fail.exe", "fault_cop_unusable.exe", "fault_exception_loop.exe",
    "fault_misaligned_fetch.exe", "fault_misaligned_read.exe",
    "fault_misaligned_write.exe", "fault_reserved_instruction.exe",
    "fault_unmapped_fetch.exe", "fault_unmapped_read.exe", "fault_unmapped_write.exe",
    "gap_write.exe", "gpu_motion.exe", "gte_vectors.exe", "hang.exe", "hello.exe",
    "mailbox_crc.exe", "mailbox_fault.exe", "media/cdda.wav", "media/media.sha256",
    "media/movie.str", "media/xa.xa", "memcard_roundtrip.exe", "pad_counter.exe",
    "pocketstation_storage.exe", "schwaystation-disc_boot.pbp", "spu_tone.exe",
    "stub.bin", "timers_lines.exe", "timers_lines_d10_w10.exe",
    "timers_lines_d10_w5.exe", "timers_lines_d4_w1.exe", "timers_lines_d4_w4.exe",
    "timers_lines_d5_w5.exe", "timers_lines_d7_w7.exe", "timers_lines_d8_w2.exe",
    "timers_lines_d8_w8.exe", "unbuilt.exe",
)
NEW_PLAYABLE_FIXTURE_PATHS = (
    "playable.exe", "playable/PLAY.EXE", "playable/SYSTEM.CNF", "playable/playable.bin",
    "playable/playable.cue", "playable/playable.xml",
)
HISTORICAL_PROVENANCE_KEYS = (
    "run", "head", "attempt", "openbios_job", "linux_x64_job", "artifact",
    "artifact_id", "artifact_sha256", "raw_hashes_sha256", "runner_image",
    "runner_image_version", "runner_os", "psxavenc_commit", "ffmpeg_version",
    "encoder_fingerprint",
)
EXPECTED_LGPL_OPTIONS = (
    "--disable-gpl", "--disable-nonfree", "--disable-version3", "--disable-autodetect",
    "--disable-everything", "--disable-network", "--disable-doc", "--disable-debug", "--enable-asm",
    "--enable-runtime-cpudetect", "--disable-hwaccels", "--enable-shared",
    "--disable-static", "--enable-avformat", "--enable-avcodec", "--enable-avutil", "--enable-avfilter",
    "--enable-swresample", "--enable-swscale", "--enable-ffmpeg", "--enable-ffprobe",
    "--enable-protocol=file", "--enable-demuxer=image2,matroska,wav",
    "--enable-decoder=bmp,ffv1,pcm_s16le,ppm", "--enable-encoder=bmp",
    "--enable-filter=scale,select", "--enable-muxer=image2,pcm_s16le",
)


class MediaVerificationError(RuntimeError):
    """A baseline, tool identity or parity invariant failed."""


def sha256_bytes(value):
    return hashlib.sha256(value).hexdigest()


def safe_relative_path(value):
    path = pathlib.PurePosixPath(value)
    if path.is_absolute() or not value or "\\" in value or any(part in ("", ".", "..") for part in path.parts):
        raise MediaVerificationError(f"fixture path is not a safe relative path: {value!r}")
    return path


def immutable_write(path, payload):
    path = pathlib.Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists():
        if path.read_bytes() != payload:
            raise MediaVerificationError(f"refusing to replace immutable evidence: {path}")
        return
    with path.open("xb") as output:
        output.write(payload)


def run_capture(command, *, cwd=PROJECT_ROOT, env=None, timeout=180):
    retry_api = command[:2] == ["gh", "api"]
    for attempt in range(3):
        try:
            result = subprocess.run(command, cwd=cwd, env=env, check=False, capture_output=True,
                                    text=True, encoding="utf-8", errors="replace", timeout=timeout)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise MediaVerificationError(f"command could not complete: {command[0]} ({error})") from error
        if result.returncode == 0:
            return result.stdout, result.stderr
        detail = (result.stderr or result.stdout).strip().splitlines()
        tail = " | ".join(detail[-4:])
        retryable = retry_api and re.search(r"\bHTTP 50[234]\b", tail, re.IGNORECASE)
        if not retryable or attempt == 2:
            raise MediaVerificationError(f"command failed ({result.returncode}): {command[0]}: {tail}")
        time.sleep(0.5 * (2 ** attempt))
    raise AssertionError("unreachable GitHub API retry state")


_LOG_FAULT = re.compile(r"(?i)\b(error|fatal|failed|not found|could not|no such|unable to)\b")


def fault_lines(lines, limit=6):
    """The lines that name a fault, so a nested configure's cause survives the tail.

    A failing CMake configure ends with its include stack, so the last few lines
    say only "Configuring incomplete"; the cause is further up the log.
    """
    faults = [line.strip() for line in lines if _LOG_FAULT.search(line)]
    return faults[:limit] or [line.strip() for line in lines[-limit:]]


def run_logged(command, log_path, *, cwd=PROJECT_ROOT, env=None):
    pathlib.Path(log_path).parent.mkdir(parents=True, exist_ok=True)
    try:
        with pathlib.Path(log_path).open("wb") as log_file:
            result = subprocess.run(command, cwd=cwd, env=env, check=False,
                                    stdout=log_file, stderr=subprocess.STDOUT)
    except OSError as error:
        raise MediaVerificationError(f"could not start {command[0]}: {error}") from error
    if result.returncode != 0:
        lines = pathlib.Path(log_path).read_text(encoding="utf-8", errors="replace").splitlines()
        tail = " | ".join(fault_lines(lines))
        raise MediaVerificationError(
            f"command failed ({result.returncode}): {command[0]}; log={pathlib.Path(log_path)}; {tail}"
        )
    return {"argv": [str(part) for part in command], "exit_status": result.returncode,
            "log": pathlib.Path(log_path).relative_to(PROJECT_ROOT).as_posix()}


def gh_json(endpoint):
    output, _ = run_capture(["gh", "api", endpoint], timeout=60)
    try:
        return json.loads(output)
    except json.JSONDecodeError as error:
        raise MediaVerificationError(f"GitHub API returned invalid JSON for {endpoint}") from error


def gh_job_log(job_id):
    output, _ = run_capture(["gh", "api", "--allow-escape-sequences",
                             f"repos/szTheory/schwaystation/actions/jobs/{job_id}/logs"], timeout=90)
    output = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", output)
    return output.replace("\x00", "")


def history_pin_rows():
    rows = {}
    for line in (PROJECT_ROOT / "pins.txt").read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) >= 4:
            rows[parts[0]] = parts
    if "psxavenc" not in rows or "ffmpeg-fixture-8.0.3" not in rows:
        raise MediaVerificationError("required pinned encoder or FFmpeg source identity is absent")
    return rows


def artifact_text_from_zip(archive_path):
    try:
        with zipfile.ZipFile(archive_path) as archive:
            entries = archive.infolist()
            if len(entries) != 1 or entries[0].filename != "hashes.txt" or entries[0].is_dir():
                raise MediaVerificationError("historical artifact must contain only the hashes.txt text file")
            if archive.testzip() is not None:
                raise MediaVerificationError("historical artifact ZIP failed its CRC check")
            return archive.read(entries[0]).decode("ascii")
    except (OSError, zipfile.BadZipFile, UnicodeDecodeError) as error:
        raise MediaVerificationError(f"historical artifact is not a valid text-only ZIP: {error}") from error


def parse_fixture_rows(text, *, require_complete=True):
    rows = {}
    for line in text.splitlines():
        if not line.startswith("fixture "):
            continue
        match = re.fullmatch(r"fixture (.+) sha256 ([0-9a-f]{64})", line)
        if match is None:
            raise MediaVerificationError(f"malformed historical fixture hash row: {line}")
        path = match.group(1)
        safe_relative_path(path)
        if path in rows:
            raise MediaVerificationError(f"duplicate historical fixture hash row: {path}")
        rows[path] = match.group(2)
    if require_complete:
        actual = set(rows)
        expected = set(HISTORICAL_FIXTURE_PATHS)
        missing = sorted(expected - actual)
        extra = sorted(actual - expected)
        if missing or extra:
            raise MediaVerificationError(
                f"historical fixture inventory mismatch: missing={missing}, extra={extra}"
            )
    required_media = {"media/cdda.wav", "media/movie.str", "media/xa.xa", "media/media.sha256"}
    if not required_media.issubset(rows):
        raise MediaVerificationError("historical fixture inventory lacks required media rows")
    if "disc_boot.bin" not in rows or "disc_boot.chd" not in rows or "disc_boot_legacy.ccd" not in rows:
        raise MediaVerificationError("historical fixture inventory lacks disc and legacy image rows")
    if not any(path.endswith(".exe") for path in rows):
        raise MediaVerificationError("historical fixture inventory lacks guest executable rows")
    return rows


def parse_baseline_text(text):
    headers = {}
    row_text = []
    for line in text.splitlines():
        if line.startswith("# ") and "=" in line:
            key, value = line[2:].split("=", 1)
            headers[key] = value
        elif line.startswith("fixture "):
            row_text.append(line)
    missing_headers = sorted(set(HISTORICAL_PROVENANCE_KEYS) - set(headers))
    if missing_headers:
        raise MediaVerificationError(f"historical baseline provenance missing: {missing_headers}")
    if headers.get("run") != str(HISTORICAL_RUN) or headers.get("head") != HISTORICAL_HEAD:
        raise MediaVerificationError("historical baseline provenance identifies the wrong run or head")
    if headers.get("artifact") != HISTORICAL_ARTIFACT or headers.get("artifact_id") != str(HISTORICAL_ARTIFACT_ID):
        raise MediaVerificationError("historical baseline provenance identifies the wrong artifact")
    if headers.get("artifact_sha256") != HISTORICAL_ARTIFACT_SHA256:
        raise MediaVerificationError("historical baseline artifact digest differs from the frozen contract")
    rows = parse_fixture_rows("\n".join(row_text))
    if headers.get("row_count") != str(len(HISTORICAL_FIXTURE_PATHS)):
        raise MediaVerificationError("historical baseline row-count provenance is incorrect")
    return headers, rows


def strip_log_controls(text):
    text = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", text)
    return "\n".join(line for line in text.splitlines() if "Worker ID:" not in line)


def normalize_job_log(text):
    text = strip_log_controls(text)
    return "\n".join(re.sub(r"^\d{4}-\d\d-\d\dT[^ ]+Z ", "", line)
                     for line in text.splitlines())


def collect_historical_identity(*, download_archive=False, work_root=DEFAULT_WORK_ROOT):
    run = gh_json(f"repos/szTheory/schwaystation/actions/runs/{HISTORICAL_RUN}")
    if (run.get("id") != HISTORICAL_RUN or run.get("repository", {}).get("full_name") != "szTheory/schwaystation" or
            run.get("head_sha") != HISTORICAL_HEAD or run.get("run_attempt") != 1 or
            run.get("event") != "pull_request" or run.get("status") != "completed" or
            run.get("conclusion") != "success"):
        raise MediaVerificationError("historical CI run identity/status does not match the frozen contract")
    jobs = gh_json(f"repos/szTheory/schwaystation/actions/runs/{HISTORICAL_RUN}/jobs?per_page=100").get("jobs", [])
    job_by_id = {job.get("id"): job for job in jobs}
    openbios = job_by_id.get(HISTORICAL_OPENBIOS_JOB)
    linux_job = job_by_id.get(HISTORICAL_LINUX_JOB)
    if (not openbios or openbios.get("name") != "openbios" or openbios.get("conclusion") != "success" or
            not linux_job or linux_job.get("name") != "build (linux-x64)" or linux_job.get("conclusion") != "success"):
        raise MediaVerificationError("historical media producer or Linux hash job is not the expected successful job")
    artifacts = gh_json(
        f"repos/szTheory/schwaystation/actions/runs/{HISTORICAL_RUN}/artifacts?per_page=100"
    ).get("artifacts", [])
    matches = [artifact for artifact in artifacts if artifact.get("name") == HISTORICAL_ARTIFACT]
    if len(matches) != 1:
        raise MediaVerificationError("historical run does not have exactly one hashes-linux-x64 artifact")
    artifact = matches[0]
    if (artifact.get("id") != HISTORICAL_ARTIFACT_ID or artifact.get("expired") is not False or
            artifact.get("workflow_run", {}).get("id") != HISTORICAL_RUN or
            artifact.get("digest") != f"sha256:{HISTORICAL_ARTIFACT_SHA256}"):
        raise MediaVerificationError("historical text artifact ID, availability or digest changed")

    # The linux-x64 job builds the fixture media with the pinned encoder and generator; the openbios job builds the
    # BIOS. The log must show that pinned encoder source, the encoder's own fingerprint for the pinned FFmpeg
    # version, and the generator's coverage line.
    producer_log = normalize_job_log(gh_job_log(HISTORICAL_LINUX_JOB))
    linux_log = producer_log
    image_match = re.search(r"Image: (ubuntu-26[.]04)\s+Version: ([0-9.]+)", producer_log)
    if not image_match:
        raise MediaVerificationError("historical producer log does not identify its Ubuntu runner image/version")
    runner_os = "Ubuntu 26.04.1 LTS"
    if not re.search(r"Operating System\s+Ubuntu\s+26[.]04[.]1\s+LTS", producer_log):
        raise MediaVerificationError("historical producer log does not identify Ubuntu 26.04.1 LTS")
    pins = history_pin_rows()
    psxavenc_commit = pins["psxavenc"][1]
    ffmpeg_version = pins["ffmpeg-fixture-8.0.3"][1]
    if f"psxavenc-{psxavenc_commit}" not in producer_log:
        raise MediaVerificationError("historical media producer log does not show the pinned encoder source")
    fingerprints = re.findall(
        r'\{"encoder_fingerprint": "([0-9a-f]{64})", "ffmpeg_version": "([0-9.]+)", '
        r'"psxavenc_help_exit_status": 1, "runtime_launcher": ""\}', producer_log)
    if len(fingerprints) != 1:
        raise MediaVerificationError("historical producer log lacks one pinned encoder fingerprint")
    encoder_fingerprint, logged_ffmpeg_version = fingerprints[0]
    if logged_ffmpeg_version != ffmpeg_version:
        raise MediaVerificationError("historical media producer built a different FFmpeg version")
    if not re.search(r"disc media coverage: XA=\d+, CD-DA=\d+, STR=\d+ frames", producer_log):
        raise MediaVerificationError("historical media producer log does not show the generator's coverage line")
    if f"name: {HISTORICAL_ARTIFACT}" not in linux_log or f"Artifact ID {HISTORICAL_ARTIFACT_ID}" not in linux_log:
        raise MediaVerificationError("successful Linux job log does not identify the historical hashes artifact")
    if f"SHA256 digest of uploaded artifact is {HISTORICAL_ARTIFACT_SHA256}" not in linux_log:
        raise MediaVerificationError("successful Linux job log does not record the historical artifact digest")

    identity = {
        "schema": "schwaystation-historical-media-v1",
        "run": HISTORICAL_RUN,
        "head": HISTORICAL_HEAD,
        "attempt": 1,
        "openbios_job": HISTORICAL_OPENBIOS_JOB,
        "linux_x64_job": HISTORICAL_LINUX_JOB,
        "artifact": HISTORICAL_ARTIFACT,
        "artifact_id": HISTORICAL_ARTIFACT_ID,
        "artifact_sha256": HISTORICAL_ARTIFACT_SHA256,
        "runner_image": image_match.group(1),
        "runner_image_version": image_match.group(2),
        "runner_os": runner_os,
        "psxavenc_commit": psxavenc_commit,
        "ffmpeg_version": ffmpeg_version,
        "encoder_fingerprint": encoder_fingerprint,
        "historical_encoder_command": "tools/build-fixture-media.sh build/ci/phase18-media-tools build/ci/disc-media",
        "historical_generation_command": "python3 tools/gen_disc.py --output-dir build/ci/disc-media --encoder build/ci/phase18-media-tools/bin/psxavenc",
    }
    if download_archive:
        scratch = pathlib.Path(work_root) / "scratch"
        scratch.mkdir(parents=True, exist_ok=True)
        archive_path = scratch / "historical-hashes.zip"
        endpoint = f"repos/szTheory/schwaystation/actions/artifacts/{HISTORICAL_ARTIFACT_ID}/zip"
        try:
            with archive_path.open("wb") as archive_output:
                result = subprocess.run(["gh", "api", endpoint], cwd=PROJECT_ROOT,
                                        stdout=archive_output, stderr=subprocess.PIPE, check=False,
                                        timeout=120)
            if result.returncode != 0:
                detail = result.stderr.decode("utf-8", errors="replace").strip()
                raise MediaVerificationError(f"historical artifact download failed ({result.returncode}): {detail}")
            archive_sha = hashlib.sha256(archive_path.read_bytes()).hexdigest()
            if archive_sha != HISTORICAL_ARTIFACT_SHA256:
                raise MediaVerificationError("downloaded historical artifact digest differs from GitHub metadata")
            raw_text = artifact_text_from_zip(archive_path)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise MediaVerificationError(f"historical artifact download could not complete: {error}") from error
        finally:
            archive_path.unlink(missing_ok=True)
        identity["raw_hashes_sha256"] = sha256_bytes(raw_text.encode("ascii"))
        return identity, raw_text
    return identity, None


def baseline_headers(identity):
    return {
        "schema": "schwaystation-media-expected-v1",
        "run": str(identity["run"]),
        "head": identity["head"],
        "attempt": str(identity["attempt"]),
        "openbios_job": str(identity["openbios_job"]),
        "linux_x64_job": str(identity["linux_x64_job"]),
        "artifact": identity["artifact"],
        "artifact_id": str(identity["artifact_id"]),
        "artifact_sha256": identity["artifact_sha256"],
        "raw_hashes_sha256": identity["raw_hashes_sha256"],
        "runner_image": identity["runner_image"],
        "runner_image_version": identity["runner_image_version"],
        "runner_os": identity["runner_os"],
        "psxavenc_commit": identity["psxavenc_commit"],
        "ffmpeg_version": identity["ffmpeg_version"],
        "encoder_fingerprint": identity["encoder_fingerprint"],
        "row_count": str(len(HISTORICAL_FIXTURE_PATHS)),
    }


def historical_rows(text):
    # The artifact also carries the playable fixture added after the frozen rows; the baseline projects only the
    # frozen paths, so the inventory check accepts exactly that known extra set.
    rows = parse_fixture_rows(text, require_complete=False)
    expected = set(HISTORICAL_FIXTURE_PATHS)
    missing = sorted(expected - set(rows))
    extra = sorted(set(rows) - expected)
    if missing or extra not in ([], sorted(NEW_PLAYABLE_FIXTURE_PATHS)):
        raise MediaVerificationError(
            f"historical fixture inventory mismatch: missing={missing}, extra={extra}")
    return rows


def render_baseline(identity, original_text):
    rows = historical_rows(original_text)
    headers = baseline_headers(identity)
    lines = [f"# {key}={value}" for key, value in headers.items()]
    lines.extend(f"fixture {path} sha256 {rows[path]}" for path in HISTORICAL_FIXTURE_PATHS)
    return ("\n".join(lines) + "\n").encode("ascii")


def import_media_baseline(baseline_path, work_root):
    baseline_path = pathlib.Path(baseline_path).resolve()
    work_root = pathlib.Path(work_root).resolve()
    expected_root = (PROJECT_ROOT / "build" / "phase18-media-parity").resolve()
    if baseline_path != (PROJECT_ROOT / "tests" / "built" / "media-expected.txt").resolve():
        raise MediaVerificationError("historical baseline must be tests/built/media-expected.txt")
    if work_root != expected_root:
        raise MediaVerificationError("historical import work root must be build/phase18-media-parity")
    identity, original_text = collect_historical_identity(download_archive=True, work_root=work_root)
    baseline_payload = render_baseline(identity, original_text)
    history_root = work_root / "historical"
    immutable_write(history_root / "hashes.txt", original_text.encode("ascii"))
    identity_payload = (json.dumps(identity, sort_keys=True, indent=2) + "\n").encode("utf-8")
    immutable_write(history_root / "artifact.identity.json", identity_payload)
    immutable_write(baseline_path, baseline_payload)
    baseline_headers_out, baseline_rows = parse_baseline_text(baseline_payload.decode("ascii"))
    artifact_rows = historical_rows(original_text)
    if baseline_rows != {path: artifact_rows[path] for path in HISTORICAL_FIXTURE_PATHS}:
        raise MediaVerificationError("historical projection changed fixture hashes")
    print(json.dumps({
        "baseline": baseline_path.relative_to(PROJECT_ROOT).as_posix(),
        "historical_artifact": identity["artifact"],
        "artifact_sha256": identity["artifact_sha256"],
        "raw_hashes_sha256": identity["raw_hashes_sha256"],
        "fixture_rows": len(baseline_rows),
        "runner_image": baseline_headers_out["runner_image"],
        "runner_image_version": baseline_headers_out["runner_image_version"],
    }, sort_keys=True))


SOURCE_FINGERPRINT_PATHS = (
    "CMakeLists.txt", "CMakePresets.json", "PROVENANCE.md", "pins.txt",
    "cmake/DiscFixtures.cmake", "cmake/FixtureMediaToolchain.cmake", "cmake/Psxavenc.cmake",
    "cmake/LegacyDiscFixtures.cmake", "cmake/PBPFixtures.cmake", "cmake/CHDFixtures.cmake",
    "cmake/PlayableFixture.cmake", "tests/fixtures/tests.cmake",
    "tests/fixtures/inventory.txt", "tests/fixtures/manifest.txt",
    "tools/build-fixture-media.sh",
    "tools/gen_disc.py", "tools/gen_ecm.py", "tools/gen_ccd.py", "tools/gen_pbp.py",
    "tests/fixtures/media_generator.py",
)


def source_fingerprint():
    paths = set(SOURCE_FINGERPRINT_PATHS)
    for pattern in ("cmake/*.cmake", "tests/fixtures/*.inputs", "tests/fixtures/*.xml",
                    "tests/fixtures/src/*.asm"):
        paths.update(path.relative_to(PROJECT_ROOT).as_posix() for path in PROJECT_ROOT.glob(pattern))
    digests = {}
    for relative in sorted(paths):
        path = PROJECT_ROOT / relative
        if path.is_file():
            digests[relative] = sha256_bytes(path.read_bytes())
    payload = json.dumps(digests, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return {"sha256": sha256_bytes(payload), "files": digests}


def identity_lines(path):
    result = {}
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            result[key] = value
    return result


def validate_x86_media_configuration(config, config_header):
    target_flags = config.get("target-flags", "").split(";")
    configure_options = config.get("configure-options", "").split(";")
    if config.get("target-arch") != "x86_64" or "--arch=x86_64" not in target_flags:
        raise MediaVerificationError("FFmpeg target is not explicitly x86_64")
    host = config.get("host", "").lower()
    windows = host.startswith("windows-")
    linux_arm = host.startswith("linux-") and any(token in host for token in ("arm", "aarch64"))
    compiler_flags = [flag.split("=", 1)[1] for flag in target_flags if flag.startswith("--cc=")]
    if len(compiler_flags) != 1:
        raise MediaVerificationError("FFmpeg target must record exactly one compiler")
    if "--disable-inline-asm" in configure_options:
        raise MediaVerificationError("FFmpeg configure options must retain inline assembly for frozen transform parity")
    if "#define HAVE_X86ASM 0" not in config_header:
        raise MediaVerificationError("FFmpeg must record HAVE_X86ASM=0 for transform parity")
    if "#define HAVE_SSE2_INLINE 1" not in config_header:
        raise MediaVerificationError("FFmpeg must record HAVE_SSE2_INLINE=1 for frozen transform parity")
    if linux_arm and compiler_flags[0] != config.get("cross-compiler"):
        raise MediaVerificationError("Linux ARM FFmpeg target compiler does not match its x86_64 cross compiler")
    if windows:
        ffmpeg_compiler = config.get("ffmpeg-compiler", "")
        ffmpeg_compiler_name = pathlib.PureWindowsPath(ffmpeg_compiler).name.lower()
        if ffmpeg_compiler_name != "clang-cl.exe":
            raise MediaVerificationError("Windows FFmpeg must record its Clang MSVC-compatible compiler")
        if pathlib.PureWindowsPath(compiler_flags[0]).name.lower() != ffmpeg_compiler_name:
            raise MediaVerificationError("Windows FFmpeg target compiler does not match its recorded Clang compiler")
        if not config.get("ffmpeg-compiler-version"):
            raise MediaVerificationError("Windows FFmpeg must record its Clang compiler version")
        if "/clang:--target=x86_64-pc-windows-msvc" not in config.get("strict-flags", ""):
            raise MediaVerificationError("Windows FFmpeg Clang compiler must target x86_64-pc-windows-msvc")
        if config.get("cmake-generator") not in ("Visual Studio 17 2022", "Visual Studio 18 2026"):
            raise MediaVerificationError("Windows media tool uses an unsupported Visual Studio generator")
        if config.get("cmake-generator-platform") != "x64":
            raise MediaVerificationError("Windows media tool generator platform is not x64")
        if "--target-os=win64" not in target_flags:
            raise MediaVerificationError("Windows FFmpeg target is not explicitly win64")
        if "--disable-x86asm" not in target_flags:
            raise MediaVerificationError("Windows x86_64 FFmpeg must disable x86asm")
        host_target_flags = {
            "--host-cc=clang-cl.exe",
            "--host-cflags=/clang:--target=x86_64-pc-windows-msvc",
            "--host-ld=clang-cl.exe",
            "--host-ldflags=/clang:--target=x86_64-pc-windows-msvc",
        }
        if not host_target_flags.issubset(target_flags):
            raise MediaVerificationError(
                "Windows FFmpeg host compiler and linker must target x86_64-pc-windows-msvc")
        if config.get("x86-assembler"):
            raise MediaVerificationError("Windows x86_64 FFmpeg must not record an unused x86 assembler")
    else:
        if "--disable-x86asm" not in target_flags:
            raise MediaVerificationError("Unix x86_64 FFmpeg must disable x86asm")
        if host.startswith("darwin-arm64") and "-arch x86_64" not in config.get("strict-flags", ""):
            raise MediaVerificationError("macOS ARM FFmpeg compiler flags do not select x86_64")
    if linux_arm:
        launcher = config.get("runtime-launcher", "")
        launcher_args = config.get("runtime-launcher-args", "").split(";")
        if (not launcher or pathlib.Path(launcher).name != "qemu-x86_64" or
                launcher_args != ["-L", "/usr/x86_64-linux-gnu"] or
                "--enable-cross-compile" not in target_flags or
                "--cross-prefix=x86_64-linux-gnu-" not in target_flags or
                config.get("cross-compiler", "") == "" or
                config.get("sysroot") != "/usr/x86_64-linux-gnu"):
            raise MediaVerificationError("Linux ARM FFmpeg lacks the explicit x86_64 QEMU launcher, compiler or sysroot")
    elif config.get("runtime-launcher") or config.get("runtime-launcher-args"):
        raise MediaVerificationError("unexpected media runtime launcher for this host")
    return target_flags


def media_runtime_command(config, executable, *arguments):
    launcher = config.get("runtime-launcher", "")
    launcher_args = config.get("runtime-launcher-args", "").split(";") if launcher else []
    if launcher and not pathlib.Path(launcher).is_file():
        raise MediaVerificationError(f"recorded media runtime launcher is missing: {launcher}")
    return ([launcher] + launcher_args if launcher else []) + [str(executable), *arguments]


def media_runtime_environment(prefix, environ=None):
    runtime_environment = os.environ.copy() if environ is None else dict(environ)
    if os.name == "nt":
        variable = "PATH"
        runtime_directory = pathlib.Path(prefix) / "bin"
    elif sys.platform == "darwin":
        variable = "DYLD_LIBRARY_PATH"
        runtime_directory = pathlib.Path(prefix) / "lib"
    else:
        variable = "LD_LIBRARY_PATH"
        runtime_directory = pathlib.Path(prefix) / "lib"
    existing_path = runtime_environment.get(variable, "")
    runtime_environment[variable] = str(runtime_directory) + (
        os.pathsep + existing_path if existing_path else "")
    return runtime_environment


def validate_runtime_configuration(version_output, required_options):
    configuration = re.search(r"(?m)^configuration:\s*(.*)$", version_output)
    if not configuration:
        raise MediaVerificationError("FFmpeg runtime does not report configure options")
    try:
        runtime_options = shlex.split(configuration.group(1))
    except ValueError as error:
        raise MediaVerificationError("FFmpeg runtime configure options are malformed") from error
    for option in required_options:
        if option not in runtime_options:
            raise MediaVerificationError(f"FFmpeg runtime is missing required configure option {option}")


def validate_runtime_decoder(output, name):
    row = re.compile(rf"(?m)^\s*V[.A-Z]{{5}}\s+{re.escape(name)}(?:\s|$)")
    if not row.search(output):
        raise MediaVerificationError(f"FFmpeg runtime is missing required video decoder {name}")


def shell_single_quote(value):
    return "'" + str(value).replace("'", "'\\''") + "'"


def current_encoder_identity(encoder_path):
    encoder = pathlib.Path(encoder_path)
    if not encoder.is_absolute():
        encoder = (PROJECT_ROOT / encoder).resolve()
    if not encoder.is_file():
        raise MediaVerificationError(f"pinned media encoder is missing: {encoder}")
    media_tools_root = encoder.parent.parent
    ffmpeg_candidates = (
        media_tools_root / "encoder" / "ffmpeg",
        media_tools_root / "pins" / "psxavenc" / "ffmpeg",
        media_tools_root / "pins" / "ffmpeg",
    )
    ffmpeg_root = next((candidate for candidate in ffmpeg_candidates
                        if (candidate / "configuration.identity").is_file()), ffmpeg_candidates[0])
    prefix = ffmpeg_root / "install"
    config_identity_path = ffmpeg_root / "configuration.identity"
    source_config = ffmpeg_root / "source" / "ffmpeg-8.0.3" / "config.h"
    executable_suffix = ".exe" if os.name == "nt" else ""
    ffmpeg_executable = prefix / "bin" / f"ffmpeg{executable_suffix}"
    ffprobe_executable = prefix / "bin" / f"ffprobe{executable_suffix}"
    for required in (config_identity_path, source_config, ffmpeg_executable, ffprobe_executable):
        if not required.is_file():
            raise MediaVerificationError(f"pinned FFmpeg closure is incomplete: {required}")
    config = identity_lines(config_identity_path)
    pins = history_pin_rows()
    ffmpeg_pin = pins["ffmpeg-fixture-8.0.3"]
    if (config.get("archive") != ffmpeg_pin[3] or config.get("source-tag") != "n8.0.3" or
            config.get("source-commit") != "8ae0b34901ba60a802f183ee75a250a9fc3e09a5"):
        raise MediaVerificationError("FFmpeg configuration identity does not match the public 8.0.3 pin")
    actual_options = config.get("configure-options", "").split(";")
    if actual_options != list(EXPECTED_LGPL_OPTIONS):
        raise MediaVerificationError("FFmpeg configuration options differ from the required LGPL-only closure")
    config_header = source_config.read_text(encoding="utf-8")
    for macro in ("#define CONFIG_GPL 0", "#define CONFIG_NONFREE 0", "#define CONFIG_VERSION3 0",
                  "#define CONFIG_RUNTIME_CPUDETECT 1"):
        if macro not in config_header:
            raise MediaVerificationError(f"FFmpeg configuration is missing required license macro {macro}")
    validate_x86_media_configuration(config, config_header)
    runtime_environment = media_runtime_environment(prefix)
    version_output, _ = run_capture(media_runtime_command(config, ffmpeg_executable, "-version"),
                                    env=runtime_environment, timeout=30)
    if not version_output.startswith("ffmpeg version 8.0.3"):
        raise MediaVerificationError("pinned FFmpeg runtime is not version 8.0.3")
    probe_output, _ = run_capture(media_runtime_command(config, ffprobe_executable, "-version"),
                                  env=runtime_environment, timeout=30)
    if not probe_output.startswith("ffprobe version 8.0.3"):
        raise MediaVerificationError("pinned ffprobe runtime is not version 8.0.3")
    libraries = {}
    for library in ("libavformat", "libavcodec", "libavutil", "libswresample", "libswscale"):
        found = re.findall(rf"\b{library}\s+([0-9. ]+)", version_output)
        if len(found) != 1:
            raise MediaVerificationError(f"FFmpeg runtime does not identify exactly one {library} version")
        libraries[library] = "".join(found[0].split())
    expected_libraries = {
        "libavformat": "62.3.103", "libavcodec": "62.11.103",
        "libavutil": "60.8.103", "libswresample": "6.1.103", "libswscale": "9.1.103",
    }
    if libraries != expected_libraries:
        raise MediaVerificationError("FFmpeg library versions differ from the official 8.0.3 release")
    validate_runtime_configuration(version_output, EXPECTED_LGPL_OPTIONS)
    decoder_output, _ = run_capture(media_runtime_command(config, ffmpeg_executable, "-decoders"),
                                    env=runtime_environment, timeout=30)
    validate_runtime_decoder(decoder_output, "bmp")
    psxavenc_pin = pins["psxavenc"]
    config_sha = sha256_bytes(config_identity_path.read_bytes())
    encoder_sha = sha256_bytes(encoder.read_bytes())
    encoder_target = encoder.parent / "psxavenc-x86_64"
    if config.get("runtime-launcher"):
        if not encoder_target.is_file():
            raise MediaVerificationError(f"x86_64 psxavenc target binary is missing: {encoder_target}")
        expected_wrapper = (
            "#!/bin/sh\nexec " + shell_single_quote(config["runtime-launcher"]) + " -L " +
            shell_single_quote(config["sysroot"]) + " " + shell_single_quote(encoder_target) + " \"$@\"\n"
        )
        try:
            wrapper_text = encoder.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as error:
            raise MediaVerificationError(f"Linux ARM psxavenc QEMU wrapper is invalid: {error}") from error
        if wrapper_text != expected_wrapper:
            raise MediaVerificationError("Linux ARM psxavenc wrapper does not use the recorded QEMU launcher and sysroot")
    identity = {
        "psxavenc_commit": psxavenc_pin[1],
        "psxavenc_archive_sha256": psxavenc_pin[3],
        "psxavenc_executable_sha256": encoder_sha,
        "psxavenc_target_executable_sha256": (
            sha256_bytes(encoder_target.read_bytes()) if config.get("runtime-launcher") and encoder_target.is_file()
            else encoder_sha
        ),
        "ffmpeg_version": "8.0.3",
        "ffmpeg_archive_sha256": ffmpeg_pin[3],
        "ffmpeg_config_identity_sha256": config_sha,
        "ffmpeg_configuration": config,
        "ffmpeg_libraries": libraries,
    }
    identity["fingerprint"] = sha256_bytes(
        json.dumps(identity, sort_keys=True, separators=(",", ":")).encode("utf-8")
    )
    identity["_encoder_path"] = str(encoder)
    identity["_ffmpeg_prefix"] = str(prefix)
    identity["_runtime_command_prefix"] = (
        [config["runtime-launcher"]] + config.get("runtime-launcher-args", "").split(";")
        if config.get("runtime-launcher") else []
    )
    return identity


def check_encoder(encoder_path):
    identity = current_encoder_identity(encoder_path)
    try:
        result = subprocess.run([identity["_encoder_path"], "-h"], cwd=PROJECT_ROOT,
                                check=False, capture_output=True, text=True,
                                encoding="utf-8", errors="replace", timeout=30)
    except (OSError, subprocess.TimeoutExpired) as error:
        raise MediaVerificationError(f"psxavenc help probe could not complete: {error}") from error
    output = result.stdout + result.stderr
    if result.returncode != 1 or not output.startswith("Usage:"):
        raise MediaVerificationError("pinned psxavenc help probe did not return its usage text")
    print(json.dumps({
        "encoder_fingerprint": identity["fingerprint"],
        "ffmpeg_version": identity["ffmpeg_version"],
        "psxavenc_help_exit_status": result.returncode,
        "runtime_launcher": identity["ffmpeg_configuration"].get("runtime-launcher", ""),
    }, sort_keys=True))


def baseline_fingerprint(baseline_path, history_root):
    baseline_bytes = pathlib.Path(baseline_path).read_bytes()
    history_text = (pathlib.Path(history_root) / "hashes.txt").read_bytes()
    identity_bytes = (pathlib.Path(history_root) / "artifact.identity.json").read_bytes()
    return sha256_bytes(b"\n".join((baseline_bytes, history_text, identity_bytes)))


def verify_historical_import(baseline_path, work_root):
    work_root = pathlib.Path(work_root).resolve()
    history_root = work_root / "historical"
    try:
        recorded_identity = json.loads((history_root / "artifact.identity.json").read_text(encoding="utf-8"))
        recorded_text = (history_root / "hashes.txt").read_text(encoding="ascii")
    except (OSError, json.JSONDecodeError, UnicodeDecodeError) as error:
        raise MediaVerificationError(f"historical import evidence is missing or invalid: {error}") from error
    live_identity, live_text = collect_historical_identity(download_archive=True, work_root=work_root)
    if recorded_identity != live_identity or recorded_text != live_text:
        raise MediaVerificationError("historical import evidence no longer matches the verified GitHub artifact")
    if sha256_bytes(recorded_text.encode("ascii")) != recorded_identity.get("raw_hashes_sha256"):
        raise MediaVerificationError("historical text artifact digest differs from its recorded identity")
    baseline_bytes = pathlib.Path(baseline_path).read_bytes()
    baseline_headers_out, baseline_rows = parse_baseline_text(baseline_bytes.decode("ascii"))
    expected_payload = render_baseline(recorded_identity, recorded_text)
    if baseline_bytes != expected_payload:
        raise MediaVerificationError("historical expected baseline was edited after import")
    recorded_rows = historical_rows(recorded_text)
    if baseline_rows != {path: recorded_rows[path] for path in HISTORICAL_FIXTURE_PATHS}:
        raise MediaVerificationError("historical expected rows differ from the imported text artifact")
    if baseline_headers_out["raw_hashes_sha256"] != recorded_identity["raw_hashes_sha256"]:
        raise MediaVerificationError("baseline provenance does not identify the imported hashes text")
    return recorded_identity, baseline_rows


def compare_payload_maps(expected_hashes, a_payloads, b_payloads):
    expected_names = set(expected_hashes)
    if set(a_payloads) != expected_names:
        raise MediaVerificationError("A fixture row set differs from the frozen historical manifest")
    if set(b_payloads) != expected_names:
        raise MediaVerificationError("B fixture row set differs from the frozen historical manifest")
    a_digests = {}
    b_digests = {}
    byte_mismatches = []
    digest_mismatches = []
    for name in sorted(expected_names):
        safe_relative_path(name)
        a_digest = sha256_bytes(a_payloads[name])
        b_digest = sha256_bytes(b_payloads[name])
        if a_payloads[name] != b_payloads[name]:
            byte_mismatches.append(
                f"{name}: expected={expected_hashes[name]} A={a_digest} B={b_digest}"
            )
        elif a_digest != expected_hashes[name] or b_digest != expected_hashes[name]:
            digest_mismatches.append(
                f"{name}: expected={expected_hashes[name]} A={a_digest} B={b_digest}"
            )
        a_digests[name] = a_digest
        b_digests[name] = b_digest
    if byte_mismatches:
        raise MediaVerificationError("A/B fixture bytes differ: " + "; ".join(byte_mismatches))
    if digest_mismatches:
        raise MediaVerificationError(
            "A fixture digest differs from historical baseline: " + "; ".join(digest_mismatches)
        )
    return a_digests, b_digests


def validate_receipt_claims(receipt, source, baseline, encoder, expected_hashes, a_payloads, b_payloads):
    for field, expected, description in (
            ("source_fingerprint", source, "source"),
            ("baseline_fingerprint", baseline, "baseline"),
            ("encoder_fingerprint", encoder, "encoder")):
        if receipt.get(field) != expected:
            raise MediaVerificationError(f"receipt {description} fingerprint changed")
    actual_a, actual_b = compare_payload_maps(expected_hashes, a_payloads, b_payloads)
    if receipt.get("a_digests") != actual_a or receipt.get("b_digests") != actual_b:
        raise MediaVerificationError("receipt file digests differ from the current A/B fixture trees")
    if receipt.get("a_equals_b") is not True or receipt.get("a_equals_baseline") is not True or receipt.get("b_equals_baseline") is not True:
        raise MediaVerificationError("receipt parity predicates are not all true")


def read_fixture_payloads(fixture_root, names):
    fixture_root = pathlib.Path(fixture_root)
    result = {}
    for name in names:
        relative = safe_relative_path(name)
        path = fixture_root.joinpath(*relative.parts)
        if not path.is_file():
            raise MediaVerificationError(f"fixture file is missing: {fixture_root.name}/{name}")
        result[name] = path.read_bytes()
    return result


def discover_fixture_paths(fixture_root):
    fixture_root = pathlib.Path(fixture_root)
    paths = set()
    for path in fixture_root.rglob("*"):
        if path.is_file():
            paths.add(path.relative_to(fixture_root).as_posix())
    return paths


def verify_media_output(media_root, generator_script):
    expected_files = {"cdda.wav", "movie.str", "xa.xa", "media.sha256"}
    actual_files = {path.name for path in pathlib.Path(media_root).iterdir() if path.is_file()}
    if actual_files != expected_files:
        raise MediaVerificationError(f"generated media output inventory differs: {sorted(actual_files)}")
    output, _ = run_capture([sys.executable, str(generator_script), "--check-media", str(media_root)], timeout=60)
    coverage_match = re.search(r"disc media coverage: XA=(\d+), CD-DA=(\d+), STR=(\d+) frames", output)
    if not coverage_match or coverage_match.groups() != ("7056", "4704", "1"):
        raise MediaVerificationError("generated media source coverage does not match the authored source counts")
    return {"xa_frames": int(coverage_match.group(1)), "cdda_frames": int(coverage_match.group(2)),
            "str_frames": int(coverage_match.group(3))}


def verify_generated_media(media_root, generator_script, baseline_path):
    media_root = pathlib.Path(media_root)
    baseline_path = pathlib.Path(baseline_path)
    try:
        baseline_text = baseline_path.read_text(encoding="ascii")
    except (OSError, UnicodeDecodeError) as error:
        raise MediaVerificationError(f"frozen media baseline could not be read: {error}") from error
    _, expected_hashes = parse_baseline_text(baseline_text)
    coverage = verify_media_output(media_root, generator_script)
    expected_media = {path: digest for path, digest in expected_hashes.items() if path.startswith("media/")}
    if set(expected_media) != {"media/cdda.wav", "media/media.sha256", "media/movie.str", "media/xa.xa"}:
        raise MediaVerificationError("frozen baseline media inventory is incomplete")
    actual_hashes = compare_generated_media_files(media_root, expected_media)
    return {"coverage": coverage, "media_hashes": actual_hashes}


def compare_generated_media_files(media_root, expected_media):
    media_root = pathlib.Path(media_root)
    actual_hashes = {}
    for relative, expected in sorted(expected_media.items()):
        path = media_root / pathlib.PurePosixPath(relative).name
        if not path.is_file():
            raise MediaVerificationError(f"generated media file is missing: {relative}")
        actual = sha256_bytes(path.read_bytes())
        if actual != expected:
            detail = ""
            if relative == "media/media.sha256":
                names = ("media/cdda.wav", "media/movie.str", "media/xa.xa")
                expected_rows = [
                    f"{expected_media[name]}  {pathlib.PurePosixPath(name).name}"
                    for name in names
                ]
                expected_manifest = ("\n".join(expected_rows) + "\n").encode("ascii")
                line_feed = bytes((10,))
                carriage_return = bytes((13,))
                expected_manifest_shape = (
                    f"bytes={len(expected_manifest)},lf={expected_manifest.count(line_feed)},"
                    f"cr={expected_manifest.count(carriage_return)},final_lf={expected_manifest.endswith(line_feed)}"
                )
                try:
                    actual_manifest = path.read_bytes()
                    actual_rows = actual_manifest.decode("ascii").splitlines()
                    actual_manifest_shape = (
                        f"bytes={len(actual_manifest)},lf={actual_manifest.count(line_feed)},"
                        f"cr={actual_manifest.count(carriage_return)},final_lf={actual_manifest.endswith(line_feed)}"
                    )
                except (OSError, UnicodeDecodeError):
                    actual_rows = ["<unreadable>"]
                    actual_manifest_shape = "<unreadable>"
                detail = (
                    f"; expected media rows={expected_rows!r}, actual media rows={actual_rows!r}; "
                    f"expected manifest={expected_manifest_shape}, actual manifest={actual_manifest_shape}"
                )
            raise MediaVerificationError(
                f"generated media digest differs from frozen baseline: {relative}: "
                f"expected={expected}, actual={actual}{detail}"
            )
        actual_hashes[relative] = actual
    return actual_hashes


def build_fixture_tree(letter, media_root, work_root):
    native_root = pathlib.Path(work_root) / letter / "native"
    native_root.mkdir(parents=True, exist_ok=False)
    env = os.environ.copy()
    env["SCHWAYSTATION_DISC_MEDIA_DIR"] = str(pathlib.Path(media_root).resolve())
    configure_command = [
        "cmake", "-S", str(PROJECT_ROOT), "-B", str(native_root), "-G", "Ninja",
        "-DCMAKE_BUILD_TYPE=Release", "-DCMAKE_COMPILE_WARNING_AS_ERROR=ON",
        "-DSCHWAYSTATION_CHD=ON", "-DSCHWAYSTATION_BUILD_CHD_TOOL=ON",
    ]
    if sys.platform == "darwin":
        configure_command.append("-DCMAKE_OSX_DEPLOYMENT_TARGET=10.13")
    configure = run_logged(configure_command, pathlib.Path(work_root) / letter / "configure.log",
                           cwd=PROJECT_ROOT, env=env)
    targets = ["schwaystation-fixtures", "schwaystation-disc-fixtures", "schwaystation-pbp-fixtures",
               "schwaystation-legacy-disc-fixtures", "schwaystation-chd-fixtures",
               "schwaystation-playable-fixture"]
    build = run_logged(["cmake", "--build", str(native_root), "--target", *targets, "--parallel", "2"],
                       pathlib.Path(work_root) / letter / "build.log", cwd=PROJECT_ROOT, env=env)
    fixture_root = native_root / "fixtures"
    expected_paths = set(HISTORICAL_FIXTURE_PATHS)
    actual_paths = discover_fixture_paths(fixture_root)
    extra_paths = actual_paths - expected_paths
    missing_paths = expected_paths - actual_paths
    allowed_new = set(NEW_PLAYABLE_FIXTURE_PATHS)
    if missing_paths or extra_paths != allowed_new:
        raise MediaVerificationError(
            f"{letter} fixture tree inventory differs: missing={sorted(missing_paths)}, "
            f"unexpected={sorted(extra_paths - allowed_new)}, new_playable={sorted(extra_paths & allowed_new)}"
        )
    return fixture_root, {"configure": configure, "build": build}, extra_paths


def reproduce_media(encoder_path, baseline_path, work_root, receipt_path):
    work_root = pathlib.Path(work_root).resolve()
    receipt_path = pathlib.Path(receipt_path).resolve()
    expected_root = (PROJECT_ROOT / "build" / "phase18-media-parity").resolve()
    if work_root != expected_root:
        raise MediaVerificationError("media reproduction work root must be build/phase18-media-parity")
    if pathlib.Path(receipt_path).resolve() != (work_root / "parity.json").resolve():
        raise MediaVerificationError("parity receipt must be build/phase18-media-parity/parity.json")
    if (work_root / "A").exists() or (work_root / "B").exists() or pathlib.Path(receipt_path).exists():
        raise MediaVerificationError("A/B parity output already exists; refusing to replace task evidence")
    history_identity, expected_hashes = verify_historical_import(baseline_path, work_root)
    encoder_identity = current_encoder_identity(encoder_path)
    generator_script = PROJECT_ROOT / "tools" / "gen_disc.py"
    run_commands = []
    media_coverage = {}
    fixture_roots = {}
    build_commands = {}
    extras = {}
    for letter in ("A", "B"):
        letter_root = work_root / letter
        letter_root.mkdir(parents=True, exist_ok=False)
        media_root = letter_root / "media"
        media_root.mkdir(parents=True, exist_ok=False)
        command = [sys.executable, str(generator_script), "--output-dir", str(media_root),
                   "--encoder", encoder_identity["_encoder_path"]]
        env = os.environ.copy()
        env["PATH"] = str(pathlib.Path(encoder_identity["_encoder_path"]).parent) + os.pathsep + env.get("PATH", "")
        prefix_bin = str(pathlib.Path(encoder_identity["_ffmpeg_prefix"]) / "bin")
        env["PATH"] = prefix_bin + os.pathsep + env["PATH"]
        if sys.platform == "darwin":
            env["DYLD_LIBRARY_PATH"] = str(pathlib.Path(encoder_identity["_ffmpeg_prefix"]) / "lib")
        if sys.platform.startswith("linux"):
            env["LD_LIBRARY_PATH"] = str(pathlib.Path(encoder_identity["_ffmpeg_prefix"]) / "lib")
        output, _ = run_capture(command, env=env, timeout=120)
        coverage_match = re.search(r"disc media coverage: XA=(\d+), CD-DA=(\d+), STR=(\d+) frames", output)
        if not coverage_match or coverage_match.groups() != ("7056", "4704", "1"):
            raise MediaVerificationError(f"{letter} media generation reported incomplete authored source coverage")
        media_coverage[letter] = verify_media_output(media_root, generator_script)
        run_commands.append({"argv": [str(part) for part in command], "exit_status": 0,
                             "coverage": media_coverage[letter]})
        fixture_roots[letter], build_commands[letter], extras[letter] = build_fixture_tree(
            letter, media_root, work_root)

    if extras["A"] != set(NEW_PLAYABLE_FIXTURE_PATHS):
        raise MediaVerificationError("A fixture tree does not include the full deterministic playable guest/disc output")
    if extras["B"] != set(NEW_PLAYABLE_FIXTURE_PATHS):
        raise MediaVerificationError("B fixture tree does not include the full deterministic playable guest/disc output")
    for name in ("media/cdda.wav", "media/movie.str", "media/xa.xa", "media/media.sha256"):
        a_path = fixture_roots["A"].joinpath(*safe_relative_path(name).parts)
        b_path = fixture_roots["B"].joinpath(*safe_relative_path(name).parts)
        if os.path.samefile(a_path, b_path):
            raise MediaVerificationError(f"A/B fixture trees share a hard-linked generated media file: {name}")
    a_payloads = read_fixture_payloads(fixture_roots["A"], expected_hashes)
    b_payloads = read_fixture_payloads(fixture_roots["B"], expected_hashes)
    a_digests, b_digests = compare_payload_maps(expected_hashes, a_payloads, b_payloads)
    extra_payloads = {}
    extra_digests = {}
    for letter in ("A", "B"):
        extra_payloads[letter] = read_fixture_payloads(fixture_roots[letter], extras[letter])
        extra_digests[letter] = {name: sha256_bytes(value) for name, value in extra_payloads[letter].items()}
    if extra_payloads["A"] != extra_payloads["B"]:
        raise MediaVerificationError("new playable guest/disc bytes differ between the independent fixture builds")
    baseline_sha = baseline_fingerprint(baseline_path, work_root / "historical")
    source = source_fingerprint()
    receipt = {
        "schema": "schwaystation-media-parity-v1",
        "status": "passed",
        "historical_identity": history_identity,
        "historical_baseline_sha256": baseline_sha,
        "baseline_fingerprint": baseline_sha,
        "source_fingerprint": source["sha256"],
        "source_files": source["files"],
        "encoder_fingerprint": encoder_identity["fingerprint"],
        "encoder": {key: value for key, value in encoder_identity.items() if not key.startswith("_")},
        "expected_fixture_count": len(expected_hashes),
        "a_digests": a_digests,
        "b_digests": b_digests,
        "a_equals_b": True,
        "a_equals_baseline": True,
        "b_equals_baseline": True,
        "media_coverage": media_coverage,
        "new_playable_fixtures": {"paths": sorted(extras["A"]), "a_digests": extra_digests["A"],
                                   "b_digests": extra_digests["B"], "historical_baseline_match": False},
        "generation_commands": run_commands,
        "fixture_build_commands": build_commands,
        "native_fixture_roots": {letter: fixture_roots[letter].relative_to(PROJECT_ROOT).as_posix()
                                  for letter in ("A", "B")},
    }
    receipt_payload = (json.dumps(receipt, sort_keys=True, indent=2) + "\n").encode("utf-8")
    immutable_write(receipt_path, receipt_payload)
    print(json.dumps({"receipt": pathlib.Path(receipt_path).relative_to(PROJECT_ROOT).as_posix(),
                      "fixture_count": len(a_digests), "a_equals_b": True,
                      "a_equals_baseline": True, "b_equals_baseline": True,
                      "playable_guest_a_b_equal": True}, sort_keys=True))


def verify_media_receipt(encoder_path, baseline_path, work_root, receipt_path):
    work_root = pathlib.Path(work_root).resolve()
    receipt_path = pathlib.Path(receipt_path).resolve()
    if pathlib.Path(receipt_path).resolve() != (work_root / "parity.json").resolve():
        raise MediaVerificationError("parity receipt must be build/phase18-media-parity/parity.json")
    history_identity, expected_hashes = verify_historical_import(baseline_path, work_root)
    try:
        receipt = json.loads(pathlib.Path(receipt_path).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise MediaVerificationError(f"parity receipt is missing or malformed: {error}") from error
    if receipt.get("schema") != "schwaystation-media-parity-v1":
        raise MediaVerificationError("parity receipt schema is invalid")
    if receipt.get("historical_identity") != history_identity:
        raise MediaVerificationError("receipt historical provenance differs from the verified import")
    current_source = source_fingerprint()["sha256"]
    current_baseline = baseline_fingerprint(baseline_path, work_root / "historical")
    current_encoder = current_encoder_identity(encoder_path)
    if receipt.get("historical_baseline_sha256") != current_baseline:
        raise MediaVerificationError("receipt historical baseline fingerprint changed")
    if receipt.get("source_files") != source_fingerprint()["files"]:
        raise MediaVerificationError("receipt source file fingerprints changed")
    a_root = work_root / "A" / "native" / "fixtures"
    b_root = work_root / "B" / "native" / "fixtures"
    allow_extra = set(NEW_PLAYABLE_FIXTURE_PATHS)
    for letter, fixture_root in (("A", a_root), ("B", b_root)):
        actual_paths = discover_fixture_paths(fixture_root)
        if actual_paths != set(expected_hashes) | allow_extra:
            raise MediaVerificationError(f"{letter} fixture tree inventory changed after receipt creation")
    a_payloads = read_fixture_payloads(a_root, expected_hashes)
    b_payloads = read_fixture_payloads(b_root, expected_hashes)
    validate_receipt_claims(receipt, current_source, current_baseline,
                            current_encoder["fingerprint"], expected_hashes, a_payloads, b_payloads)
    a_playable = read_fixture_payloads(a_root, allow_extra)
    b_playable = read_fixture_payloads(b_root, allow_extra)
    if a_playable != b_playable:
        raise MediaVerificationError("new playable guest/disc bytes differ between the independent fixture builds")
    playable_digests = {
        letter: {name: sha256_bytes(payload) for name, payload in values.items()}
        for letter, values in (("A", a_playable), ("B", b_playable))
    }
    playable_receipt = receipt.get("new_playable_fixtures", {})
    if (playable_receipt.get("paths") != sorted(allow_extra) or
            playable_receipt.get("a_digests") != playable_digests["A"] or
            playable_receipt.get("b_digests") != playable_digests["B"] or
            playable_receipt.get("historical_baseline_match") is not False):
        raise MediaVerificationError("receipt new playable guest/disc fingerprints changed")
    for letter in ("A", "B"):
        coverage = verify_media_output(work_root / letter / "media", generator_path)
        if receipt.get("media_coverage", {}).get(letter) != coverage:
            raise MediaVerificationError(f"receipt {letter} media coverage changed")
    print(json.dumps({"receipt": pathlib.Path(receipt_path).relative_to(PROJECT_ROOT).as_posix(),
                      "historical_import": "verified", "source_fingerprint": current_source,
                      "baseline_fingerprint": current_baseline,
                      "encoder_fingerprint": current_encoder["fingerprint"],
                      "fixture_count": len(a_payloads), "a_equals_b": True,
                      "a_equals_baseline": True, "b_equals_baseline": True}, sort_keys=True))

XA_SECTOR_BYTES = 2336
XA_DATA_END = 2312
XA_EDC_OFFSET = 2332


def make_sector(index, eof):
    sector = bytearray(XA_SECTOR_BYTES)
    submode = 0x64 | (0x80 if eof else 0)
    sector[:8] = bytes((7, 3, submode, 0xF5, 7, 3, submode, 0xF5))
    for offset in range(8, XA_DATA_END):
        sector[offset] = (offset * 73 + offset // 11 + index * 29 + 19) & 0xFF
    sector[XA_DATA_END:XA_EDC_OFFSET] = bytes(
        (0x31 + index * 17 + byte * 13) & 0xFF for byte in range(20)
    )
    sector[XA_EDC_OFFSET:XA_SECTOR_BYTES] = bytes((0xD0 + index * 5 + byte for byte in range(4)))
    return sector


def expected_normalized(source):
    expected = bytearray(source)
    for offset in range(0, len(expected), XA_SECTOR_BYTES):
        expected[offset + 3] = 1
        expected[offset + 7] = 1
        expected[offset + XA_DATA_END:offset + XA_EDC_OFFSET] = bytes(20)
        checksum = edc_reference.edc(expected[offset:offset + XA_EDC_OFFSET])
        expected[offset + XA_EDC_OFFSET:offset + XA_SECTOR_BYTES] = checksum.to_bytes(4, "little")
    return bytes(expected)


class MediaNormalizationTests(unittest.TestCase):
    def test_github_api_retries_transient_server_errors(self):
        failure = subprocess.CompletedProcess(["gh", "api"], 1, "", "gh: Server Error (HTTP 502)")
        success = subprocess.CompletedProcess(["gh", "api"], 0, '{"ok":true}', "")
        with mock.patch("subprocess.run", side_effect=(failure, success)) as run, \
                mock.patch("time.sleep") as sleep:
            output, _ = run_capture(["gh", "api", "repos/szTheory/schwaystation/actions/runs/1"], timeout=10)
        self.assertEqual(json.loads(output), {"ok": True})
        self.assertEqual(run.call_count, 2)
        sleep.assert_called_once_with(0.5)

    def test_github_api_does_not_retry_nontransient_or_non_api_failures(self):
        for command, error_text in (
            (["gh", "api", "repos/szTheory/schwaystation/actions/runs/1"], "HTTP 401"),
            (["python3", "probe"], "HTTP 502"),
        ):
            with self.subTest(command=command), \
                    mock.patch("subprocess.run", return_value=subprocess.CompletedProcess(
                        command, 1, "", error_text)) as run, mock.patch("time.sleep") as sleep:
                with self.assertRaises(MediaVerificationError):
                    run_capture(command, timeout=10)
                run.assert_called_once()
                sleep.assert_not_called()

    def test_failed_command_reports_the_fault_line_not_only_the_tail(self):
        with tempfile.TemporaryDirectory() as directory:
            log_path = pathlib.Path(directory) / "configure.log"
            command = ["sh", "-c",
                       "echo 'CMake Error at cmake/Psxavenc.cmake:51 (file):'; "
                       "echo '  file DOWNLOAD error: 503 Service Unavailable'; "
                       "echo 'tests/fixtures/tests.cmake:685 (include)'; "
                       "echo '-- Configuring incomplete, errors occurred!'; exit 3"]
            with self.assertRaises(MediaVerificationError) as raised:
                run_logged(command, log_path)
        message = str(raised.exception)
        self.assertIn("command failed (3)", message)
        self.assertIn("file DOWNLOAD error: 503", message)
        self.assertNotIn("Configuring incomplete", message)

    def test_runtime_configuration_accepts_shell_quoted_component_lists(self):
        configuration = (
            "ffmpeg version 8.0.3\nconfiguration: --disable-everything "
            "--enable-demuxer='image2,matroska,wav' --extra-cflags='-arch x86_64'\n"
        )
        validate_runtime_configuration(configuration, (
            "--disable-everything", "--enable-demuxer=image2,matroska,wav",
        ))
        with self.assertRaisesRegex(MediaVerificationError, "missing required configure option --enable-decoder=ffv1"):
            validate_runtime_configuration(configuration, ("--enable-decoder=ffv1",))

    def test_runtime_decoder_check_requires_the_named_video_decoder(self):
        validate_runtime_decoder(" V..... bmp BMP decoder\n", "bmp")
        with self.assertRaisesRegex(MediaVerificationError, "missing required video decoder bmp"):
            validate_runtime_decoder(" V..... ppm PPM decoder\n", "bmp")

    def test_runtime_environment_adds_the_pinned_ffmpeg_path(self):
        with tempfile.TemporaryDirectory(prefix="runtime-env-") as temporary:
            prefix = pathlib.Path(temporary)
            if os.name == "nt":
                variable = "PATH"
                runtime_directory = prefix / "bin"
            elif sys.platform == "darwin":
                variable = "DYLD_LIBRARY_PATH"
                runtime_directory = prefix / "lib"
            else:
                variable = "LD_LIBRARY_PATH"
                runtime_directory = prefix / "lib"
            original = {variable: "existing", "SCHWAYSTATION_TEST_ENV": "preserved"}
            result = media_runtime_environment(prefix, original)
            self.assertEqual(result[variable], str(runtime_directory) + os.pathsep + "existing")
            self.assertEqual(result["SCHWAYSTATION_TEST_ENV"], "preserved")

    def normalize(self, source):
        scratch = DEFAULT_WORK_ROOT / "scratch"
        scratch.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="normalize-", dir=scratch) as temporary:
            path = pathlib.Path(temporary) / "xa.xa"
            path.write_bytes(source)
            generator.normalize_generated_xa_coding(path)
            return path.read_bytes()

    def assert_rejected_without_write(self, source):
        scratch = DEFAULT_WORK_ROOT / "scratch"
        scratch.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="reject-", dir=scratch) as temporary:
            path = pathlib.Path(temporary) / "xa.xa"
            path.write_bytes(source)
            with self.assertRaises(ValueError):
                generator.normalize_generated_xa_coding(path)
            self.assertEqual(path.read_bytes(), source)

    def synthetic_baseline(self):
        identity = {
            "run": HISTORICAL_RUN,
            "head": HISTORICAL_HEAD,
            "attempt": 1,
            "openbios_job": HISTORICAL_OPENBIOS_JOB,
            "linux_x64_job": HISTORICAL_LINUX_JOB,
            "artifact": HISTORICAL_ARTIFACT,
            "artifact_id": HISTORICAL_ARTIFACT_ID,
            "artifact_sha256": HISTORICAL_ARTIFACT_SHA256,
            "raw_hashes_sha256": "0" * 64,
            "runner_image": "ubuntu-26.04",
            "runner_image_version": "20261122.9.1",
            "runner_os": "Ubuntu 26.04.1 LTS",
            "psxavenc_commit": "bdc24e897ed09d2fd3d64cdbadc625b0673c76db",
            "ffmpeg_version": "8.0.3",
            "encoder_fingerprint": "0" * 64,
        }
        rows = "\n".join(f"fixture {path} sha256 {'0' * 64}" for path in HISTORICAL_FIXTURE_PATHS)
        return render_baseline(identity, rows).decode("ascii")

    def test_generated_media_hashes_match_frozen_rows(self):
        scratch = DEFAULT_WORK_ROOT / "scratch"
        scratch.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="media-hashes-", dir=scratch) as temporary:
            root = pathlib.Path(temporary)
            payloads = {
                "media/cdda.wav": b"cdda",
                "media/media.sha256": b"manifest",
                "media/movie.str": b"movie",
                "media/xa.xa": b"xa",
            }
            for relative, payload in payloads.items():
                (root / pathlib.PurePosixPath(relative).name).write_bytes(payload)
            expected = {name: sha256_bytes(payload) for name, payload in payloads.items()}
            self.assertEqual(compare_generated_media_files(root, expected), expected)
            (root / "movie.str").write_bytes(b"changed")
            with self.assertRaisesRegex(MediaVerificationError, "frozen baseline: media/movie[.]str"):
                compare_generated_media_files(root, expected)

    def test_media_manifest_mismatch_reports_file_hash_rows(self):
        scratch = DEFAULT_WORK_ROOT / "scratch"
        scratch.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="media-manifest-", dir=scratch) as temporary:
            root = pathlib.Path(temporary)
            payloads = {
                "media/cdda.wav": b"cdda",
                "media/movie.str": b"movie",
                "media/xa.xa": b"xa",
            }
            for relative, payload in payloads.items():
                (root / pathlib.PurePosixPath(relative).name).write_bytes(payload)
            expected = {name: sha256_bytes(payload) for name, payload in payloads.items()}
            expected_rows = [
                f"{expected[name]}  {pathlib.PurePosixPath(name).name}"
                for name in ("media/cdda.wav", "media/movie.str", "media/xa.xa")
            ]
            actual_rows = expected_rows.copy()
            actual_rows[1] = f"{'0' * 64}  movie.str"
            manifest_payload = ("\n".join(actual_rows) + "\n").encode("ascii")
            (root / "media.sha256").write_bytes(manifest_payload)
            expected["media/media.sha256"] = sha256_bytes(
                ("\n".join(expected_rows) + "\n").encode("ascii"))
            with self.assertRaises(MediaVerificationError) as raised:
                compare_generated_media_files(root, expected)
            message = str(raised.exception)
            self.assertIn(f"expected media rows={expected_rows!r}", message)
            self.assertIn(f"actual media rows={actual_rows!r}", message)
            self.assertIn("expected manifest=bytes=223,lf=3,cr=0,final_lf=True", message)
            self.assertIn("actual manifest=bytes=223,lf=3,cr=0,final_lf=True", message)

            no_final_lf = "\n".join(expected_rows).encode("ascii")
            (root / "media.sha256").write_bytes(no_final_lf)
            with self.assertRaises(MediaVerificationError) as raised:
                compare_generated_media_files(root, expected)
            message = str(raised.exception)
            self.assertIn(f"actual media rows={expected_rows!r}", message)
            self.assertIn("expected manifest=bytes=223,lf=3,cr=0,final_lf=True", message)
            self.assertIn("actual manifest=bytes=222,lf=2,cr=0,final_lf=False", message)

    def test_normalization_canonicalizes_padding_edc_and_preserves_payload(self):
        source = bytes(make_sector(0, False) + make_sector(1, True))
        variant = bytearray(source)
        for offset in range(0, len(variant), XA_SECTOR_BYTES):
            variant[offset + XA_DATA_END:offset + XA_EDC_OFFSET] = bytes(
                (0xA7 + byte * 7 + offset // XA_SECTOR_BYTES) & 0xFF for byte in range(20)
            )
            variant[offset + XA_EDC_OFFSET:offset + XA_SECTOR_BYTES] = bytes(
                (0x28 + byte * 31 + offset // XA_SECTOR_BYTES) & 0xFF for byte in range(4)
            )

        expected = expected_normalized(source)
        normalized = self.normalize(source)
        self.assertEqual(normalized, expected)
        self.assertEqual(self.normalize(variant), expected)
        self.assertEqual(self.normalize(normalized), normalized)

        for offset in range(0, len(source), XA_SECTOR_BYTES):
            original_sector = source[offset:offset + XA_SECTOR_BYTES]
            normalized_sector = normalized[offset:offset + XA_SECTOR_BYTES]
            self.assertEqual(normalized_sector[:3], original_sector[:3])
            self.assertEqual(normalized_sector[4:7], original_sector[4:7])
            self.assertEqual(normalized_sector[8:XA_DATA_END], original_sector[8:XA_DATA_END])
            self.assertEqual(normalized_sector[3], 1)
            self.assertEqual(normalized_sector[7], 1)
            self.assertEqual(normalized_sector[XA_DATA_END:XA_EDC_OFFSET], bytes(20))
            expected_edc = edc_reference.edc(normalized_sector[:XA_EDC_OFFSET])
            self.assertEqual(
                normalized_sector[XA_EDC_OFFSET:XA_SECTOR_BYTES], expected_edc.to_bytes(4, "little")
            )
            self.assertEqual(normalized_sector[2] & 0x80, original_sector[2] & 0x80)
            self.assertEqual(normalized_sector[6] & 0x80, original_sector[6] & 0x80)

        original_edc = normalized[XA_EDC_OFFSET:XA_SECTOR_BYTES]
        subheader_change = bytearray(source)
        subheader_change[0] = subheader_change[4] = 6
        audio_change = bytearray(source)
        audio_change[8 + 101] ^= 0x40
        for changed in (subheader_change, audio_change):
            changed_output = self.normalize(changed)
            self.assertEqual(changed_output, expected_normalized(changed))
            self.assertNotEqual(changed_output[XA_EDC_OFFSET:XA_SECTOR_BYTES], original_edc)

    def test_rejects_malformed_and_later_mismatched_sectors_without_writing(self):
        self.assert_rejected_without_write(b"")
        self.assert_rejected_without_write(bytes(XA_SECTOR_BYTES - 1))
        later_mismatch = make_sector(0, False) + make_sector(1, True)
        later_mismatch[XA_SECTOR_BYTES + 7] ^= 1
        self.assert_rejected_without_write(bytes(later_mismatch))

    def test_parity_rejects_changed_a_b_bytes_and_baseline_digest(self):
        baseline_payload = b"historical fixture bytes"
        expected = {"media/cdda.wav": sha256_bytes(baseline_payload)}
        with self.assertRaisesRegex(MediaVerificationError, "A/B fixture bytes differ: media/cdda.wav"):
            compare_payload_maps(expected, {"media/cdda.wav": baseline_payload},
                                 {"media/cdda.wav": baseline_payload + b"changed"})
        changed_hash = {"media/cdda.wav": "0" * 64}
        with self.assertRaisesRegex(MediaVerificationError,
                                    "A fixture digest differs from historical baseline: media/cdda.wav"):
            compare_payload_maps(changed_hash, {"media/cdda.wav": baseline_payload},
                                 {"media/cdda.wav": baseline_payload})

    def test_baseline_rejects_missing_rows_and_provenance(self):
        baseline = self.synthetic_baseline()
        lines = baseline.splitlines()
        with self.assertRaisesRegex(MediaVerificationError, "historical fixture inventory mismatch"):
            parse_baseline_text("\n".join(lines[:-1]) + "\n")
        without_provenance = "\n".join(line for line in lines if not line.startswith("# ffmpeg_version="))
        with self.assertRaisesRegex(MediaVerificationError, "historical baseline provenance missing"):
            parse_baseline_text(without_provenance)

    def test_receipt_rejects_tool_and_source_fingerprint_mutations(self):
        payload = b"verified"
        hashes = {"media/cdda.wav": sha256_bytes(payload)}
        receipt = {
            "source_fingerprint": "source-good", "baseline_fingerprint": "baseline-good",
            "encoder_fingerprint": "encoder-good", "a_digests": hashes, "b_digests": hashes,
            "a_equals_b": True, "a_equals_baseline": True, "b_equals_baseline": True,
        }
        args = ("source-good", "baseline-good", "encoder-good", hashes,
                {"media/cdda.wav": payload}, {"media/cdda.wav": payload})
        validate_receipt_claims(receipt, *args)
        for field, message in (("encoder_fingerprint", "receipt encoder fingerprint changed"),
                               ("source_fingerprint", "receipt source fingerprint changed")):
            mutated = dict(receipt)
            mutated[field] = "mutated"
            with self.subTest(field=field), self.assertRaisesRegex(MediaVerificationError, message):
                validate_receipt_claims(mutated, *args)

    def test_encoder_identity_requires_x86_target_and_inline_sse2(self):
        config = {
            "host": "Darwin-arm64", "target-arch": "x86_64",
            "target-flags": "--target-os=darwin;--arch=x86_64;--disable-x86asm;--cc=/usr/bin/cc",
            "configure-options": "--enable-asm",
            "strict-flags": "-fno-fast-math -ffp-contract=off -arch x86_64",
        }
        header = "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n"
        validate_x86_media_configuration(config, header)
        disabled_inline_asm = dict(config, **{"configure-options": "--enable-asm;--disable-inline-asm"})
        with self.assertRaisesRegex(MediaVerificationError, "retain inline assembly"):
            validate_x86_media_configuration(disabled_inline_asm, header)
        native_arm = dict(config, **{"target-arch": "aarch64",
                                    "target-flags": "--target-os=darwin;--arch=aarch64;--disable-x86asm;--cc=/usr/bin/cc"})
        with self.assertRaisesRegex(MediaVerificationError, "not explicitly x86_64"):
            validate_x86_media_configuration(native_arm, header)
        with self.assertRaisesRegex(MediaVerificationError, "HAVE_SSE2_INLINE=1"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 0\n")
        with self.assertRaisesRegex(MediaVerificationError, "HAVE_X86ASM=0"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 1\n#define HAVE_SSE2_INLINE 1\n")

    def test_encoder_identity_requires_windows_clang_inline_sse2(self):
        config = {
            "host": "Windows-ARM64", "target-arch": "x86_64",
            "target-flags": "--target-os=win64;--arch=x86_64;--disable-x86asm;--cc=clang-cl.exe;"
                            "--host-cc=clang-cl.exe;--host-cflags=/clang:--target=x86_64-pc-windows-msvc;"
                            "--host-ld=clang-cl.exe;--host-ldflags=/clang:--target=x86_64-pc-windows-msvc",
            "configure-options": "--enable-asm",
            "ffmpeg-compiler": "C:\\LLVM\\bin\\clang-cl.exe",
            "ffmpeg-compiler-version": "clang version 20.1.8",
            "strict-flags": "/fp:precise /clang:--target=x86_64-pc-windows-msvc",
            "cmake-generator": "Visual Studio 18 2026",
            "cmake-generator-platform": "x64",
        }
        validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        with self.assertRaisesRegex(MediaVerificationError, "HAVE_SSE2_INLINE=1"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 0\n")
        missing_clang_version = dict(config, **{"ffmpeg-compiler-version": ""})
        with self.assertRaisesRegex(MediaVerificationError, "compiler version"):
            validate_x86_media_configuration(missing_clang_version, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        wrong_target_compiler = dict(config, **{"target-flags": config["target-flags"].replace("clang-cl.exe", "cl.exe")})
        with self.assertRaisesRegex(MediaVerificationError, "does not match its recorded Clang compiler"):
            validate_x86_media_configuration(wrong_target_compiler, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        wrong_target_triple = dict(config, **{"strict-flags": "/fp:precise"})
        with self.assertRaisesRegex(MediaVerificationError, "must target x86_64-pc-windows-msvc"):
            validate_x86_media_configuration(wrong_target_triple, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        missing_host_target = dict(config, **{
            "target-flags": config["target-flags"].replace(
                ";--host-ldflags=/clang:--target=x86_64-pc-windows-msvc", "")})
        with self.assertRaisesRegex(MediaVerificationError, "host compiler and linker"):
            validate_x86_media_configuration(
                missing_host_target,
                "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        config["x86-assembler"] = "/tools/nasm.exe"
        with self.assertRaisesRegex(MediaVerificationError, "unused x86 assembler"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")

    def test_windows_media_identity_rejects_non_x64_generator_platform(self):
        config = {
            "host": "Windows-AMD64", "target-arch": "x86_64",
            "target-flags": "--target-os=win64;--arch=x86_64;--disable-x86asm;--cc=clang-cl.exe;"
                            "--host-cc=clang-cl.exe;--host-cflags=/clang:--target=x86_64-pc-windows-msvc;"
                            "--host-ld=clang-cl.exe;--host-ldflags=/clang:--target=x86_64-pc-windows-msvc",
            "configure-options": "--enable-asm",
            "ffmpeg-compiler": "C:\\LLVM\\bin\\clang-cl.exe",
            "ffmpeg-compiler-version": "clang version 20.1.8",
            "strict-flags": "/fp:precise /clang:--target=x86_64-pc-windows-msvc",
            "cmake-generator": "Visual Studio 17 2022",
            "cmake-generator-platform": "ARM64",
        }
        with self.assertRaisesRegex(MediaVerificationError, "generator platform is not x64"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")

    def test_encoder_identity_rejects_linux_arm_without_qemu_launcher(self):
        config = {
            "host": "Linux-aarch64", "target-arch": "x86_64",
            "target-flags": "--target-os=linux;--arch=x86_64;--disable-x86asm;--enable-cross-compile;--cross-prefix=x86_64-linux-gnu-;--cc=/usr/bin/x86_64-linux-gnu-gcc",
            "configure-options": "--enable-asm",
            "strict-flags": "-fno-fast-math -ffp-contract=off",
            "cross-compiler": "/usr/bin/x86_64-linux-gnu-gcc",
            "sysroot": "/usr/x86_64-linux-gnu",
            "runtime-launcher-args": "-L;/usr/x86_64-linux-gnu",
        }
        with self.assertRaisesRegex(MediaVerificationError, "explicit x86_64 QEMU launcher"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        config["runtime-launcher"] = "/usr/bin/qemu-x86_64"
        validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        config["target-flags"] = config["target-flags"].replace(
            "--cc=/usr/bin/x86_64-linux-gnu-gcc", "--cc=/usr/bin/gcc")
        with self.assertRaisesRegex(MediaVerificationError, "does not match its x86_64 cross compiler"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")
        config["target-flags"] += ";--cc=/usr/bin/x86_64-linux-gnu-gcc"
        with self.assertRaisesRegex(MediaVerificationError, "exactly one compiler"):
            validate_x86_media_configuration(config, "#define HAVE_X86ASM 0\n#define HAVE_SSE2_INLINE 1\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--import-baseline", action="store_true")
    parser.add_argument("--reproduce", action="store_true")
    parser.add_argument("--verify-receipt", action="store_true")
    parser.add_argument("--check-encoder", action="store_true")
    parser.add_argument("--verify-generated-media", action="store_true")
    parser.add_argument("--historical-run", type=int)
    parser.add_argument("--historical-artifact")
    parser.add_argument("--historical-head")
    parser.add_argument("--baseline", type=pathlib.Path, default=PROJECT_ROOT / "tests/built/media-expected.txt")
    parser.add_argument("--work-root", type=pathlib.Path, default=DEFAULT_WORK_ROOT)
    parser.add_argument("--receipt", type=pathlib.Path, default=DEFAULT_WORK_ROOT / "parity.json")
    parser.add_argument("--encoder", type=pathlib.Path)
    parser.add_argument("--media-root", type=pathlib.Path)
    parser.add_argument("--parity-runner")
    options = parser.parse_args(sys.argv[2:])
    selected = sum((options.import_baseline, options.reproduce, options.verify_receipt,
                    options.check_encoder, options.verify_generated_media))
    if selected == 0:
        unittest.main(argv=[sys.argv[0]], verbosity=1)
    elif selected != 1:
        parser.error("choose only one media operation")
    elif options.import_baseline:
        if (options.historical_run != HISTORICAL_RUN or options.historical_artifact != HISTORICAL_ARTIFACT or
                options.historical_head != HISTORICAL_HEAD or options.encoder is not None):
            parser.error("--import-baseline requires the frozen historical run, artifact and head")
        try:
            import_media_baseline(options.baseline, options.work_root)
        except MediaVerificationError as error:
            parser.error(str(error))
    elif options.check_encoder:
        if options.encoder is None or options.historical_run is not None or options.historical_artifact is not None or options.historical_head is not None:
            parser.error("--check-encoder requires --encoder and does not accept historical import arguments")
        try:
            check_encoder(options.encoder)
        except MediaVerificationError as error:
            parser.error(str(error))
    elif options.verify_generated_media:
        if options.media_root is None or options.encoder is not None:
            parser.error("--verify-generated-media requires --media-root and does not accept --encoder")
        try:
            print(json.dumps(verify_generated_media(options.media_root, generator_path, options.baseline),
                             sort_keys=True))
        except MediaVerificationError as error:
            parser.error(str(error))
    else:
        if options.encoder is None:
            parser.error("--encoder is required for media reproduction and receipt verification")
        try:
            if options.reproduce:
                if options.parity_runner is not None and options.parity_runner != "ubuntu-26.04":
                    print("SKIP: full media parity is assigned to ubuntu-26.04")
                    raise SystemExit(77)
                reproduce_media(options.encoder, options.baseline, options.work_root, options.receipt)
            else:
                verify_media_receipt(options.encoder, options.baseline, options.work_root, options.receipt)
        except MediaVerificationError as error:
            parser.error(str(error))
