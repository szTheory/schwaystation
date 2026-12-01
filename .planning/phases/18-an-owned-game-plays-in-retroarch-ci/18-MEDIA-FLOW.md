# Owned media producer and consumer contract

The fixture media producer is the pinned `psxavenc` utility, built on the host that will run it. `cmake/FixtureMediaToolchain.cmake` supplies that build with the pinned FFmpeg 7.1.1 source closure. FFmpeg is a build-only dependency: it is not linked into `schwaystation`, `schwaystation-run`, or `schwaystation_libretro`, and its bytes are not packaged. Cross builds must run the native host tool before configuring the cross build.

## Source and configuration identity

| Input | Identity |
| --- | --- |
| FFmpeg release | `n7.1.1`, source commit `db69d06eeeab4f46da15030a80d539efb4503ca8` |
| FFmpeg archive | `https://ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz`, SHA-256 `733984395e0dbbe5c046abda2dc49a5544e7e0e1e2366bba849222ae9e3a03b1` |
| Encoder source | `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`, archive digest retained in `pins.txt` |
| Configure policy | `--disable-gpl --disable-nonfree --disable-version3 --disable-autodetect --disable-network --disable-doc --disable-debug --disable-asm --disable-runtime-cpudetect --disable-hwaccels --enable-shared --disable-static --enable-avformat --enable-avcodec --enable-avutil --enable-swresample --enable-swscale --enable-ffmpeg --enable-ffprobe` |
| Host compiler flags | FFmpeg receives `-fno-fast-math -ffp-contract=off` on Unix; MSVC receives `/fp:strict` |

The helper downloads only the public release archive, with a 15-second connection timeout and a 120-second transfer timeout, then checks the pinned SHA-256 before extraction. It verifies the FFmpeg license macros, headers, five shared libraries, command-line tools, and runtime version before exposing imported targets. It rejects a different installed version rather than selecting it from the host.

The native configure/build command is:

```sh
cmake -DOUTPUT=build/phase18-media-tools/bin \
  -DBUILD_ROOT=build/phase18-media-tools/encoder \
  -P cmake/Psxavenc.cmake
```

To generate media, run:

```sh
python3 tools/gen_disc.py \
  --output-dir build/phase18-media-parity/A/media \
  --encoder build/phase18-media-tools/bin/psxavenc
```

The generator writes `cdda.wav`, `movie.str`, `xa.xa`, and `media.sha256`; it removes its temporary WAV/PPM inputs, normalizes XA coding/padding/EDC, and checks the authored source coverage. On Windows, pass `-DEXECUTABLE_SUFFIX=.exe`, provide Visual Studio 2022 C tools plus MSYS2 `sh` and `make` on `PATH`, and use `psxavenc.exe`. The script selects the x64 Visual Studio generator so Windows on Arm can use the existing x64 execution support.

| Consumer host | Native media tool path |
| --- | --- |
| Linux x86-64 / arm64 | CMake, native C compiler, `curl`, POSIX shell, and `make`; FFmpeg is built for the host architecture. |
| macOS arm64 / x86-64 | CMake, Apple Clang, `curl`, and Xcode `make`; FFmpeg is built for the host architecture. |
| Windows x64 | Visual Studio 2022 C tools, MSYS2 `sh`/`make`, CMake, and `curl`; the helper uses the MSVC toolchain and stages the pinned DLL closure beside the encoder. |
| Windows arm64 | The same native x64 utility and MSVC x64 toolchain, executed through the existing Windows-on-Arm x64 support. |

The Linux, macOS and Windows commands share the archive, configure policy and digest checks. Only host compiler, target architecture, platform toolchain, and the build-only install prefix vary. Cross-compiled emulator targets do not cross-compile `psxavenc` or FFmpeg.

## Frozen historical producer

The baseline was imported from successful CI run [46444103198](https://github.com/szTheory/schwaystation/actions/runs/46444103198), attempt 1, head `18b6ba0eb98f6a478a7b5035abf7f78b0bd78fb5`. The `openbios` producer job (ID `141936832542`) built the pinned `psxavenc` and generated media; the successful `build (linux-x64)` job (ID `141938222607`) uploaded artifact `hashes-linux-x64` (ID `15392130194`). GitHub reports its archive digest as `7b9b431d77169972d3bb0b9e9ece867bc6f5f9f195ff2c2ab3adb21e92c75b7d`. The downloaded archive contained only `hashes.txt`; its exact text SHA-256 is `964aaf2c1032d9a4f4a1b984cc98d0d818bdfba7f77381b5fee109f3f525ef16`. The committed baseline is the immutable 73-row `fixture … sha256 …` projection in `tests/built/media-expected.txt`; only text hashes and provenance are retained.

The producer log identifies Ubuntu `26.04.1 LTS`, runner image `ubuntu-26.04` version `20261122.9.1`, and `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. It installed FFmpeg development packages `7:8.0.1-3ubuntu2`, with `libavformat 62.3.100`, `libavcodec 62.11.100`, `libavutil 60.8.100`, `libswresample 6.1.100`, and `libswscale 9.1.100`. The candidate closure is pinned FFmpeg 7.1.1 with an explicit LGPL-only configuration. The historical rows remain frozen; the real A/B gate must establish whether the newer pinned source reproduces those bytes before routing can proceed.

## Local native build evidence

On the current macOS arm64 host, the pinned archive SHA and public tag/commit matched. The FFmpeg closure built with Apple Clang `21.0.0.21000101`, `--target-os=darwin --arch=arm64`, and the strict floating-point flags above. Its runtime reports FFmpeg `7.1.1` and library versions `libavformat 61.7.100`, `libavcodec 61.19.101`, `libavutil 59.39.100`, `libswresample 5.3.100`, and `libswscale 8.3.100`. The CMake script-mode command exited 0 after it linked `psxavenc` against the imported libraries under `build/phase18-media-tools/encoder/ffmpeg/install`; `otool -L` confirmed all five paths resolve to that task-owned prefix. The corrected command reused the completed stamped FFmpeg closure and did not compile those libraries again.

The original unbounded CMake archive fetch stalled and was stopped with exit 130. The diagnosed transfer was replaced by bounded `curl` plus exact SHA verification. The first corrected configure exposed a script-mode relative-root issue, which was fixed by normalizing the output/build roots. The next configure exposed an imported-library variable being cleared before target assignment; that was corrected. The final command above completed successfully. The FFmpeg runtime probe uses FFmpeg's supported `-version` flag.

The isolated A/B generation and fixture-build results are recorded below after the frozen-baseline comparison completes.
