# Provenance

How code, data and hardware facts enter schwaystation, which upstream files may seed it, and which notices that
creates. Written on 2026-10-19, before any emulator code exists, so it governs the whole history. People and AI
assistants follow it for every commit. [ASSET_POLICY.md](ASSET_POLICY.md) covers BIOS, disc, executable, card and
fixture bytes; `THIRD-PARTY-NOTICES.md` (created with the first vendored file) holds the notices this file
requires. `[PV.NN]` IDs resolve in section 10.

| Question | Section |
|---|---|
| May this code, table or fact enter? | 1 |
| Is this upstream file usable at its pin? | 2, 3 |
| What seeds each module, and how is the seed retired? | 4 |
| What must a derived file, the notices file and each release zip contain? | 5 |
| Which projects are never opened, and why? | 6 |
| psx-spx, Sony documents, databases, measured constants | 7 |
| Which files are vendored unmodified? | 8 |

## 1. Rules
- **Licence.** schwaystation is MIT ([LICENSE](LICENSE)). Inbound code or data must be MIT, BSD-2/3-Clause, ISC,
  Zlib, BSL-1.0, Unlicense, CC0-1.0 or public domain *at the exact commit cited*. Read the repository licence
  **and** the file's own header at that pin. Licences change and repositories mix: DuckStation went GPL-3 to
  PolyForm to CC BY-NC-ND within two weeks of 2024 [PV.08]; MAME is GPL-2.0 as a whole with BSD-3 device files
  and a GPL-2 PlayStation driver beside them [PV.03]; PCSX-Redux is GPL-2 while its `nugget` submodule, which
  holds OpenBIOS and the tests, is MIT [PV.02]; ps1-tests is MIT but its executables carry MPL-2.0 `libpsn00b`
  bytes [PV.05].
- **Facts** (addresses, timings, measured values, test expectations) enter in this project's own words, with a
  citation giving source, tier and pin. Facts are free to use; prose, code, tables and file structure are not.
- **Permissive expression enters only through section 4.** Code, tables, comments, names or structure from
  another project are copied or ported only as a section 4 seed: one module, with its notice (section 5), a
  replacement trigger and a parity proof. Other permissive sources are read to learn from; the behaviour is then
  written from documentation and shown by a test.
- **Copyleft, non-commercial and unlicensed source stays closed.** GPL/LGPL source, source under a
  non-commercial licence (DuckStation) and source with no stated licence (PeterLemon/PSX, simias psx-guide and
  psx-hardware-tests) is never read past its licence header, never pasted into an assistant's context and never
  kept in the workspace (no clones, no vendored copies, no "reference" folders). Its documentation, changelogs,
  issue trackers, commit metadata and released binaries may be used; the binaries run only as oracles.
- **Suspect constants.** A constant, table or name that the cited sources do not explain is suspect. It is
  re-derived from a cited source, or removed, before it merges. A table copied verbatim from an MIT, ISC or BSD
  file is expression and becomes a section 4 seed.
- **AI assistance is disclosed** in a co-author trailer or the PR description. An assistant writes from
  documentation, this repository and test results, and is never asked to port, translate or reproduce code
  outside section 4. Why: in 2026 an AI-assisted MIT emulator was found to contain GPL code ported from emulators
  kept in its workspace and had to relicense [PV.11].
- **Firmware and game bytes never enter** (section 6, ASSET_POLICY.md), whatever licence the file that carries
  them claims: no Sony BIOS, no PsyQ `licensea.dat`, no SCEx string, no logo sectors, no retail disc sectors.
- **Pins are public** (AGENTS rule 12): every pin below answered 200 from the GitHub commits API on 2026-10-19,
  except where section 3 says otherwise.

## 2. Upstream audit (LICENSE and file headers read at the pin, 2026-10-19)
| Repository @ pin | LICENSE at the pin | Per-file headers checked | What may be used |
|---|---|---|---|
| ares-emulator/ares `9408cb43d494` (v148) [PV.01] | root `LICENSE`: ISC, "ares team, Near et al", 2004 to 2025, followed by bundled libraries' notices (GitHub reports NOASSERTION for that reason) | source files carry no per-file header; `ares/ps1/*` and `ares/component/processor/*` listed | ISC: `ares/ps1/{cpu,gpu,spu,disc,dma,mdec,memory,interrupt,timer,peripheral,system}/**`; nothing under `thirdparty/` |
| pcsx-redux/nugget `9db6d88d23c4` [PV.02] | `LICENSE`: MIT, "PCSX-Redux authors", 2019 | `openbios/main/main.c`, `openbios/kernel/{events,alloc}.c`, `tests/*` headers: MIT 2019 to 2025 | MIT: `openbios/**` (the OpenBIOS kernel and shell), `tests/**` (the hardware-farm tests, libcester, support runtime), `common.mk`, `psyqo/**`; PCSX-Redux's own GPL-2 tree is not part of this submodule and is never opened |
| mamedev/mame `96df6a708bdd` [PV.03] | `COPYING`: GPL-2.0 for the whole | `src/devices/cpu/psx/{psx,gte,dma,irq,rcnt,sio,mdec}.cpp`: `license:BSD-3-Clause` (smf); `src/devices/video/psx.cpp`: BSD-3 (smf); `src/devices/sound/spu.cpp`: BSD-3 (pSXAuthor, R. Belmont); `src/devices/bus/psx/{ctlrport,analogue,memcard,multitap}.cpp`: BSD-3 (Carl et al.); `src/mame/sony/psxcd.cpp`: BSD-3 (smf, R. Belmont, pSXAuthor, Carl); **`src/mame/sony/psx.cpp`: `license:GPL-2.0+`** | BSD-3: exactly the files named, each header re-read before it is opened again; the driver `src/mame/sony/psx.cpp` is never opened (its ROM declarations were listed by name only) |
| JaCzekanski/ps1-tests `f727802fead1`; release `build-158` [PV.05] | `LICENSE`: MIT 2020 | `common/test.c` has no header; `gte/test-all/tests.c` is generated data; `spu/memory-transfer/{Makefile,main.cpp}` have no per-file notice and are covered by the repository MIT licence | MIT: sources, `vram.png` references, `psx.log` hardware logs, the GTE case table; the built executables contain MPL-2.0 `libpsn00b` and libgcc bytes and are fetch-only (ASSET_POLICY 2). Explicit exclusion: never fetch, open, retain or use `common/dma.hpp`, which was identified as copied from GPL-2 Avocado. |
| SingleStepTests/r3000 `51e227447d0b` [PV.06] | `LICENSE`: MIT 2025 | `transcode_json.py`, README | MIT: the `v1/*.json.bin` vectors (data) and the documented binary layout; generated from an ISC ares fork, so they are T3 evidence |
| rtissera/libchdr `47d794151b2b64f6aba60304e6480f4f5a2bc24b` (master; v0.3.0 is `93d8c239ff0d`) [PV.07] | `LICENSE.txt`: BSD-3-Clause, Romain Tisserand; `include/libchdr/chd.h`: BSD-3-Clause, Aaron Giles | `deps/lzma-26.02`: public domain; `deps/miniz-3.1.2`: Unlicense/public domain in source header; `deps/zstd-1.5.7/zstddeclib.c`: BSD-3-Clause selected from the dual-license header and upstream `v1.5.7` LICENSE; `include/dr_libs/dr_flac.h`: public domain selected from its dual-license grant | Exact archive SHA-256 `d2f1756ba5dced374ea1288943fecee92fcab2351ea99add5c726e42d3561957`; static C closure behind opt-in `SCHWAYSTATION_CHD` (v2.0); each separate holder and bundled license is recorded for the notices task |
| richgel999/miniz `77d0dce8627735138c51770d1799a1ef48f2117d` (v3.1.2) [PV.21] | root `LICENSE`: MIT, RAD Game Tools, Valve Software, Rich Geldreich and Tenacious Software LLC; `miniz_tinfl.c` repeats the MIT notice | selected modular files have no SPDX identifiers; upstream `miniz.h` has conflicting stale Unlicense wording and is excluded | MIT: only `miniz_tinfl.c`, `miniz_tinfl.h` and `miniz_common.h`, with exact hashes in section 8; the full grant is retained in `THIRD-PARTY-NOTICES.md` |
| RetroAchievements/rcheevos `dfdc64ea035c` (v12.5.0 is the latest tag) [PV.09] | `LICENSE`: MIT | `src/hash/rc_hash_disc.c`, `src/runtime/rc_consoleinfo.c`, `include/rc_consoles.h` | MIT: `rc_hash_disc.c` vendored into a CTest that checks `--probe`'s MD5; the memory map and hash rule as facts |
| libretro/libretro-common `a3194c18ba65` [PV.10] | per-file: `include/libretro.h` header licenses it MIT, "The RetroArch team" | the header itself | MIT: `libretro.h` vendored unmodified (section 8) |
| szTheory/cogmaster `f09ac97096ac` (v0.1.0, its released phase 1); szTheory/muhtari `d698364b180d` (v0.2.0) [PV.12] | MIT; every commit by the owner's account or its release bot | `PROVENANCE.md`, `THIRD-PARTY-NOTICES.md`, git authors | all of it except their third-party files (`libretro.h`, vectors, the a7800 palette) and their consoles' facts; muhtari's local checkout SHA `ecbe7f52aa37` is not public and is never a pin |
| Kingcom/armips `62adab4ef30d` [PV.13] | `LICENSE.txt`: MIT 2009 to 2020 | tarball SHA-256 `f7a65102febb4811a336a06e6d93c7e84cc86548182d54e1b1b4e2bffe562f56`; at the pin only `ext/filesystem` (`3f1c185ab414`) is a submodule and the build does not fetch it (std::filesystem is on); `ext/tinyformat` (tree `6175527d738c`) is vendored in the tarball | as a tool: its output is ours; `.psx` instruction set, `hi()`/`lo()`, `.sym` |
| Lameguy64/mkpsxiso v2.30: tag object `b6f9a25c8a96`, commit `54fb1644ed87` [PV.14] | `LICENSE.md`: GPL-2.0; bundles tinyxml2, miniaudio, FLAC | tag tarball SHA-256 `b44778180d239a586c13762322a1f4b9692c787db8772790ddd2fa255a75d9e0`; release zips pinned in PSXDEV-EXTRACTS 4 | as a tool only, run in CI, never vendored; the GPL covers the tool, the image is ours; the `<license file>` feature is never used |
| Lameguy64/PSn00bSDK `5d9aa2d3dfc7`, release v0.24 [PV.15] | `LICENSE.md`: core MPL-2.0; mkpsxiso GPL-2+; the bundled `mipsel-none-elf` GCC 12.3.0 is GPL-3 with the runtime exception | `doc/toolchain.md`, `LICENSE.md` | headers and facts; GCC as a tool for OpenBIOS and the nugget tests only; `libpsn00b` is never linked into an own fixture |
| libretro/libretro-database `12c21cf79f1e` [PV.16] | `LICENSE`: CC BY-SA 4.0 | `dat/System.dat` L498 to L519 (20 PS1 BIOS rows plus the PSP and PS3 images), `metadat/redump/Sony - PlayStation.dat` header | digests as facts (ASSET_POLICY 4); the pinned DAT is counted locally and only its aggregate totals and sparse ledger rows are retained, with attribution; no bulk redistribution |
| psx-spx/psx-spx.github.io `6d7d1bc106a7` (`stable`) [PV.17] | no licence; README: not clean-room, relies on fair use | n/a | facts in our own words with a citation; paraphrase only (section 7) |
| spicyjpeg/psxavenc `bdc24e897ed0` [PV.18] | Zlib | repository metadata | as a tool for fixture XA and STR streams; output is ours |
| FFmpeg `n7.1.1` signed tag object `a1328e68877e12ab5a6e5d92a84aefa566783ea5`, source commit `db69d06eeeab4f46da15030a80d539efb4503ca8` [PV.22] | LGPL-2.1-or-later; GPL-covered parts are optional | official release archive SHA-256 `733984395e0dbbe5c046abda2dc49a5544e7e0e1e2366bba849222ae9e3a03b1`; built with GPL, nonfree and version-3 features disabled | native build-only dependency for psxavenc; the libraries and executable are never linked into a shipped target or release archive |
| danifunker/libchdman-rs `7f71bdf3d4099dc38bded49c6745e453005d6e41` [PV.20] | root `LICENSE`: BSD-3-Clause; MAME CHD sources carry per-file BSD-3-Clause/public-domain headers; bundled codec notices are enumerated in `.planning/phases/09-chd-disc-images/09-GENERATOR-AUDIT.md` | exact source archive SHA-256 `7346f16486f114af808c6b361228ce9c816156bfd910c8ca8f7727a21d2b6a89`; embedded MAME base commit `f34f02505e32c1993c6a782b6814232cbfc74e36`; build-only C/C++ fixture tool, no Rust/Cargo or prebuilt archive |

## 3. How the audit was done
Every row in section 2 was checked on 2026-10-19 with `gh api repos/<owner>/<repo>/contents/<path>?ref=<pin>`
(raw media type) for the LICENSE file and for at least one source file header per directory that may be opened,
and with `gh api repos/<owner>/<repo>/commits/<pin>` to prove the pin is public. Tarballs and release zips were
downloaded once and hashed with `shasum -a 256`; the digests are in PSXDEV-EXTRACTS 4 and `pins.txt`. The
preparation files that first read each repository record what they opened and what they did not (PSX-SYSTEM
"Licence checks at pin", PSX-SPU-CDROM-AND-MDEC 0, PSX-ECOSYSTEM-AND-USERS 1.1, PSXDEV-EXTRACTS 3 and 8).
Two findings corrected the owner's brief: Avocado (`d7fcf9060ac7`) and Rustation (`5e650b949d6e`) are GPL-2 at
their pins, not MIT, and the simias psx-guide has no licence file; all three are in section 6. One pin was
re-resolved: mkpsxiso's `b6f9a25c8a96` is the annotated v2.30 tag object, whose commit is `54fb1644ed87`. One
pin was replaced: muhtari's `ecbe7f52aa37` exists only in a local checkout, so the seed pin is the v0.2.0 release
commit `d698364b180d` (XFER-057). One pin was bumped on 2026-10-20: cogmaster moved from `abd950941e93` to its
v0.1.0 release commit `f09ac97096acda99888270e4c1e4dc96e12ffdfe`, which carries the workflows, end-to-end test
and release configuration the older pin predates; `gh api repos/szTheory/cogmaster/commits/f09ac97096acda99888270e4c1e4dc96e12ffdfe` answered
200 that day (exit 0). Re-check at every pin bump: a licence is true at a commit, not at a repository.

## 4. Strangler-fig seeds
A seed is the only route by which another project's expression reaches `src/`, `runner/`, `libretro/` or
`tests/`. An own implementation replaces a seed when the tests pass: retiring one needs a **zero-diff
differential**, the seed and its replacement run in one test binary over the row's corpus, and the frame,
VRAM, audio and state hashes must match on all eight lanes. The notice leaves in the same PR.

| Module | Seed @ pin | Licence | Must change | Attribution | Replace when | Parity corpus |
|---|---|---|---|---|---|---|
| Runner, libretro adapter, state visitor, CRC/SHA/PNG helpers, tests scaffolding, CI, hygiene, repo settings, publish | cogmaster @`f09ac97096ac` (v0.1.0, which carries muhtari @`d698364b180d` and nesturbator) | MIT, same owner | renames `cogmaster` to `schwaystation`, `COGMASTER_` to `SCHWAYSTATION_`, public `cogmaster_` to `schway_`, internal `cogmaster__` to `schway__<module>_`, `CogmasterTests.cmake` to `SchwaystationTests.cmake` and `cogmaster_add_test` to `schway_add_test`; the test card, PS1 frame sizes and rates, exit-status table, fixture manifest path | commit-body line (section 5a) | n/a (own code) | its own hash pins |
| R3000A CPU, COP0, bus, DMA, timers, interrupts | none: own code from the IDT R3000 manual, psx-spx and the r3000 vectors; ares `ps1/cpu`, `dma`, `timer`, `interrupt` and MAME `cpu/psx/{psx,dma,irq,rcnt}.cpp` are read for structure and cross-checks | | | lifting any table turns it into a seed row | | r3000 vectors every cycle; `exc_matrix`; nugget cpu, cop0, timers |
| GTE | ares `ares/ps1/cpu/interpreter-gte.cpp` @`9408cb43d494` (ISC), the register file now and the numerics and commands as their plans land; MAME `gte.cpp` read for flag placement | ISC (file header MIT AND ISC) | ported to integer C: switch dispatch, no signed shifts, a struct-only interface, no single-precision factor and no non-integer word in a comment; the UNR table becomes a literal array | SPDX line at the top of `src/gte.c` and the notices section "ares GTE seed" | an own implementation (written from psx-spx and the hardware cases, not from the seed) passes a zero-diff differential against the seed over the 1,150 cases and the property test, with hashes equal on all eight lanes | ps1-tests 1150 cases; amidog nightly |
| GPU rasteriser and display | own code from psx-spx and the ps1-tests images; ares `ps1/gpu` (top-left bias, dither and blend code) and MAME `video/psx.cpp` read; the derived cost column of GPU 4.4 is a fact table with its citation | | | an edge-function or stepper routine ported from ares becomes a seed row with notice | | ps1-tests GPU `vram.png` set; `gpu_motion` |
| SPU, CD-ROM controller, XA, MDEC | own code from psx-spx; ares `ps1/spu`, `ps1/disc`, `ps1/mdec` and MAME `sound/spu.cpp`, `cpu/psx/mdec.cpp`, `mame/sony/psxcd.cpp` read for rounding order and the seek curve | | | BRR predictor coefficients, Gaussian weights and reverb FIR coefficients are cited factual data from psx-spx @`6d7d1bc106a7`, not copied algorithms; the envelope rate stepper is derived from the documented rule and compared with ares @`9408cb43d494`, with no ares code or table copied; seek constants are facts | | `spu_tone`, `spu.fixture`, `spu.noise`, `spu.reverb`; ps1-tests SPU transfer log |
| SIO0, pads, memory cards | own code from psx-spx; ares `ps1/peripheral` and MAME `bus/psx/*` read for ack delays and the card phase machine | | | | | `pad_counter`, `memcard_roundtrip`; nugget memcard, rumble |
| OpenBIOS (CI stand-in, never shipped) | pcsx-redux/nugget @`9db6d88d23c4` | MIT | nothing: built unmodified with pinned GCC 12.3.0 on Linux using `OPENBIOS_SHELL=shell`; its digest is in `tests/built/expected.txt` | notices section naming the pin and build flags | never; it is a stand-in, not core code | the `disc_boot` fixture and nugget `memcard-bios` |
| Stub kernel | none: own armips source `tests/fixtures/src/stub/stub.asm`, committed as the array in `src/stub_kernel.c`; the assembled image is 1,700 bytes with sha256 `f1c39a367f91b1c21509c0a7512472750f3b97a4297963497b63200133496b3f` | MIT | SYS(01h)/SYS(02h) startup compatibility, one guest-owned B0(19h)/B0(17h) IRQ0 hook/return path, A(3Fh) literal/%s printf for the pinned transfer guest, no Sony bytes | generated C source digest in `tests/fixtures/manifest.txt`; assembled image size and digest in this record | n/a | every PS-EXE fixture |
| Disc image helper `schway_disc_image` | none: own parsers for cue/bin, iso, m3u (v1.0), ccd, pbp, ecm, sbi (v2.0); CHD through libchdr vendored unmodified @`47d794151b2b` (v2.0) | BSD-3 (libchdr) | nothing in libchdr; the wrapper is own code | notices sections for libchdr, LZMA SDK, miniz, zstd | never (a dependency, not a seed) | `fuzz.chd`; the local `library` preset |
| PBP raw inflater | richgel999/miniz `miniz_tinfl.c`, `miniz_tinfl.h`, `miniz_common.h` @`77d0dce8627735138c51770d1799a1ef48f2117d` [PV.21] | MIT | upstream units remain byte-identical; project-owned `host/miniz_compat/miniz.h`, generated export header and private compile-time symbol aliases | `THIRD-PARTY-NOTICES.md` retains the complete MIT grant | replace only with an independently written inflater that passes the PBP block corpus | raw PSISO block decode and bounded sector parity |
| rcheevos hash check | `src/hash/rc_hash_disc.c` @`dfdc64ea035c` inside one CTest | MIT | nothing | notices section | n/a (test only) | `--probe` on the fixture discs |
| libretro API | `libretro.h` @`a3194c18ba65` | MIT | nothing | notices section | n/a | `libretro.host` |

Read, never copied: everything in ares `ares/ps1/*` and the MAME BSD-3 files not named as a seed above. ares is
also not an independent oracle for the r3000 vectors, which it generated (PSXDEV-EXTRACTS 3.1).

## 5. Notices
**(a) Source files.** Own files carry no header; the repository LICENSE covers them. Code taken from cogmaster,
muhtari or nesturbator gets no header either; the commit body says
`Seeded from cogmaster <sha> <path> (same author, MIT).` A file derived from any other seed starts with an SPDX
line naming both licences, the upstream path and 40-hex commit, the copyright holders as the upstream header
names them, and what changed; the full licence text lives in `THIRD-PARTY-NOTICES.md` under a section of the
same name.
- **Recommendation:** an SPDX line in derived files only. **Strongest alternative:** an SPDX line in every file
  (REUSE style). **Would change if:** a distributor asks for REUSE compliance.

**(b) `THIRD-PARTY-NOTICES.md`** has one section per upstream, each giving: the paths it applies to in this
repository; the upstream URL, path and 40-hex commit; the SHA-256 of any vendored unmodified file; what changed;
and the licence text verbatim, naming the holders as the upstream header does. The nugget section carries both
URLs (nugget and pcsx-redux) and states that PCSX-Redux's GPL-2 does not reach the submodule. The
libretro-database section carries the CC BY-SA 4.0 notice for ledger titles. Built and fetched programs that
never ship (OpenBIOS, nugget tests, ps1-tests executables) are listed with their pins so the build is
reproducible, even though running them creates no distribution obligation.

For the SPU transfer oracle, the individual source files `spu/memory-transfer/Makefile`,
`spu/memory-transfer/main.cpp`, and `spu/memory-transfer/psx.log` were checked at the pinned public
commit. The test source includes the excluded `common/dma.hpp`; that helper was not fetched or opened,
and no upstream source or helper was copied. Only the seven hardware case names and their log evidence
are used. The build-158 `memory-transfer.exe` is fetched by the archive digest, checked by its member
SHA-256, and kept under build storage only; its MPL-2.0 runtime bytes are not redistributed.

The disc-fixture build uses mkpsxiso v2.30 at the source and submodule pins in `pins.txt` only as a
build tool (GPL-2; excluded from source deliverables and release archives). Its build-only dependencies
are tinyxml2 (Zlib), miniaudio (public domain/MIT), ghc/filesystem (Boost), and ThreadPool (Zlib), each
at its pinned commit. psxavenc at its pinned commit is Zlib and is also build-only. The pinned FFmpeg
7.1.1 closure is native-only, dynamically linked, and configured with GPL, nonfree, and version-3
features disabled. Neither FFmpeg nor psxavenc is linked into a deliverable or release archive. Their
notices and license files stay under ignored `build/` storage; committed fixture recipes and media
samples are first-party.

**(c) Release archives.** From the first release, the library, runner and libretro zips each hold `LICENSE` and
`THIRD-PARTY-NOTICES.md` at the root. In phase 1 the check is `release.archive_contents` (CMake `-P`), run by
`cmake --workflow --preset ci` and on every leg; it fails when a zip lacks either file. `release.notices` (a
self-tested notices check run before attestation) and `policy.notices` (every SPDX expression is `MIT` or `MIT
AND` one of the section 1 licences, each derived file has a notices section, and the libretro `.info` `license`
field names the same licences: `MIT` in v1.0, `MIT AND BSD-3-Clause` once CHD is built in) are deferred todos,
each bound to the next phase that adds a derived file or a second notices section.

## 6. Never opened, and why
"Unknown" counts as excluded until the upstream adds a notice. Facts about these projects come only from their
documentation, changelogs, issue trackers, release notes and released binaries; the binaries are oracles.
- **Non-commercial, no derivatives:** DuckStation (CC BY-NC-ND 4.0 at `124a4b16feda`; PolyForm Strict and GPL-3
  earlier; README forbids modified forks and packaging) [PV.08]. Its `gamedb.yaml` is facts-only too.
- **GPL:** SwanStation (GPL-3 `cc94ebcd38a8`); Mednafen and Beetle PSX / Beetle PSX HW (GPL-2 `9bcc75d0a3e8`);
  PCSX-ReARMed (GPL-2 `c8816799b503`, notaz `8b6c163575e6`) and PCSX-Reloaded; PCSX-Redux outside the nugget
  submodule (GPL-2 `91285bf736af`); Avocado (GPL-2 `d7fcf9060ac7`); Rustation and rustation-ng (GPL-2+
  `5e650b949d6e`, `aa1fb446e03a`); MiSTer PSX_MiSTer RTL (GPL-2 `cd17b5a0ad26`); BizHawk's Nymashock and
  Octoshock (Mednafen-derived); MAME `src/mame/sony/psx.cpp` (GPL-2.0+); psxact forks (GPL-3); the 240p Test
  Suite (GPL-2, and it has no PlayStation port) [PV.03][PV.08].
- **Unlicensed:** simias/psx-guide (`a89043ea499a`, prose only, not cited); simias/psx-hardware-tests
  (`f9569e7c8aac`, rejected); PeterLemon/PSX (`6d20c132aba0`, fetch-only binary oracle, never committed); amidog's
  psxtest zips (no stated terms; the wiki is CC BY-NC-SA 3.0); Redump DAT copies other than the specifically
  licensed libretro-database source pinned in section 2 [PV.19].
- **Closed:** ePSXe, XEBRA, no$psx, pSX. Their documentation is T4; no$psx's author wrote psx-spx, which is cited
  through the edition.
- **Why the line is drawn here.** A permissive licence today does not clear a repository's history or the bytes
  it ships (XFER-072); DuckStation's two relicensings and the SwanStation hard fork are the concrete case, and
  the 2026 relicensing of an AI-assisted MIT emulator shows what one pasted function costs [PV.11].

## 7. Documentation, databases and measured constants
- **psx-spx.** Cited as T2 at the consoledev.net edition's `stable` pin `6d7d1bc106a7`; nocash's original
  `psx-spx.htm` only where the edition marks a passage as his. The edition states it holds no licence from
  nocash and that parts were paraphrased from confidential Sony material, so: paraphrase only, no passage longer
  than a short phrase, register names and byte strings quoted at most, never `master` (unreviewed AI edits). A
  table of constants printed there is a factual table, not an algorithm seed. The SPU Gaussian weights are
  restated in `src/spu_tables.inc` and independently in `tests/spu/voices.c`; the BRR predictor pairs in
  `src/spu_voice.c` are also factual constants. The 39-tap reverb FIR is restated in `src/spu_reverb.c` and
  independently in `tests/spu/reverb.c`. These are cited facts from psx-spx @`6d7d1bc106a7` [PV.17], not copied
  algorithms. The SPU noise-slot schedule in `src/spu_noise.c` and capture signal cite the exact public update
  [`3717718f642ce2ca9ff590b65918fb3a46279cc4`](https://github.com/psx-spx/psx-spx.github.io/commit/3717718f642ce2ca9ff590b65918fb3a46279cc4); the reverb measurement facts cite
  [`a37f2fec163e149f4e3e39599eb43c65c21181a8`](https://github.com/psx-spx/psx-spx.github.io/commit/a37f2fec163e149f4e3e39599eb43c65c21181a8). The ADSR rate stepper is derived from the documented rule [PV.17] and compared against the independent [ares implementation at pin `9408cb43d494`](https://github.com/ares-emulator/ares/tree/9408cb43d494); no ares expression, table or code was copied.
  The other printed tables in this repository (UNR, XA zigzag and dither) follow their source-specific notes and
  tests; where a formula exists it is re-derived, otherwise values are recorded as cited facts.
- **Sony and MIPS documents** (the IDT R3000 family manual, official SDK and hardware documentation where
  available as archived scans) are T1 facts in our own words with a citation; no scan enters the repository.
- **Databases.** The libretro `System.dat` BIOS digests are facts (ASSET_POLICY 4). Ledger titles come from the
  CC-BY-SA-4.0 libretro-database Redump DAT with its notice; serials and the rcheevos MD5 are computed by our
  own probe. No DuckStation `gamedb.yaml` field is copied; no Redump DAT is redistributed. Behaviour never keys on
  a database row: a per-title hint is a profile default, never a hack.
- **Measured constants** (clocks, line lengths, GTE cycle counts, CD response means, SPU RAM schedule, and the
  SCPH-1001 reverb delay/alternation/saturation constraints) are facts cited to the measurement and its method
  (PSXDEV-EXTRACTS 2 and the reverb measurement commit above). The seven named `spu/memory-transfer` pass lines
  are hardware evidence only for those cases (ps1-tests @`f727802fead1` [PV.05]); they do not establish a complete audio waveform. The nugget hardware-farm result files
  and the ps1-tests logs are T1; an emulator's constant is T3 and marked so.
- **Hash databases and hashes.** The only identities that leave the owner's machine are the Redump serial, the
  rcheevos MD5 and the Redump track SHA-1, all already public in RetroAchievements and Redump lists
  (CONFORMANCE 3.3).

## 8. Vendored files
Vendored files are never edited. Each file's SHA-256 is recorded in this table when it is vendored, and each
notice lives in `THIRD-PARTY-NOTICES.md`. The CTest `libretro.vendored` checks these digests, and its self-test
proves a changed file is rejected.
The table is filled in v1.0 phase 1 with `libretro/libretro.h`; v2.0 adds libchdr and its three dependencies,
phase 6 adds `rc_hash_disc.c` for the independent disc-hash probe, and phase 10 adds the standalone PBP inflater.

| File | Upstream | Upstream path | Commit | Licence | SHA-256 |
|---|---|---|---|---|---|
| `libretro/libretro.h` | https://github.com/libretro/libretro-common | `include/libretro.h` | `a3194c18ba65ef89734e1898a2f61403c255d368` | MIT | `036ddffc995ad116c3081ca0a7515d09c2a116f3483e4f5012fe0c29a885da76` |
| build-only `pins/libchdr/**` (v2.0, `SCHWAYSTATION_CHD`) | https://github.com/rtissera/libchdr | complete pinned source archive; tests, micro-flac and system codecs disabled | `47d794151b2b64f6aba60304e6480f4f5a2bc24b` | BSD-3-Clause; bundled LZMA/miniz/dr_flac public domain, zstd BSD-3 | archive SHA-256 `d2f1756ba5dced374ea1288943fecee92fcab2351ea99add5c726e42d3561957`; notices finalized in Phase 9 |
| `tests/probe/rc_hash_disc.c` | https://github.com/RetroAchievements/rcheevos | `src/hash/rc_hash_disc.c` | `dfdc64ea035c34aa168cf13bbda72b71ca4eba1e` | MIT | `03c25f0a834006ab8dbb4bebc83f6ccb7500d1e2d15ea36e8ff8a30641c80444` |
| `host/miniz/miniz_tinfl.c` | https://github.com/richgel999/miniz | `miniz_tinfl.c` | `77d0dce8627735138c51770d1799a1ef48f2117d` | MIT | `2296ebd21ef9af5ebbefd5b454d4bb67d8fb4af2d24945e7fb32114374f75a76` |
| `host/miniz/miniz_tinfl.h` | https://github.com/richgel999/miniz | `miniz_tinfl.h` | `77d0dce8627735138c51770d1799a1ef48f2117d` | MIT | `da4850920fdf09f8877d9affabe1ebba1852ce4b1ebbd121f2ba7a7ea8e57e5d` |
| `host/miniz/miniz_common.h` | https://github.com/richgel999/miniz | `miniz_common.h` | `77d0dce8627735138c51770d1799a1ef48f2117d` | MIT | `f1ba29821c8caef83585b328196aa346c5da7c82890a70a3d10d77c6cec0ed39` |

## 9. What this file does not do
It keeps the project's own licence clean. It is not legal advice, and it is no defence against a rights holder's
claim; the asset policy handles that side by keeping firmware and game bytes out of the repository entirely.

## 10. Sources
| ID | Tier | Source (URL) | Pin or access date | Supports |
|---|---|---|---|---|
| PV.01 | T1 | github.com/ares-emulator/ares `LICENSE` (ISC text read raw (tested)); `ares/ps1/` tree; releases v148 | `9408cb43d494` | ISC scope |
| PV.02 | T1 | github.com/pcsx-redux/nugget `LICENSE`, `openbios/main/main.c`, `openbios/kernel/{events,alloc}.c`, `openbios/README.md`, `openbios/COMPATIBILITY.md`, `tests/run-emulator.sh`; github.com/grumpycoders/pcsx-redux `LICENSE` (GPL-2), `LICENSES.md`, `contents/src/mips` (submodule record) | `9db6d88d23c4`; `91285bf736af` | OpenBIOS and tests MIT; core GPL-2 |
| PV.03 | T1 | github.com/mamedev/mame `COPYING`; `license:` first lines of the fifteen files named in section 2, read raw (tested) | `96df6a708bdd` | per-file BSD-3 and the GPL-2 driver |
| PV.04 | T1 | psx-spx licence status as recorded in PSXDEV-EXTRACTS PX.03 | `6d7d1bc106a7` | paraphrase rule |
| PV.05 | T1 | github.com/JaCzekanski/ps1-tests `LICENSE`, README, `common.mk`, release `build-158` | `f727802fead1` | MIT sources; MPL bytes in builds |
| PV.06 | T1 | github.com/SingleStepTests/r3000 `LICENSE`, README, `transcode_json.py`; `ares_r3000_ssts` licence (ISC) | `51e227447d0b` | MIT vectors, T3 origin |
| PV.07 | T1 | github.com/rtissera/libchdr `LICENSE.txt`, `include/libchdr/chd.h` header and compiled codec source headers; github.com/facebook/zstd `LICENSE` at `v1.5.7` | `47d794151b2b64f6aba60304e6480f4f5a2bc24b`; archive SHA-256 `d2f1756ba5dced374ea1288943fecee92fcab2351ea99add5c726e42d3561957`; v0.3.0 `93d8c239ff0d` | root/header BSD-3 and selected public-domain/BSD-3 codec grants |
| PV.08 | T1 | github.com/stenzek/duckstation `LICENSE` (CC BY-NC-ND 4.0, read raw (tested)), `commits?path=LICENSE` (2024-09-01 change), README "Contributing and Forks"; github.com/libretro/swanstation `LICENSE`; beetle-psx-libretro `COPYING`; pcsx_rearmed `COPYING`; Avocado `LICENSE`; rustation `LICENSE`; PSX_MiSTer `LICENSE` | `124a4b16feda`; `cc94ebcd38a8`; `9bcc75d0a3e8`; `c8816799b503`; `d7fcf9060ac7`; `5e650b949d6e`; `cd17b5a0ad26` | never-opened list |
| PV.09 | T1 | github.com/RetroAchievements/rcheevos `LICENSE` (MIT), `src/hash/rc_hash_disc.c`, `src/runtime/rc_consoleinfo.c` | `dfdc64ea035c`; v12.5.0 | hash rule, memory map |
| PV.10 | T1 | github.com/libretro/libretro-common `include/libretro.h` header (MIT) | `a3194c18ba65` | vendored header |
| PV.11 | T1 | nesturbator `.planning/preparation/DECISIONS.md` DEC.04 (relicensing precedent); cogmaster `PROVENANCE.md` PV.09 | `8ae2c6e32e7f`; `abd950941e93` | AI-assistance rule |
| PV.12 | T1 | github.com/szTheory/cogmaster `PROVENANCE.md`, `THIRD-PARTY-NOTICES.md`, git authors; github.com/szTheory/muhtari releases (v0.2.0 at `d698364b180d`), `PROVENANCE.md`; GitHub commits API: `ecbe7f52aa37` returned 422 (tested) | `f09ac97096ac`; `d698364b180d` | same-owner seeds; public-pin rule |
| PV.13 | T1 | github.com/Kingcom/armips `LICENSE.txt`, `contents/ext`; commit tarball hashed in PSXDEV-EXTRACTS 4 | `62adab4ef30d` | assembler licence and pin |
| PV.14 | T1 | github.com/Lameguy64/mkpsxiso `LICENSE.md`, `git/ref/tags/v2.30` (tag object `b6f9a25c8a96` → commit `54fb1644ed87`, tested) | v2.30 | tool licence and pin |
| PV.15 | T1 | github.com/Lameguy64/PSn00bSDK `LICENSE.md`, `doc/toolchain.md`, release v0.24 | `5d9aa2d3dfc7` | MPL core, GPL tools |
| PV.16 | T1 | github.com/libretro/libretro-database `LICENSE` (CC BY-SA 4.0), `dat/System.dat` L498 to L519, `metadat/redump/Sony - PlayStation.dat` header | `12c21cf79f1e` | BIOS digests, pinned Redump inventory and DAT terms |
| PV.17 | T2 | github.com/psx-spx/psx-spx.github.io README, `docs/` tree; problemkaputt.de/psx-spx.htm | `6d7d1bc106a7`; accessed 2026-10-19 | documentation rules |
| PV.18 | T1 | github.com/spicyjpeg/psxavenc licence field | `bdc24e897ed0` | Zlib tool |
| PV.19 | T1 | github.com/simias/psx-guide tree; simias/psx-hardware-tests tree; PeterLemon/PSX README; psx.amidog.se download pages; redump.org/downloads | `a89043ea499a`; `f9569e7c8aac`; `6d20c132aba0`; accessed 2026-10-19 | unlicensed list |
| PV.21 | T1 | github.com/richgel999/miniz `LICENSE`, `miniz_tinfl.c`, `miniz_tinfl.h`, `miniz_common.h`, `miniz.h` at the exact pin; GitHub commits API | `77d0dce8627735138c51770d1799a1ef48f2117d`; verified 2026-11-21 | MIT grant and admitted modular inflater hashes; excluded header has conflicting stale wording |
| PV.22 | T1 | ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz; github.com/FFmpeg/FFmpeg tag `n7.1.1` and signed tag object `a1328e68877e12ab5a6e5d92a84aefa566783ea5`; FFmpeg license page | archive SHA-256 `733984395e0dbbe5c046abda2dc49a5544e7e0e1e2366bba849222ae9e3a03b1`; tag verified 2026-12-01; source commit `db69d06eeeab4f46da15030a80d539efb4503ca8` | build-only FFmpeg 7.1.1 pin and LGPL-only configure requirements |
