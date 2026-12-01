#!/bin/sh
# Fault prevented: a fixture consumer using another job's generated media bytes.
set -eu

if [ "$#" -ne 2 ]; then
  echo "usage: build-fixture-media.sh BUILD_TOOL_ROOT BUILD_MEDIA_ROOT" >&2
  exit 2
fi

tool_root=$1
media_root=$2
case "$tool_root" in build/*) ;; *) echo "fixture media: tool output must stay under build/" >&2; exit 2 ;; esac
case "$media_root" in build/*) ;; *) echo "fixture media: generated media must stay under build/" >&2; exit 2 ;; esac

canonicalize_build_path() {
  python3 - "$1" <<'PY'
import os
import pathlib
import sys

repo = pathlib.Path.cwd().resolve()
build = repo / "build"
if build.resolve() != build:
    raise SystemExit("fixture media: repository build directory must not be a symlink")
candidate = (repo / sys.argv[1]).resolve()
if os.path.commonpath((str(build), str(candidate))) != str(build) or candidate == build:
    raise SystemExit("fixture media: output path resolves outside the repository build directory")
print(candidate.relative_to(repo).as_posix())
PY
}

tool_root=$(canonicalize_build_path "$tool_root")
media_root=$(canonicalize_build_path "$media_root")

host_system=$(uname -s)
host_arch=$(uname -m)
suffix=
case "$host_system" in
  MINGW*|MSYS*|CYGWIN*)
    suffix=.exe
    if [ ! -d /c/msys64/usr/bin ]; then
      echo "fixture media: hosted MSYS2 tools are missing" >&2
      exit 1
    fi
    export PATH="/c/msys64/usr/bin:$PATH"
    if [ -n "${GITHUB_PATH:-}" ]; then
      printf '%s\n' 'C:\msys64\usr\bin' >> "$GITHUB_PATH"
    fi
    if ! command -v nasm >/dev/null 2>&1 && ! command -v nasm.exe >/dev/null 2>&1 \
        && ! command -v yasm >/dev/null 2>&1 && ! command -v yasm.exe >/dev/null 2>&1; then
      scripts/fetch-pin.sh nasm-win64-3.02 "$tool_root/pins/nasm/download" >/dev/null
      mkdir -p "$tool_root/pins/nasm/extract"
      python3 -m zipfile -e "$tool_root/pins/nasm/download/nasm-3.02-win64.zip" \
        "$tool_root/pins/nasm/extract"
      assembler_dir="$tool_root/pins/nasm/extract/nasm-3.02"
      test -s "$assembler_dir/nasm.exe"
      export PATH="$PWD/$assembler_dir:$PATH"
      if [ -n "${GITHUB_PATH:-}" ]; then
        cygpath -w "$PWD/$assembler_dir" >> "$GITHUB_PATH"
      fi
    fi
    if command -v nasm >/dev/null 2>&1; then
      nasm -v
    elif command -v nasm.exe >/dev/null 2>&1; then
      nasm.exe -v
    elif command -v yasm >/dev/null 2>&1; then
      yasm --version
    else
      yasm.exe --version
    fi
    ;;
  Linux)
    case "$host_arch" in
      aarch64|arm64)
        sudo apt-get update
        sudo apt-get install -y --no-install-recommends \
          gcc-x86-64-linux-gnu libc6-dev-amd64-cross qemu-user
        ;;
      x86_64|amd64) ;;
      *) echo "fixture media: unsupported Linux host architecture $host_arch" >&2; exit 1 ;;
    esac
    ;;
  Darwin)
    case "$host_arch" in
      arm64|aarch64|x86_64|amd64) ;;
      *) echo "fixture media: unsupported macOS host architecture $host_arch" >&2; exit 1 ;;
    esac
    ;;
  *) echo "fixture media: unsupported host operating system $host_system" >&2; exit 1 ;;
esac

encoder="$tool_root/bin/psxavenc$suffix"
ffmpeg_prefix="$tool_root/encoder/ffmpeg/install"
mkdir -p "$tool_root/bin" "$media_root"
case "$host_system" in
  Darwin)
    export DYLD_LIBRARY_PATH="$PWD/$ffmpeg_prefix/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
    ;;
  Linux)
    export LD_LIBRARY_PATH="$PWD/$ffmpeg_prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    ;;
  MINGW*|MSYS*|CYGWIN*) export PATH="$PWD/$ffmpeg_prefix/bin:$PATH" ;;
esac

# The nested CMake configure runs FFmpeg immediately to verify its runtime
# closure, so the platform loader path must be set before invoking it.
cmake "-DOUTPUT=$tool_root/bin" "-DBUILD_ROOT=$tool_root/encoder" \
  "-DEXECUTABLE_SUFFIX=$suffix" -P cmake/Psxavenc.cmake

python3 tests/fixtures/media_generator.py tools/gen_disc.py --check-encoder --encoder "$encoder"
python3 tools/gen_disc.py --output-dir "$media_root" --encoder "$encoder"
python3 tests/fixtures/media_generator.py tools/gen_disc.py --verify-generated-media \
  --media-root "$media_root" --baseline tests/built/media-expected.txt
