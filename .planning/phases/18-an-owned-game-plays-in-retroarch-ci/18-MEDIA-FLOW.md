# Owned media producer and consumer contract

The fixture media producer is the pinned `psxavenc` utility and FFmpeg 8.0.3 closure, explicitly targeted to x86_64 so FFmpeg selects the transform path that matches the frozen historical media. x64 hosts run it directly; macOS ARM uses Rosetta; Linux ARM uses a named QEMU x86_64 sysroot launcher; Windows ARM builds and runs the existing x64 tool path under OS compatibility. FFmpeg is build-only: it is not linked into `schwaystation`, `schwaystation-run`, or `schwaystation_libretro`, and its bytes are not packaged. Cross-compiled emulator jobs build and launch this host-side utility before configuring the emulator target.

## Source and configuration identity

| Input | Identity |
| --- | --- |
| FFmpeg release | `n8.0.3`, signed tag object `3b9813e76f3d2a6663de825ccebbef3968d7a576`, source commit `8ae0b34901ba60a802f183ee75a250a9fc3e09a5` |
| FFmpeg archive | `https://ffmpeg.org/releases/ffmpeg-8.0.3.tar.xz`, SHA-256 `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818` |
| Official 8.0.3 library versions | `libavformat 62.3.103`, `libavcodec 62.11.103`, `libavutil 60.8.103`, `libswresample 6.1.103`, `libswscale 9.1.103` |
| Encoder source | `psxavenc` commit `bdc24e897ed09d2fd3d64cdbadc625b0673c76db`, archive digest retained in `pins.txt` |
| Configure policy | LGPL-only shared build: `--disable-gpl --disable-nonfree --disable-version3 --disable-autodetect --disable-everything --disable-network --disable-doc --disable-debug --enable-asm --enable-runtime-cpudetect --disable-hwaccels --enable-shared --disable-static`; libraries/tools: `--enable-avformat --enable-avcodec --enable-avutil --enable-avfilter --enable-swresample --enable-swscale --enable-ffmpeg --enable-ffprobe`; producer/capture components: `--enable-protocol=file --enable-demuxer=image2,matroska,wav --enable-decoder=bmp,ffv1,pcm_s16le,ppm --enable-encoder=bmp --enable-filter=scale,select --enable-muxer=image2,pcm_s16le` |
| Host compiler flags | FFmpeg receives `-fno-fast-math -ffp-contract=off` on Unix and `/fp:precise` on MSVC |
| x86 transform | All six hosts target x86_64 with standalone x86 assembly disabled and inline SSE2 enabled; require `HAVE_X86ASM=0` and `HAVE_SSE2_INLINE=1` |

The helper downloads only the public release archive, with a 15-second connection timeout and a 120-second transfer timeout, then checks the pinned SHA-256 before extraction. It verifies the FFmpeg license macros, headers, five shared libraries, command-line tools, target architecture, launcher and runtime version before exposing imported targets. It rejects a different installed version rather than selecting it from the host.

MSVC uses `/fp:precise` to match the Unix no-fast-math/no-contraction policy. `/fp:strict` is unnecessarily stronger here: Microsoft documents that strict mode can prevent constant-folding floating arithmetic in C static initializers, which produces C2099 in the pinned FFmpeg sources. Precise mode preserves expression ordering and rounding; the supported Visual Studio 2022 and 2026 compilers default to no floating-point contraction in this mode. [C2099](https://learn.microsoft.com/en-us/cpp/error-messages/compiler-errors-1/compiler-error-c2099?view=msvc-170), [/fp behavior](https://learn.microsoft.com/en-us/cpp/build/reference/fp-specify-floating-point-behavior?view=msvc-170).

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

| Consumer host | x86_64 media tool build and launch path |
| --- | --- |
| Linux x86-64 | CMake, host GCC, `curl`, POSIX shell, and `make`; FFmpeg and `psxavenc` target x86_64 with inline SSE2. |
| Linux arm64 | Install `gcc-x86-64-linux-gnu` and `qemu-user`; cross-build for x86_64 and launch FFmpeg, ffprobe and psxavenc with `qemu-x86_64 -L /usr/x86_64-linux-gnu`. |
| macOS arm64 | CMake, Apple Clang, `curl`, and Xcode `make`; compile both FFmpeg and psxavenc with `-arch x86_64`, then execute through Rosetta. |
| macOS x86-64 | CMake, Apple Clang, `curl`, and Xcode `make`; build the same x86_64 inline-SSE2 configuration natively. |
| Windows x64 | Visual Studio 2022 C tools, LLVM `clang-cl`, MSYS2 `sh`/`make`, CMake, and `curl`; FFmpeg uses the MSVC-compatible Clang compiler with explicit `x86_64-pc-windows-msvc` target and inline SSE2 while psxavenc remains on `cl.exe`. |
| Windows arm64 | Visual Studio 2026 C tools, LLVM `clang-cl`, MSYS2 `sh`/`make`, CMake 4.2+, and `curl`; the x64 FFmpeg/psxavenc utility uses the same compiler split and target and runs through existing Windows-on-Arm compatibility support. |

The Linux, macOS and Windows commands share the archive, LGPL closure and x86_64 target. Linux ARM uses an explicit cross compiler and QEMU launcher; macOS ARM uses Rosetta; Windows ARM uses the Visual Studio x64 target. Cross-compiled emulator targets do not compile the media tool as the console-target architecture.

The current CI media-producer matrix uses these six hosted runner labels. Unix uses x86_64 inline SSE2 with x86asm explicitly disabled. Windows targets the same x86_64 configuration with `clang-cl` for FFmpeg and `cl.exe` for the nested psxavenc project; a compile-only preflight requires the x64 and SSE2 target macros before configure or build. Linux ARM installs the x86_64 compiler plus QEMU. The new Windows compiler route still needs producer verification on both Windows hosted lanes.

## Windows parity follow-up — 2026-12-02

Hosted run [46814234920](https://github.com/szTheory/schwaystation/actions/runs/46814234920) showed both Windows media producers emitting manifest SHA-256 `f17d6025b6fc4e37e293f8e76347d45741bd834aa8602b5c04f5731ac8384703`, while the Unix producers matched the frozen `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8`. That run printed only the manifest digest, so it did not establish which media file differed. The relevant configuration delta was that Windows enabled x86 assembly while all Unix producers disabled it.

The current source disables standalone x86asm on Windows and removes the unused NASM download and pin. The ninth hosted attempt, [CI run 46822219304](https://github.com/szTheory/schwaystation/actions/runs/46822219304), showed that this alone was insufficient: Windows x64's CD-DA and XA rows matched, but its `movie.str` hash differed from the frozen value (`980003e9…` versus `f2816ee4…`); macOS and Linux producers matched all three rows. The pinned Unix configuration enabled `HAVE_SSE2_INLINE`, while MSVC did not support FFmpeg's GCC-style inline-SSE2 probe. The tenth attempt, [CI run 46825601912](https://github.com/szTheory/schwaystation/actions/runs/46825601912), disabled inline assembly on every host and showed that the scalar FDCT path emits `980003e9…` on all seven started producer lanes. The apparent local `f2816ee4…` result came from stale Dec 1 files in `build/ci/disc-media`, not the rebuilt candidate; a fresh encode with `HAVE_SSE2_INLINE=0` reproduced the hosted `980003e9…` mismatch. The no-inline candidate is rejected. The current candidate restores inline SSE2 everywhere and uses `clang-cl` for Windows FFmpeg while keeping psxavenc on `cl.exe`; a fresh local producer hash and both Windows hosted producer lanes must confirm it before parity is claimed.

A focused review found that `--arch=x86_64` alone did not establish clang-cl's target on Windows ARM. The current candidate passes `x86_64-pc-windows-msvc` to the compiler and compiles a tiny preflight that requires `_M_X64`, `__x86_64__`, and `__SSE2__` before FFmpeg configure or build. The Windows hosted lanes must still prove this route end to end.

| CI runner label | Architecture | Official runner image |
| --- | --- | --- |
| `ubuntu-26.04` | x64 | [Ubuntu 26.04](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2604-Readme.md) |
| `ubuntu-26.04-arm` | arm64 | [Ubuntu 26.04 Arm64](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2604-Arm64-Readme.md) |
| `macos-15` | arm64 | [macOS 15 Arm64](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md) |
| `macos-15-intel` | x64 | [macOS 15 Intel](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md) |
| `windows-2025` | x64 | [Windows Server 2025](https://github.com/actions/runner-images/blob/main/images/windows/Windows2025-Readme.md) |
| `windows-11-arm` | arm64 | [Windows 11 Arm64](https://github.com/actions/runner-images/blob/main/images/windows/Windows11-VS2026-Arm64-Readme.md) |

The label-to-image mapping is maintained in the [official runner-images inventory](https://github.com/actions/runner-images/blob/main/README.md). The Windows ARM image currently provides Visual Studio 2026 and CMake 4.5.1, so its nested project uses CMake's separate `Visual Studio 18 2026` generator; the Windows x64 image uses Visual Studio 2022 and `Visual Studio 17 2022`. The helper asks `vswhere` for the selected installation, verifies that CMake advertises that generator, and keeps `-A x64` for both. CMake added the VS2026 generator in 4.2 ([official generator documentation](https://cmake.org/cmake/help/latest/generator/Visual%20Studio%2018%202026.html)).

## Plan 09 macOS ARM smoke

The first target build exposed that CMake script mode reports `Darwin` but leaves `CMAKE_HOST_SYSTEM_PROCESSOR` empty before the nested project is configured. The initial `cmake -DOUTPUT=build/phase18-media-tools/target-smoke/bin -DBUILD_ROOT=build/phase18-media-tools/target-smoke/encoder -P cmake/Psxavenc.cmake` therefore configured the nested psxavenc target as arm64 and exited 1 at link time against x86_64 FFmpeg libraries. The script now uses `uname -m` for Unix cross-host detection and explicitly selects `CMAKE_OSX_ARCHITECTURES=x86_64` for every macOS host, whose media target is x86_64.

On this macOS ARM host, the corrected CMake command above exited 0. `lipo -archs build/phase18-media-tools/target-smoke/bin/psxavenc` exited 0 and reported `x86_64`. `python3 tests/fixtures/media_generator.py tools/gen_disc.py` exited 0 (8 checks), and the read-only encoder check `python3 tests/fixtures/media_generator.py tools/gen_disc.py --check-encoder --encoder build/phase18-media-tools/target-smoke/bin/psxavenc` exited 0; its report identified FFmpeg 8.0.3, encoder fingerprint `c65421736ab6e324cc8a426218c74cc83f474b02e65577902ca4109e64159ea3`, and the expected psxavenc help-probe exit status 1. Generating and checking one-frame media exited 0 with XA=7056, CD-DA=4704 and STR=1 frame. The `movie.str` SHA-256 was `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, equal to the frozen single-frame historical value. `git diff --check origin/main` exited 0.

This confirms the local macOS ARM Rosetta route and one-frame media output. It does not establish Linux ARM QEMU, Windows ARM compatibility or all six hosted-runner outputs; Plan 04's hosted media job must show every label and the frozen media checks, and Plan 03 still owns the fresh complete 73-row A/B receipt and its verification.

Plan 04's separate cheap workflow preflight found 64 pinned action references and 26 timeout declarations; both checks exited zero. `act pull_request --dryrun` first failed because its default cache path was outside the writable workspace; rerunning with the task cache `/private/tmp/schwaystation-phase18-actdryrun` exited zero and mapped all six runner labels. The temporary cache was removed and verified absent. This establishes workflow routing only, not native hosted-runner tool availability or media parity.

## Frozen historical producer

> **Re-pinned in Phase 19 (2026-12-10).** The bus fix changed `exc_matrix.exe`, so the baseline now comes from
> successful run [48622795972](https://github.com/szTheory/schwaystation/actions/runs/48622795972), attempt 1, head
> `e6b1afedb5bd4117d22829a198478e4cd914e809`; `hashes-linux-x64` is artifact `16444902706`, and the header records
> the pinned `ffmpeg_version=8.0.3` and the encoder fingerprint in place of the retired runner FFmpeg packages. The
> media producer is the `build (linux-x64)` job since the Phase 18 workflow change. The text below is the Phase 18
> historical account.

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

## Final 8.0.3 A/B comparison

After Plan02 committed its playable fixture source and all four selectors passed, the final candidate command was:

```sh
python3 tests/fixtures/media_generator.py tools/gen_disc.py \
  --reproduce --encoder build/phase18-media-tools/bin/psxavenc \
  --baseline tests/built/media-expected.txt \
  --work-root build/phase18-media-parity \
  --receipt build/phase18-media-parity/parity.json
```

It exited 2 at the frozen historical digest comparison. Both independent 150-target fixture builds configured and built successfully with `SCHWAYSTATION_DISC_MEDIA_DIR` set to their own A/B media directory; the target closure included `schwaystation-pbp-fixtures` and `schwaystation-playable-fixture`. Each generated the expected `XA=7056`, `CD-DA=4704`, and `STR=1` media coverage. The comparator found all 73 historical A/B fixture byte sets identical: 60 rows also matched the immutable baseline, while 13 differed. `media/cdda.wav` and `media/xa.xa` match the baseline; `media/movie.str` and its manifest/downstream disc outputs differ. The complete mismatching rows are:

| Historical path | Frozen historical SHA-256 | Identical A/B SHA-256 with FFmpeg 8.0.3 |
| --- | --- | --- |
| `disc_boot.bin` | `954aca85d2f7a002397fa0aba9b7a022cf95420b59b24febb20a8276a1b28c67` | `9122fe48e05bdd9d86889d5b70b40d890d09bab3927aab7ce692d5956a7b3b8c` |
| `disc_boot.chd` | `d4c275273cedf2676a27a791ea2cb9f5067d865a89dc41867c8e414ec3685653` | `29c8d9982269da1665441e215d6cf2a6e09e9f7ddae1a7882b79de971f0cdef2` |
| `disc_boot_legacy.img` | `6f2d2bba02e1aee35d4e700c6c6521616cf917c06697a822ca00950bbda87529` | `9395bef8b5d8696bdfdb68c5e7fc2e8183b4c51cdda5743eef95aa41e9a08fbd` |
| `disc_boot_legacy_ccd.manifest` | `8989311a4187fdef83a12bd13ff42ed2818591ad925c5e6647450046d18c1a03` | `1c7a3b8d382056bbb0d1794277bba1e672f94ccf0ec9c3b20cbe5df1c294c5bb` |
| `disc_boot_legacy_ecm.manifest` | `5942ba4726e000cf11e767de5d217bc2d735b64855e71e06876d7c292c45fdcd` | `cc9e39690f4fdfc740fa609d7a42bb1911d3115c27e99087cf2cd64b5f067a40` |
| `disc_boot_legacy_literal.ecm` | `e926f9c1c9063aefa45cc5fd68e30265b7d2b8a4de484d7fe5bbc9dd8961ebed` | `c638742531ab18753c3ef5b8b04830a8f0f1b62ee2598b78341f27cbe2e72e1c` |
| `disc_boot_legacy_modeled.ecm` | `cb1856393c1a6c356bcbbeae2b4b6dae9939ef9521e58ad96d1e2781ad0abe7d` | `cca2849430e22495c640edb9e67d12b4a01f40d072bb1960460c8b2fd1367c63` |
| `disc_boot_pbp.bin` | `d58823abadf3f9aea0f2d4fbc1dbb86fbce8bea0bbe8e54907d1938ad3586ec2` | `a31c34b9b65b14f4b9969da86dfe330c3a102a79022f7594ef74fd8d2a5bbaed` |
| `disc_boot_pbp_source.bin` | `d58823abadf3f9aea0f2d4fbc1dbb86fbce8bea0bbe8e54907d1938ad3586ec2` | `a31c34b9b65b14f4b9969da86dfe330c3a102a79022f7594ef74fd8d2a5bbaed` |
| `disc_boot_playlist.bin` | `b5f54269aceaa4b2da2a31d093537c072076f72e2715f28e4a6a42bfbd63e5a5` | `e0e1fa900340aa299544bffff6c1e943595ce0187999b31200aa58e370be345e` |
| `media/media.sha256` | `ffdc665a91d66a91fd7957f04ee1eab427efd7aa5edecb9d779cb66ea09515f8` | `f17d6025b6fc4e37e293f8e76347d45741bd834aa8602b5c04f5731ac8384703` |
| `media/movie.str` | `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48` | `980003e9404ec1623211c7ce35f6a6b093f168b5e2568feb23d366cb8001a07b` |
| `schwaystation-disc_boot.pbp` | `79e22cc08a4302c86819634567d836d5394780eb222fffd9a0aeae26bb8622ab` | `5208554d45f6d8db8244f0926c3d85078b96f3f4a59a9a2d03f845c4502b84bd` |

The six new playable guest/disc paths are outside the historical baseline and were byte-identical between A and B:

| New playable path | Identical A/B SHA-256 |
| --- | --- |
| `playable.exe` | `5bfc633e8913a0e2c8f3afdda4e0fceb52ea2bed8b00918be908202465ff12b7` |
| `playable/PLAY.EXE` | `5bfc633e8913a0e2c8f3afdda4e0fceb52ea2bed8b00918be908202465ff12b7` |
| `playable/SYSTEM.CNF` | `2d10c55b0ed0d98398c786d70c318e6fab56763d2d224560e785cb47e91795c9` |
| `playable/playable.bin` | `2f71a5ef4f7238b8bd7dca4552600923da8f20da4180add5e0fceb1038fd056e` |
| `playable/playable.cue` | `dce13d866b9358149f4c1ec21987ef5b741979db04388a9fcc91eb7aeb6afe92` |
| `playable/playable.xml` | `d9184ee03c2a2964b95d721c9eda71547e691a7f27da2c23336d3c413ae3a166` |

The A/B command waited for both configure/build subprocesses and then exited 2 from the comparator; the process session ended and no `parity.json` was created. The immutable historical hashes and original Ubuntu package header remain unchanged. The 8.0.3 result is reproducible, but it is not historical-byte parity and cannot be handed to Plan 04 as a passing receipt.

The first failed A/native build omitted `schwaystation-pbp-fixtures`; the target preflight confirmed it is an explicit target, and the final A/B command included both that target and `schwaystation-playable-fixture`. During an earlier incremental A completion check, CMake noticed Plan02's new `tests/fixtures/playable.xml` and reconfigured successfully. That check was run without `SCHWAYSTATION_DISC_MEDIA_DIR`, so CMake used its native media-generation path and built the pinned 7.1.1 closure again inside A/native; the incremental command exited zero. That stale tree was removed before the final run. The final 8.0.3 A/B command used an explicit `SCHWAYSTATION_DISC_MEDIA_DIR` for each build and did not rebuild or select a hidden FFmpeg toolchain; its 13 frozen-row mismatches remain a parity failure.

The failed no-ASM/no-runtime-dispatch A/B trees and their configure/build logs were preserved at `build/phase18-media-parity/attempts/attempt-noasm-8.0.3/{A,B}` before any later reproduction. The `historical/` import remains unchanged.

## Producer-configuration diagnostic

To separate source-version effects from the historical producer configuration, one synthetic PPM was encoded with the official upstream FFmpeg 8.0.1 source on Ubuntu 26.04.1 x86_64, GCC 15.2.0 (`x86_64-linux-gnu`), CMake 4.2.3 and NASM 3.01. The FFmpeg archive SHA-256 was `05ee0b03119b45c0bdb4df654b96802e909e0a752f72e4fe3794f487229e5a41`; the detached signature SHA-256 was `54ab4020bb4eb280444da74d7aabc282acf6e8500cf6feaefd9821373fa9e72c` and verified with release key fingerprint `FCF986EA15E6E293A5644F10B4322F04D67658D8`. The archive was re-hashed before extraction. A native ARM64 GNU tar 1.34 extraction into a task-named Docker volume succeeded; the extracted `configure` SHA-256 was `c4a99785591813c43258e080d86688de8cd0a4782f1d197d25aa5851411c7f00`.

The bounded x86_64 FFmpeg configure command exited zero in 36 seconds with `--disable-gpl --disable-nonfree --disable-version3 --disable-autodetect --disable-network --disable-doc --disable-debug --disable-hwaccels --enable-asm --enable-runtime-cpudetect --enable-shared --disable-static --enable-avformat --enable-avcodec --enable-avutil --enable-swresample --enable-swscale --enable-ffmpeg --enable-ffprobe --target-os=linux --arch=x86_64 --cc=gcc`. Configure reported `License: LGPL version 2.1 or later`; generated macros had GPL, nonfree and version3 disabled, runtime CPU dispatch enabled and x86 ASM enabled. `make -j2` exited zero in 654 seconds and `make install` exited zero in 2 seconds. The first post-install `ffmpeg -version` check exited 127 because it omitted the custom prefix from `LD_LIBRARY_PATH`; the corrected runtime command with `LD_LIBRARY_PATH=$FFMPEG_PREFIX/lib` passed and reported 8.0.1. No library rebuild was needed for that verifier correction.

The pinned `psxavenc` source was compiled in CMake Release mode with `-O3 -DNDEBUG -ffast-math`; configure and build exited zero in 2 and 3 seconds. The generated PPM SHA-256 was `ab135901408f7b6f286b8d320e8cc89d7e0991bd85936a394c9180fa9b9c1ed3`. Its single `movie.str` output SHA-256 was `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, an exact match to the frozen historical row and different from the 8.0.3 candidate output `980003e9404ec1623211c7ce35f6a6b093f168b5e2568feb23d366cb8001a07b`. The encoder-measurement container exited zero at 2026-12-01T10:23:43Z, with no child process remaining.

This is a one-input producer diagnostic, not 73-row parity and not evidence for Ubuntu's patched 8.0.1 source package. It shows that the historical synthetic STR bytes can be reproduced with upstream FFmpeg 8.0.1 on x86_64 when ASM/runtime dispatch and the historical `psxavenc` Release/-ffast-math build are used. The baseline, expected hashes and receipt state were not changed. The next gated candidate check keeps the official 8.0.3 pin and strict floating-point policy, enables ASM/runtime dispatch in the FFmpeg closure on native ARM64, and compares one synthetic STR to the historical hash before considering another full A/B run.

## 8.0.3 ASM/runtime-dispatch ARM64 single-input gate

The retained 8.0.3 pin was then built on the native macOS ARM64 host in the isolated `build/phase18-media-tools/asm-runtime-probe` tree using `cmake -DOUTPUT=build/phase18-media-tools/asm-runtime-probe/bin -DBUILD_ROOT=build/phase18-media-tools/asm-runtime-probe/encoder -P cmake/Psxavenc.cmake`; it exited zero. The configuration identity records archive SHA `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818`, tag `n8.0.3`, source commit `8ae0b34901ba60a802f183ee75a250a9fc3e09a5`, host `Darwin-arm64`, AppleClang `21.0.0.21000101`, target `--target-os=darwin --arch=arm64`, and strict FFmpeg flags `-fno-fast-math -ffp-contract=off`. Configure reported LGPL 2.1-or-later; the actual `config.h` has `HAVE_ARMV8=1`, `HAVE_NEON=1`, `CONFIG_RUNTIME_CPUDETECT=1`, and GPL/nonfree/version3 all zero. FFmpeg reports 8.0.3 and the pinned library versions. The pinned psxavenc was built in Release mode with its existing `-ffast-math` encoder flag; `otool -L` showed all five libraries resolve under this isolated install prefix.

The single generated PPM again measured SHA-256 `ab135901408f7b6f286b8d320e8cc89d7e0991bd85936a394c9180fa9b9c1ed3`. The ARM64 `movie.str` SHA-256 is `1731aa31a63d3269293174a296040a83ea7ce3d94409c4e3250f67d8e7be39c6`, which differs from both the frozen historical hash `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48` and the prior no-ASM 8.0.3 x86 candidate hash `980003e9404ec1623211c7ce35f6a6b093f168b5e2568feb23d366cb8001a07b`. This single-input mismatch blocks another full A/B run. No receipt was written and no historical value was changed.

## 8.0.3 ASM/runtime-dispatch x86_64 single-input gate

To separate the ARM64 result from the release/configuration choice, the same pinned upstream FFmpeg 8.0.3 archive was verified against SHA-256 `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818`, streamed into the task-named Docker build volume, and built in the isolated `schwaystation-phase18-ffmpeg-803-x86-probe` container. The host environment was Ubuntu 26.04.1 x86_64, GCC 15.2.0 (`x86_64-linux-gnu`), NASM 3.01, CMake 4.2.3 and Make 4.4.1. The extracted `configure` script SHA-256 was `495e6d5433f0c151f54d2eaac03489d2627b6d576d8493739a7e4856455bd832`.

The bounded FFmpeg configure used the same LGPL-only component set as the native helper, `--enable-asm --enable-runtime-cpudetect`, `--target-os=linux --arch=x86_64 --cc=gcc --x86asmexe=/usr/bin/nasm`, and strict flags `-fno-fast-math -ffp-contract=off`; it exited zero in 37 seconds. Configure reported LGPL 2.1-or-later. The generated configuration header confirmed `HAVE_X86ASM=1`, `CONFIG_RUNTIME_CPUDETECT=1`, and GPL/nonfree/version3 all zero. The build commands and statuses were `make -j2` (exit 0, 782 seconds) and `make install` (exit 0, 3 seconds). The runtime probe reported FFmpeg 8.0.3 with library versions `62.3.103`, `62.11.103`, `60.8.103`, `6.1.103`, and `9.1.103`. The pinned `psxavenc` CMake Release configure/build exited zero in 1 and 3 seconds; its compiler command included `-O3 -DNDEBUG -ffast-math` and linked all five FFmpeg libraries from the isolated install prefix.

The FFmpeg configure command was `./configure --disable-gpl --disable-nonfree --disable-version3 --disable-autodetect --disable-network --disable-doc --disable-debug --disable-hwaccels --enable-asm --enable-runtime-cpudetect --enable-shared --disable-static --enable-avformat --enable-avcodec --enable-avutil --enable-swresample --enable-swscale --enable-ffmpeg --enable-ffprobe --target-os=linux --arch=x86_64 --cc=gcc --x86asmexe=/usr/bin/nasm --prefix="$FFMPEG_PREFIX" --extra-cflags='-fno-fast-math -ffp-contract=off'`. The pinned encoder was configured with `cmake -S /probe/project -B "$PSXAVENC_BUILD" -DPSXAVENC_SOURCE_DIR="$PSXAVENC_SOURCE" -DPSXAVENC_GENERATED_DIR="$PSXAVENC_GENERATED" -DPSXAVENC_OUTPUT_DIR="$PSXAVENC_OUTPUT" -DPSXAVENC_FFMPEG_PREFIX="$FFMPEG_PREFIX" -DCMAKE_BUILD_TYPE=Release`; its bounded build command was `cmake --build "$PSXAVENC_BUILD" --config Release --parallel 2 --verbose`. Both exited zero. The one-input encode command was `LD_LIBRARY_PATH="$FFMPEG_PREFIX/lib" "$PSXAVENC_OUTPUT/psxavenc" -q -t strv -v v2 -s 16x16 /probe/fixture/frame.ppm /probe/fixture/movie-8.0.3-x86.str`; it exited zero.

The one generated PPM had SHA-256 `ab135901408f7b6f286b8d320e8cc89d7e0991bd85936a394c9180fa9b9c1ed3`. The resulting `movie.str` SHA-256 was `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, matching the frozen historical STR hash. The container exited zero at `2026-12-01T10:58:26Z`; the bounded build and encoder command completed, and no child process remained. This is a one-input diagnostic only. Together with the mismatching ARM64 output, it shows this configuration does not yet establish cross-architecture identical bytes, so no full A/B run or parity receipt was produced.

## Fixed-point encoder prototype result

A separate disposable copy of the pinned `psxavenc` source was used to evaluate whether its existing fixed-point DCT path could remove the host-dependent output difference. The prototype enabled the existing `dct_scale_table`, `transform_dct_block`, and corresponding call site in `psxavenc/mdec.c` (prototype file SHA-256 `c2ae00bc348f55919807464c7cdac965efbbce8c5df5d1cf0e3dc0badf8c6878`). On the same generated PPM SHA-256 `ab135901408f7b6f286b8d320e8cc89d7e0991bd85936a394c9180fa9b9c1ed3`, the CMake Release configure exited zero in 13.6 seconds, the build exited zero, and one PPM encode exited zero. The resulting `movie.str` SHA-256 was `c844b64da5b31e8308dfabe4cb74f608c5187fafe979639b554f5f29f44c190f`, not the historical `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`. This prototype is a negative result; it does not alter the pinned encoder source or justify a source patch.

## 8.0.3 x86_64/ARM64 transform-stage comparison

The earlier x86 probe's disposable toolchain and outputs had been removed before this comparison was requested, so the pinned source closure was rehydrated in a new task-named x86_64 Ubuntu 26.04 container and Docker volume. The archive was re-hashed immediately before extraction (`6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818`); host `xz -dc` streamed it through native ARM64 Ubuntu GNU tar into the task volume, and the pipeline exited zero. The extracted `configure` script hash was `495e6d5433f0c151f54d2eaac03489d2627b6d576d8493739a7e4856455bd832`. The x86 image package setup used `apt-get update` and `apt-get install -y gcc make binutils libc6-dev ca-certificates cmake curl gnupg nasm pkg-config python3`; both commands exited zero. Tool identities were Ubuntu 26.04.1 x86_64, GCC 15.2.0 (`x86_64-linux-gnu`), NASM 3.01, CMake 4.2.3, and GNU Make 4.4.1.

The x86 FFmpeg configure used the same LGPL-only options and strict floating-point flags documented above, plus `--target-os=linux --arch=x86_64 --cc=gcc --x86asmexe=/usr/bin/nasm`. It exited zero in 37 seconds and reported LGPL 2.1-or-later. The config header had `HAVE_X86ASM=1`, `CONFIG_RUNTIME_CPUDETECT=1`, `CONFIG_GPL=0`, `CONFIG_NONFREE=0`, and `CONFIG_VERSION3=0`. The bounded commands `make -j2` (exit 0, 699 seconds with a 1,200-second timeout) and `make install` (exit 0, 16 seconds) completed. `ffmpeg -version` reported 8.0.3 and pkg-config reported the pinned library versions `62.3.103`, `62.11.103`, `60.8.103`, `6.1.103`, and `9.1.103`.

Two disposable copies of the pinned `psxavenc` source were instrumented with `SCHWAYSTATION_PHASE18_DIAGNOSTICS`; the production source and build roots were not changed. The capture writes the exact contiguous NV21 bytes immediately after `sws_scale` and writes each 64-element `int16_t` block immediately after `AVDCT->fdct`. The ARM copy was built with AppleClang `21.0.0.21000101` against the retained ARM64 FFmpeg 8.0.3 ASM/runtime closure; CMake configure/build exited zero. The x86 copy was built in Release mode against the newly built x86 FFmpeg closure; CMake configure exited zero in 8 seconds and build exited zero in 18 seconds. The same generated 16x16 PPM (SHA-256 `ab135901408f7b6f286b8d320e8cc89d7e0991bd85936a394c9180fa9b9c1ed3`) was encoded once on each host. Both encode commands exited zero; x86 `movie.str` matched the frozen historical hash `f2816ee491b599dfc9eb33bb6b9ac8338b96f72e3e2acff013100c7501fb3e48`, while ARM64 produced `1731aa31a63d3269293174a296040a83ea7ce3d94409c4e3250f67d8e7be39c6`.

The ARM diagnostic encoder used this isolated Release build command pair (both exit 0): `env PKG_CONFIG_PATH=$PWD/build/phase18-media-tools/asm-runtime-probe/encoder/ffmpeg/install/lib/pkgconfig timeout --signal=TERM --kill-after=10 180 cmake -S build/phase18-x86-intermediate-probe/arm -B build/phase18-x86-intermediate-probe/arm/build -DPSXAVENC_SOURCE_DIR=$PWD/build/phase18-x86-intermediate-probe/arm/source/psxavenc -DPSXAVENC_GENERATED_DIR=$PWD/build/phase18-x86-intermediate-probe/arm -DPSXAVENC_OUTPUT_DIR=$PWD/build/phase18-x86-intermediate-probe/arm/bin -DCMAKE_BUILD_TYPE=Release`, then `timeout --signal=TERM --kill-after=10 180 cmake --build build/phase18-x86-intermediate-probe/arm/build --config Release --parallel 2 --verbose`. The x86 diagnostic encoder used `PKG_CONFIG_PATH=/tmp/phase18-x86-intermediate-probe/install/lib/pkgconfig timeout --signal=TERM --kill-after=10 120 cmake -S /probe/x86 -B /tmp/phase18-x86-intermediate-probe/psxavenc/build -DPSXAVENC_SOURCE_DIR=/probe/x86/source/psxavenc -DPSXAVENC_GENERATED_DIR=/probe/x86 -DPSXAVENC_OUTPUT_DIR=/tmp/phase18-x86-intermediate-probe/psxavenc/bin -DCMAKE_BUILD_TYPE=Release` (exit 0, 8 seconds), then `timeout --signal=TERM --kill-after=10 180 cmake --build /tmp/phase18-x86-intermediate-probe/psxavenc/build --config Release --parallel 2 --verbose` (exit 0, 18 seconds). Both copies received `-O3 -DNDEBUG -ffast-math` and the temporary diagnostic define.

The ARM one-frame command was `env DYLD_LIBRARY_PATH=$PWD/build/phase18-media-tools/asm-runtime-probe/encoder/ffmpeg/install/lib SCHWAYSTATION_PHASE18_DIAG_DIR=$PWD/build/phase18-x86-intermediate-probe/arm/diag timeout --signal=TERM --kill-after=10 120 build/phase18-x86-intermediate-probe/arm/bin/psxavenc -q -t strv -v v2 -s 16x16 build/phase18-x86-intermediate-probe/frame.ppm build/phase18-x86-intermediate-probe/arm/movie.str` (exit 0). The x86 command was `LD_LIBRARY_PATH=/tmp/phase18-x86-intermediate-probe/install/lib SCHWAYSTATION_PHASE18_DIAG_DIR=/probe/x86/diag timeout --signal=TERM --kill-after=10 120 /tmp/phase18-x86-intermediate-probe/psxavenc/bin/psxavenc -q -t strv -v v2 -s 16x16 /probe/frame.ppm /probe/x86/movie.str` (exit 0). `cmp -s` returned zero for NV21 and one for each FDCT block; `cmp -l | wc -l` reported the differing-byte counts in the table.

The intermediate byte comparison is decisive: the two 384-byte NV21 files were byte-identical (`cmp` exit 0, SHA-256 `ffad9bd19e2c59d318c086c408706ee82b209bf923d072a72dfdf6d63bc5695e`). All six 128-byte FDCT arrays differed:

| Block order | x86_64 FDCT SHA-256 | ARM64 FDCT SHA-256 | Differing bytes |
| --- | --- | --- | ---: |
| Cr | `ab518d11d614f42e24a8ba3e31cc7a793e0f86bb441beabaea1d52a6ebb5ac7b` | `0a2b15a1aa72c61ebac3fa15372ed16751f108a804e1491b2870a7e66376016c` | 28 |
| Cb | `9829d956916f51fda26646f4898aaa0543020610484ba8fc109f51c1c6f82634` | `005f02cb48826f945e91b48d6037385f930411d029fd07930d4f5fac2de86bf4` | 28 |
| Y1 | `25aa5ff1fe9cdc7b1d4e0bd9cc057538fb8ff7ce2184629a32862f330cd4b3f8` | `3015c0cd27d10a01b3bb0338c15408b1265f63bfb6f5734863081eb9b410e432` | 20 |
| Y2 | `b6ec754ec89046ffb421c8d6502ac5904227095a2930f1cf4895d6e01f275878` | `c5b20753f876667bae0ac249d25cff38da860b68a43d9d54dea40700b3bae8b3` | 25 |
| Y3 | `e7562f5be81317b4a2114c6b6f4dcff66d722037133cf59559e130bd7e36c078` | `b47b66cc8a09c5c7bcf8ce40dbc13e480c0e3c7abb973fa997510b4d1969ff51` | 30 |
| Y4 | `31a6ad73aa8b15cbbd6db2b81ef41a539eec65a4f1066193c69241424d7ee97b` | `f5f3afd58dfcf8bc83368341ec2afccd404ba4c6fb19063a810e21fe57e310e6` | 20 |

Thus RGB-to-NV21 conversion is not the mismatch source for this frame; the first differing data is the FFmpeg AVDCT transform. Read-only inspection of pinned FFmpeg 8.0.3 dispatch code showed x86 selects `ff_fdct_sse2` ([x86 dispatcher](https://github.com/FFmpeg/FFmpeg/blob/n8.0.3/libavcodec/x86/fdctdsp_init.c), [AP-922 transform](https://github.com/FFmpeg/FFmpeg/blob/n8.0.3/libavcodec/x86/fdct.c)); ARM64 selects `ff_fdct_neon` ([ARM64 dispatcher](https://github.com/FFmpeg/FFmpeg/blob/n8.0.3/libavcodec/aarch64/fdctdsp_init_aarch64.c), [NEON/IJG transform](https://github.com/FFmpeg/FFmpeg/blob/n8.0.3/libavcodec/aarch64/fdctdsp_neon.S)). The generic scalar output is also different. FFmpeg's LGPL transform source cannot be copied into this project under its permissive-seed rule. The disposable fixed-point MDEC prototype also failed to reproduce the historical hash, so it is not a ready replacement. The next candidate is an x86_64 media tool build and execution under Rosetta/QEMU on ARM hosts, to preserve the historical x86 FDCT output without copying FFmpeg code; no result is claimed yet. Once that candidate matches the six x86 coefficient arrays and the historical single-frame STR hash on each ARM host, full A/B can be reconsidered. No production encoder change, full A/B rerun, parity receipt, or historical hash update was made. The x86 build process exited successfully before cleanup; no build child remained. After recording the hashes and commands, the task-named x86 container and extraction containers, task Docker volume, and diagnostic scratch tree were removed; preexisting Ubuntu base images were left intact.


## macOS ARM Rosetta parity attempt

A disposable x86_64 FFmpeg 8.0.3/psxavenc build on the macOS ARM host used Rosetta and the inline SSE2 transform (`HAVE_SSE2_INLINE=1`, `--arch=x86_64`, `--disable-x86asm`). The full command used the same 73-row immutable baseline and independent A/B fixture builds as Plan 03:

```sh
DYLD_LIBRARY_PATH=build/phase18-media-tools/rosetta-probe/install/lib \
  python3 tests/fixtures/media_generator.py tools/gen_disc.py \
  --reproduce --encoder build/phase18-media-tools/rosetta-probe/bin/psxavenc \
  --baseline tests/built/media-expected.txt \
  --work-root build/phase18-media-parity \
  --receipt build/phase18-media-parity/parity.json
```

The written receipt reported 73 expected rows and `a_equals_b`, `a_equals_baseline`, and `b_equals_baseline` all true. The subprocess exited 1 after writing it because final JSON reporting combined a relative receipt path with the absolute repository root. The path handling is fixed in `tests/fixtures/media_generator.py`. A later receipt-verification attempt exited 2 because the source fingerprint no longer matched. Preserve the A/B trees and receipt under `build/phase18-media-parity/attempts/attempt-rosetta-before-helper-fingerprint/` as diagnostic evidence only; this is not a clean command pass or final receipt. Plan 09 verifies the reusable x86_64 path, and Plan 03 must produce a fresh zero-exit A/B receipt plus zero-exit `--verify-receipt` after source edits stabilize.

## Plan 03 final x86_64 Rosetta parity

The first Plan 03 FFmpeg build exited 1 because a previously configured ARM64 FFmpeg source tree retained ARM64 object files after its target identity changed to x86_64. `cmake/FixtureMediaToolchain.cmake` now treats a stale or missing source/configuration identity as requiring removal of only that source tree, install prefix, and nested build directory, followed by re-extraction from the archive whose digest was just verified. The pinned archive and task build logs remain intact. The reviewed retry exited zero and rebuilt `psxavenc` against FFmpeg 8.0.3.

The immutable baseline import command exited zero and authenticated run 46444103198, attempt 1, head `18b6ba0eb98f6a478a7b5035abf7f78b0bd78fb5`, artifact `hashes-linux-x64`, artifact ID `15392130194`, and archive SHA-256 `7b9b431d77169972d3bb0b9e9ece867bc6f5f9f195ff2c2ab3adb21e92c75b7d`. The raw `hashes.txt` digest is `964aaf2c1032d9a4f4a1b984cc98d0d818bdfba7f77381b5fee109f3f525ef16`; its projection remains 73 rows in `tests/built/media-expected.txt`. GitHub's producer log identifies `ubuntu-26.04` image version `20261122.9.1`, Ubuntu 26.04.1 LTS, and the historical Ubuntu FFmpeg package `7:8.0.1-3ubuntu2`. No media or other binary payload was imported.

The Plan 09 x86_64 encoder check exited zero with FFmpeg 8.0.3 and encoder fingerprint `9582aa6c68baf5ec9cbfe2ba995c6b7536c9bf163e5170b47da3babd8790f913`. Its FFmpeg configuration identity records archive SHA-256 `6136812ea6d4e68bdba27e33c2a94382711cdf4f8602ffef056ff792bd6f9818`, signed source tag `n8.0.3`, commit `8ae0b34901ba60a802f183ee75a250a9fc3e09a5`, host `Darwin-arm64`, AppleClang `21.0.0.21000101`, target `x86_64`, `--disable-x86asm`, inline SSE2 and the LGPL-only component configuration above. The tool executes through Rosetta.

The retained `--reproduce` command above exited zero after two independent generations and fixture configure/builds. Both A and B produced XA=7056 frames, CD-DA=4704 frames and STR=1 frame; both built the six fixture targets independently. All 73 historical rows matched byte-for-byte between A and B and matched the unchanged historical baseline. The six newly playable paths have no historical row and matched between A and B. Receipt `build/phase18-media-parity/parity.json` reports `a_equals_b`, `a_equals_baseline`, `b_equals_baseline`, and `playable_guest_a_b_equal` true. Its baseline fingerprint is `e1e2c98db39a3484e7ac9f5c36f2c9631bb3c3bc6c5a22f8142f49b36d6f7139`; final source fingerprint is `961aa96ec95fc4614ebb352c2895ca172240cd26a8900562a0ee2c5f39c6244b`.

The cache regression is registered as `fixtures.media_toolchain.identity_cache` in the sorted fixture inventory. Its first CMake configure correctly rejected the missing inventory row; after the row was added, `cmake --preset ci` exited zero and `ctest --test-dir build/ci -R '^fixtures.media_toolchain.identity_cache$' --output-on-failure` exited zero (1/1). `LC_ALL=C sort -c tests/fixtures/inventory.txt` also exited zero. The separate `--verify-receipt` command exited zero after recomputing provenance, source/configuration/encoder fingerprints and A/B contents. `python3 tests/fixtures/media_generator.py tools/gen_disc.py` exited zero with 9/9 checks, and `git diff --check origin/main` exited zero. This is the final Plan 03 local parity result; earlier failed candidates and the stale-fingerprint receipt above remain diagnostic history only. The authenticated artifact and full receipt remain in the task-owned `build/phase18-media-parity/` tree for Plan 04 to revalidate before hosted routing changes.

## Plan 04 source-created CI inputs (2026-12-01)

The Plan 03 receipt was revalidated before any Plan 04 routing edit. Its command was:

```sh
python3 tests/fixtures/media_generator.py tools/gen_disc.py --verify-receipt \
  --encoder build/phase18-media-tools/bin/psxavenc \
  --baseline tests/built/media-expected.txt \
  --work-root build/phase18-media-parity \
  --receipt build/phase18-media-parity/parity.json
```

It exited 0. Plan 04 then added a frozen-media hash comparison and the `fixtures.disc.media_reproducible` CTest. Those tracked inputs change the receipt's source fingerprint, so the final Plan 04 record below uses a fresh A/B run and receipt after those edits.

| Job | Firmware source | Media source and destination |
|---|---|---|
| `openbios` | Builds pinned nugget OpenBIOS with the pinned GCC, checks both expected digests, and saves only `openbios.bin` and `openbios-fast.bin` under one exact cache key. | None. |
| `build` × 6 | Restores only the current repository/run/attempt/source/pin key, copies the two checked ROMs to `build/<preset>/openbios/`, then checks both digests again. | `tools/build-fixture-media.sh` builds pinned x86_64 FFmpeg 8.0.3/psxavenc, generates into `build/<preset>/disc-media/`, checks the LGPL-only encoder identity, all four frozen media hashes and authored source counts. Linux ARM installs the x86_64 cross compiler and qemu-user and uses the explicit `/usr/x86_64-linux-gnu` QEMU sysroot. Windows x64 and ARM use the image NASM/YASM when present or the SHA-pinned official NASM 3.02 archive. |
| `asan`, both `be32` shards, `wasm32` | Restores, copies to that job's CMake binary directory and rechecks both ROMs. | Each runs the same helper into its own job-local `build/<job>/disc-media/` before any CMake configure. |
| `retroarch` | Restores, copies to `build/ci/openbios/` and rechecks both ROMs. | Builds and verifies its own media in `build/ci/disc-media/`; builds the RetroArch guests and owned discs locally. |

Only the Linux x64 build leg imports the authenticated historical text artifact, using the workflow token and the build job's `actions: read` permission. It runs `fixtures.disc.media_reproducible` without a skip code. The other five matrix legs run the same registered CTest, whose runner gate exits 77 before import or A/B build and whose CTest property records the expected skip. All six still run the media generator and compare their four generated media files against the frozen hashes before configure.

Media, guest images, screenshots, BSV movies and raw RetroArch logs remain in per-job build storage. Product archives, named hash files and existing text test reports retain their existing narrow artifact routes. The fixture guest artifact and RetroArch capture/log artifacts have been removed. `act pull_request --dryrun` checks only route expansion: it does not establish the hosted macOS DMG/Metal runtime, Windows/ARM tool execution, Actions cache service, historical artifact permission or byte equality. The first changed-head hosted run must record CTest `Passed` on `ubuntu-26.04` and `Skipped` on the other five matrix legs; no JUnit artifact is added solely for that observation.


The generic JUnit inventory gate still runs on each platform. It permits a skip only for the exact media-parity test name on non-parity build lanes, BE32 and WASI; the Ubuntu x64 build check receives no allowlist. The existing workflow route regression now asserts that `matrix.runner != 'ubuntu-26.04'` guards the allowlist, so an unconditional exception cannot pass the gate.

## Plan 04 local validation (2026-12-01)

The fresh parity reproduction exited 0 in 44 seconds, with `a_equals_b`, `a_equals_baseline`, `b_equals_baseline` and `playable_guest_a_b_equal` true across all 73 historical rows. `--verify-receipt` exited 0 with baseline fingerprint `e1e2c98db39a3484e7ac9f5c36f2c9631bb3c3bc6c5a22f8142f49b36d6f7139`, encoder fingerprint `9582aa6c68baf5ec9cbfe2ba995c6b7536c9bf163e5170b47da3babd8790f913`, and current source fingerprint `f81430f662a12590bec01a41e97d96e9f15487c886af5b5b14dea226360cecc1`. The earlier pre-edit A/B tree was retained temporarily during this refresh; only the current receipt is needed for the next phase.

`python3 tests/fixtures/media_generator.py tools/gen_disc.py` passed 10/10 checks. `tools/build-fixture-media.sh build/phase18-media-tools build/ci/disc-media` reused the already verified pinned FFmpeg closure, exited 0 in under one second, and generated XA=7056, CD-DA=4704 and STR=1 source units. The four generated media hashes match `tests/built/media-expected.txt`. The `ci` preset configured and built the fixture, owned-disc and playable-disc targets successfully. The focused CTest selector passed 10 tests and reported the assigned parity test as one intentional skip (11 selected; 49.24 seconds total).

`cmake --workflow --preset hygiene` passed all 24 tests in 53.07 seconds. After tightening the skip-condition regression, `policy.gate_budget` and `policy.media_registration` passed again. The repository-check inventory is exactly 4,703 lines, within the Phase 18 ceiling; action-pin, timeout, sorted-inventory, route, JUnit skip, output-path traversal and `git diff --check origin/main` preflights passed. `act pull_request --dryrun` exited 0 with explicit task-scoped cache and matrix platform mappings. It verifies workflow routing only; no hosted build, Actions cache service, historical artifact permission or cross-platform media execution has run in Plan 04. The required six-lane `Passed`/`Skipped` log evidence is deferred to Plan 05's first changed-head run.

## December 4 hosted RetroArch decoder correction

The first combined hosted game run, [PR CI run 47237940257](https://github.com/szTheory/schwaystation/actions/runs/47237940257), passed local fixture construction and the frozen media hashes on macOS arm64, then failed before either game session. The `Runner references for selected game frames` step passed a runner PNG to the pinned FFmpeg build and received `Error opening output file ... Invalid argument`. Its configuration used `--disable-everything` and enabled only `ffv1,pcm_s16le,ppm` decoders; it had no PNG decoder because the PNG decoder depends on zlib, which this intentionally minimal build excludes. FFmpeg's image2 demuxer and BMP encoder were enabled. The candidate input frame/sample mapping was not measured by this run.

Local inspection confirmed that the runner emits the authored game's 256x240 frames while the pinned recorder writes 320x240. The recorder path in RetroArch 1.22.2 scales through FFmpeg's point scaler when it expands that frame (`record/drivers/record_ffmpeg.c`, `ffmpeg_scale_input`); it does not change the runner PNG's dimensions. The host comparison now converts runner PNGs to BMP with `sips`, then uses the same pinned FFmpeg build and `scale=320:240:flags=neighbor` for the 320x240 reference. Shifted-control PNG metadata is removed before its BMP conversion to keep color-profile changes from becoming a false positive. The minimal FFmpeg closure adds its BMP decoder and checks that the built runtime actually lists it; it still has no PNG decoder or zlib requirement. These paths are protected by the existing RetroArch CTest control and workflow preflights.

`tools/build-fixture-media.sh build/phase18-media-tools build/ci/disc-media` exited 0. Its checked FFmpeg 8.0.3 runtime listed the BMP decoder and generated XA=7056, CD-DA=4704 and STR=1 frames. `python3 tests/fixtures/media_generator.py tools/gen_disc.py` passed 16/16 checks. The focused `fixtures.media_toolchain.identity_cache` and `fixtures.retroarch.capture_config` CTest selector passed 2/2; `cmake -DCASE=spu_registration -DROOT=. -P tests/cmake/workflows.cmake`, the 4,809-line check and sorted fixture inventory check exited 0.

The fresh `--reproduce` command above exited 0: all 73 frozen rows matched A, B and the immutable historical baseline, and the six playable guest paths matched between A and B. The fresh `--verify-receipt` command exited 0 with baseline fingerprint `e1e2c98db39a3484e7ac9f5c36f2c9631bb3c3bc6c5a22f8142f49b36d6f7139`, encoder fingerprint `ebf5818daf0fdf4542259523232f82dbaeec2cc656221cfeac7c61493266633a` and source fingerprint `7ebb0581e98304c0d131a37c75db258443668b2c00e26d833653d5ca8116a930`.

The two action-equivalent runner captures at frames 601 and 1201 exited 0 through `sips` BMP conversion and pinned FFmpeg `scale=320:240:flags=neighbor`. `verify.py compare` accepted both 320x240 frames, and `verify.py distinct` confirmed they differ. The task's `/private/tmp/schwaystation-phase18-runner-normalize` directory was removed and verified absent. This validates the local transform and BMP decoder; actual comparison against the hosted recorder frames and the input edge/sample mapping still require the replacement pinned RetroArch CI run.
