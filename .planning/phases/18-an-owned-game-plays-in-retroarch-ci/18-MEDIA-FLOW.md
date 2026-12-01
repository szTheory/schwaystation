# Owned media producer and consumer contract

The fixture media producer is the pinned `psxavenc` utility, built on the host that will run it. `cmake/FixtureMediaToolchain.cmake` supplies that build with the pinned FFmpeg 8.0.3 source closure. FFmpeg is a build-only dependency: it is not linked into `schwaystation`, `schwaystation-run`, or `schwaystation_libretro`, and its bytes are not packaged. Cross builds must run the native host tool before configuring the cross build.

## Source and configuration identity

| Input | Identity |
| --- | --- |
| FFmpeg release | `n8.0.3`, signed tag object `3b9813e76f3d2a6663de825ccebbef3968d7a576`, source commit `8ae0b34901ba60a802f183ee75a250a9fc3e09a5` |
| FFmpeg archive | `https://ffmpeg.org/releases/ffmpeg-8.0.3.tar.xz`, SHA-256 `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818` |
| Official 8.0.3 library versions | `libavformat 62.3.103`, `libavcodec 62.11.103`, `libavutil 60.8.103`, `libswresample 6.1.103`, `libswscale 9.1.103` |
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

The producer log identifies Ubuntu `26.04.1 LTS`, runner image `ubuntu-26.04` version `20261122.9.1`, and `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`. It installed FFmpeg development packages `7:8.0.1-3ubuntu2`, with `libavformat 62.3.100`, `libavcodec 62.11.100`, `libavutil 60.8.100`, `libswresample 6.1.100`, and `libswscale 9.1.100`. This package identity remains historical provenance. The selected candidate closure is the official FFmpeg 8.0.3 source release with the same explicit LGPL-only configuration; its archive SHA and public signed source identity are recorded above. The historical rows remain frozen, and the real A/B gate must establish exact parity before routing can proceed.

## Initial 7.1.1 native build evidence

On the current macOS arm64 host, the pinned archive SHA and public tag/commit matched. The FFmpeg closure built with Apple Clang `21.0.0.21000101`, `--target-os=darwin --arch=arm64`, and the strict floating-point flags above. Its runtime reports FFmpeg `7.1.1` and library versions `libavformat 61.7.100`, `libavcodec 61.19.101`, `libavutil 59.39.100`, `libswresample 5.3.100`, and `libswscale 8.3.100`. The CMake script-mode command exited 0 after it linked `psxavenc` against the imported libraries under `build/phase18-media-tools/encoder/ffmpeg/install`; `otool -L` confirmed all five paths resolve to that task-owned prefix. The corrected command reused the completed stamped FFmpeg closure and did not compile those libraries again.

The original unbounded CMake archive fetch stalled and was stopped with exit 130. The diagnosed transfer was replaced by bounded `curl` plus exact SHA verification. The first corrected configure exposed a script-mode relative-root issue, which was fixed by normalizing the output/build roots. The next configure exposed an imported-library variable being cleared before target assignment; that was corrected. The final command above completed successfully. The FFmpeg runtime probe uses FFmpeg's supported `-version` flag.

## Selected 8.0.3 native build evidence

The official archive was fetched with `curl --fail --location --silent --show-error --connect-timeout 15 --max-time 120 --output build/phase18-media-tools/ffmpeg-8.0.3-assessment/ffmpeg-8.0.3.tar.xz https://ffmpeg.org/releases/ffmpeg-8.0.3.tar.xz`; it exited zero and measured SHA-256 `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818`, matching `pins.txt`. GitHub's tag API reported `n8.0.3`, valid signature, signed tag object `3b9813e76f3d2a6663de825ccebbef3968d7a576`, and source commit `8ae0b34901ba60a802f183ee75a250a9fc3e09a5`. The archive root was `ffmpeg-8.0.3/`.

The first bounded native configure/build used the command above but stopped with exit 1 because the runtime verifier still expected 7.1.1. The verifier was corrected to require 8.0.3, and the same command then exited 0. It reused the completed FFmpeg 8.0.3 configure/build/install closure and linked the pinned `psxavenc`; the FFmpeg libraries were not rebuilt on that corrected invocation. `ffmpeg -version` and `ffprobe -version` both report 8.0.3 and the official library versions listed above. The receipt identity checker exited zero with FFmpeg archive SHA `6136812e…f9818` and fingerprint `e5867bfff04c6380d5a3998d6be1b819ce63b3dac0b331c12ead244fcc63cb37`. `otool -L build/phase18-media-tools/bin/psxavenc` exited zero and showed all five FFmpeg dylibs resolving beneath `build/phase18-media-tools/encoder/ffmpeg/install`; `configure.log` ends with `License: LGPL version 2.1 or later`, and the runtime configuration contains the required LGPL-only flags.

## Frozen-baseline comparison and candidate correction

The first candidate used the measured FFmpeg `n7.1.1` source identity and the configuration above. On the local macOS arm64 host it used Apple Clang `21.0.0.21000101`, `--target-os=darwin --arch=arm64`, and `-fno-fast-math -ffp-contract=off`. Both independent media generations reported `XA=7056`, `CD-DA=4704`, and `STR=1`; both fixture configure/build commands returned zero. The retained command was:

```sh
python3 tests/fixtures/media_generator.py tools/gen_disc.py \
  --reproduce --encoder build/phase18-media-tools/bin/psxavenc \
  --baseline tests/built/media-expected.txt \
  --work-root build/phase18-media-parity \
  --receipt build/phase18-media-parity/parity.json
```

It exited 2 at the historical digest comparison, before writing a receipt. A and B were byte-identical for all 73 historical fixture paths, so the output is repeatable; 13 paths differ from the frozen historical producer. The `cdda.wav` and `xa.xa` hashes match history, while `movie.str` differs and changes the media manifest and derived disc images. Expected and candidate SHA-256 values for every differing row are:

| Historical path | Frozen historical SHA-256 | Identical A/B SHA-256 with FFmpeg 7.1.1 |
| --- | --- | --- |
| `disc_boot.bin` | `954aca85d2f7a002397fa0aba9b7a022cf95420b59b24febb20a8276a1b28c67` | `3c6c0f8680eaf4622ace2f0e85a004291b2f2f3e1f9a28c4a60648e35b6bdc4f` |
| `disc_boot.chd` | `d4c275273cedf2676a27a791ea2cb9f5067d865a89dc41867c8e414ec3685653` | `3a1b3ce3a0eb036aabb37a7650d756eef518bbff70fe31ed5ab7777ba148acb8` |
| `disc_boot_legacy.img` | `6f2d2bba02e1aee35d4e700c6c6521616cf917c06697a822ca00950bbda87529` | `6d170c940418a8a6c446f34c1aec354475655ab45b5bd5ea8ac0a35c98406444` |
| `disc_boot_legacy_ccd.manifest` | `8989311a4187fdef83a12bd13ff42ed2818591ad925c5e6647450046d18c1a03` | `e533a3315a43f51f94a81a67aaafa4a8f7f1c3abb072bf7000cabf19819ed5ab` |
| `disc_boot_legacy_ecm.manifest` | `5942ba4726e000cf11e767de5d217bc2d735b64855e71e06876d7c292c45fdcd` | `8d8819fd02b5263f37e910913f1a89339edfebd2d7a66c6fa8638558a20e65b2` |
| `disc_boot_legacy_literal.ecm` | `e926f9c1c9063aefa45cc5fd68e30265b7d2b8a4de484d7fe5bbc9dd8961ebed` | `fadf87d218f359e5b503518a96ae97ca5ff2a3a1d81dcea55069acbbabf377bf` |
| `disc_boot_legacy_modeled.ecm` | `cb1856393c1a6c356bcbbeae2b4b6dae9939ef9521e58ad96d1e2781ad0abe7d` | `f33f8c0a7b5c9959792d65a53651c2882858ef431d74cb30706609ad21c79345` |
| `disc_boot_pbp.bin` | `d58823abadf3f9aea0f2d4fbc1dbb86fbce8bea0bbe8e54907d1938ad3586ec2` | `de00149be138037694a72c898ac2bf304c28712b421e0eb2834654b7e82164f4` |
| `disc_boot_pbp_source.bin` | `d58823abadf3f9aea0f2d4fbc1dbb86fbce8bea0bbe8e54907d1938ad3586ec2` | `de00149be138037694a72c898ac2bf304c28712b421e0eb2834654b7e82164f4` |
| `disc_boot_playlist.bin` | `b5f54269aceaa4b2da2a31d093537c072076f72e2715f28e4a6a42bfbd63e5a5` | `a60ef820b4cf107d663b4799869aebbc92ef804389cfc3ee1c2d8125a79132d3` |
| `media/media.sha256` | `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8` | `584ad1d88caf2666f9301f975fb043b5e5739d2426092486d376d20939ccc4fc` |
| `media/movie.str` | `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48` | `8e53db4efb96690505974d733ff14c7ffe4dd2caf435c335946d3a321bf8dfa7` |
| `schwaystation-disc_boot.pbp` | `79e22cc08a4302c86819634567d836d5394780eb222fffd9a0aeae26bb8622ab` | `99a2db1df45151b48e65bee6f7a15a920fb8d430497a935b605fc2b4c62ff6aa` |

The historical producer used Ubuntu's FFmpeg `8.0.1-3ubuntu2` package family; the first candidate used FFmpeg source release 7.1.1. The version difference is consistent with the STR output change. The historical baseline was not changed. The selected compatibility candidate is official FFmpeg 8.0.3 on the same 8.0 branch as the historical producer, using the same LGPL-only configure flags. FFmpeg lists security fixes in 8.0.2 and 8.0.3 that are absent from 8.0.1, so the older 8.0.1 release is not the candidate; see the [official security list](https://ffmpeg.org/security.html) and [release page](https://ffmpeg.org/download.html). FFmpeg's [license guidance](https://ffmpeg.org/legal.html) states LGPL-2.1-or-later is the default and its checklist requires disabling GPL/nonfree options and using shared linking. FFmpeg remains build-only. No parity claim or receipt is allowed until one final 8.0.3 A/B run compares every legacy row exactly to the frozen baseline.

The first failed A/native build omitted `schwaystation-pbp-fixtures`; the target preflight confirmed it is an explicit target, and the corrected A/B command included it. During a later incremental A completion check, CMake noticed Plan02's new `tests/fixtures/playable.xml` and reconfigured successfully. That check was run without `SCHWAYSTATION_DISC_MEDIA_DIR`, so CMake used its native media-generation path and built the pinned 7.1.1 closure again inside A/native; the incremental command exited zero. This reconfigured tree is not the final A/B receipt evidence. The final comparison must wait for Plan02's source-ready boundary and set `SCHWAYSTATION_DISC_MEDIA_DIR` independently for A and B so neither build selects a hidden media/toolchain path.
