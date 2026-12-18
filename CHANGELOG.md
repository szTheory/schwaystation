# Changelog

## [0.18.0](https://github.com/szTheory/schwaystation/compare/v0.18.0...v0.18.0) (2026-12-18)


### Features

* add ECM and CloneCD disc image support ([#36](https://github.com/szTheory/schwaystation/issues/36)) ([480af29](https://github.com/szTheory/schwaystation/commit/480af294a11c6f4023c6650f852edc04cfcfe232))
* add PlayStation patches, cheats, and compatibility evidence ([#46](https://github.com/szTheory/schwaystation/issues/46)) ([084a164](https://github.com/szTheory/schwaystation/commit/084a16425da2bdd0622f984a7251540660e8a30d))
* add SBI and LibCrypt support ([#38](https://github.com/szTheory/schwaystation/issues/38)) ([28d1e66](https://github.com/szTheory/schwaystation/commit/28d1e666619dcb10e8829085702b4b9818e0c214))
* **controllers:** add multitap and special controller support ([#42](https://github.com/szTheory/schwaystation/issues/42)) ([8b24068](https://github.com/szTheory/schwaystation/commit/8b24068cacbfcc80c1b35feda0ba44550b90ea94))
* **discs:** add disc boot, XA/CD-DA, MDEC and disk control ([#22](https://github.com/szTheory/schwaystation/issues/22)) ([7b3e7ba](https://github.com/szTheory/schwaystation/commit/7b3e7ba82fc2862416036fb4ba109fcbefc09f69))
* **disc:** support CHD images ([#32](https://github.com/szTheory/schwaystation/issues/32)) ([7626138](https://github.com/szTheory/schwaystation/commit/76261387d0da29ce55da0038426ee9258ac88f55))
* **hosts:** save, rewind and continue ([#63](https://github.com/szTheory/schwaystation/issues/63)) ([57dd274](https://github.com/szTheory/schwaystation/commit/57dd2740ae67ef425ca4269bab0caa2a97c60c0e))
* **input:** add GunCon and Justifier support ([#44](https://github.com/szTheory/schwaystation/issues/44)) ([c8131b0](https://github.com/szTheory/schwaystation/commit/c8131b0553e1f83db3d07675fa26cca42e536329))
* **libretro:** add verified per-game card saves ([#30](https://github.com/szTheory/schwaystation/issues/30)) ([fcd8df2](https://github.com/szTheory/schwaystation/commit/fcd8df2d76b5de0ac6befa10345da274f125d5ec))
* match the GTE hardware cases and add DMA and timers ([#12](https://github.com/szTheory/schwaystation/issues/12)) ([91a467f](https://github.com/szTheory/schwaystation/commit/91a467fa0a1179a2d0eba699d70f33fa251adea8))
* **media:** support PBP disc images ([#34](https://github.com/szTheory/schwaystation/issues/34)) ([d5b68c7](https://github.com/szTheory/schwaystation/commit/d5b68c77ee32506a80f9fd473b6ee5214143d99f))
* **movies:** import BizHawk BK2 and PSXjin PJM movies ([#74](https://github.com/szTheory/schwaystation/issues/74)) ([0e496ba](https://github.com/szTheory/schwaystation/commit/0e496ba810aeb145aeb19212d29c60af58354e9e))
* **movies:** record, replay and display runner sessions ([#65](https://github.com/szTheory/schwaystation/issues/65)) ([d152881](https://github.com/szTheory/schwaystation/commit/d1528810e101a987800859d0f9730dba342ad093))
* **phase-04:** games play in RetroArch ([#14](https://github.com/szTheory/schwaystation/issues/14)) ([bd611f2](https://github.com/szTheory/schwaystation/commit/bd611f214ecd9f66a45e7d6f88411cc147ee6937))
* **phase17:** expose exact linked WASI module size ([#50](https://github.com/szTheory/schwaystation/issues/50)) ([12aa393](https://github.com/szTheory/schwaystation/commit/12aa393061d0aeb84248c5b59d0dc93b6f90538a))
* **profile:** support regions, board revisions, and fast boot ([#40](https://github.com/szTheory/schwaystation/issues/40)) ([4915dbf](https://github.com/szTheory/schwaystation/commit/4915dbf91ff891d603bef2859c95868c12792ff1))
* publish the weekly triage artifact ([#28](https://github.com/szTheory/schwaystation/issues/28)) ([e7cd6ff](https://github.com/szTheory/schwaystation/commit/e7cd6ffc2da81f65dc88f04596740affffd1dfce))
* **retail:** one retail game plays locally ([#55](https://github.com/szTheory/schwaystation/issues/55)) ([77d56da](https://github.com/szTheory/schwaystation/commit/77d56da505a1b39f92eb38d20e144ad6d83b35b2))
* run PS-EXEs on a vector-exact R3000A CPU ([#8](https://github.com/szTheory/schwaystation/issues/8)) ([576b84c](https://github.com/szTheory/schwaystation/commit/576b84cdbbe3c6065b01f07ae93a44f2996a3f49))
* ship the test-card core and automated releases ([#4](https://github.com/szTheory/schwaystation/issues/4)) ([b236055](https://github.com/szTheory/schwaystation/commit/b2360555c081a16cf79f692321ba89bd1836bb60))
* **spu:** match console audio across hosts ([#18](https://github.com/szTheory/schwaystation/issues/18)) ([0553907](https://github.com/szTheory/schwaystation/commit/05539074c8c39a3c286de5210122202f4d0d03ef))
* **state:** deterministic save state format and visitor ([#61](https://github.com/szTheory/schwaystation/issues/61)) ([18f6ff5](https://github.com/szTheory/schwaystation/commit/18f6ff5184a043ff70b4e5ba65bf45c08d2d859f))


### Bug Fixes

* **libretro:** name the reason a content load fails ([#58](https://github.com/szTheory/schwaystation/issues/58)) ([ab8de7d](https://github.com/szTheory/schwaystation/commit/ab8de7d82e61f64a23702a43952c854db50453ef))
* **pbp:** admit other tools' PSAR size words, plus four CI fixes ([#71](https://github.com/szTheory/schwaystation/issues/71)) ([c7c5623](https://github.com/szTheory/schwaystation/commit/c7c5623804b7863d8058f3d349031a6a7a9b7ef8))


### Documentation

* **release:** document phase version overrides ([5c14572](https://github.com/szTheory/schwaystation/commit/5c14572a748af6bd09cf4a4a005938e7d94ef856))

## [0.18.0](https://github.com/szTheory/schwaystation/compare/v0.23.0...v0.18.0) (2026-12-18)


### Features

* add ECM and CloneCD disc image support ([#36](https://github.com/szTheory/schwaystation/issues/36)) ([480af29](https://github.com/szTheory/schwaystation/commit/480af294a11c6f4023c6650f852edc04cfcfe232))
* add PlayStation patches, cheats, and compatibility evidence ([#46](https://github.com/szTheory/schwaystation/issues/46)) ([084a164](https://github.com/szTheory/schwaystation/commit/084a16425da2bdd0622f984a7251540660e8a30d))
* add SBI and LibCrypt support ([#38](https://github.com/szTheory/schwaystation/issues/38)) ([28d1e66](https://github.com/szTheory/schwaystation/commit/28d1e666619dcb10e8829085702b4b9818e0c214))
* **controllers:** add multitap and special controller support ([#42](https://github.com/szTheory/schwaystation/issues/42)) ([8b24068](https://github.com/szTheory/schwaystation/commit/8b24068cacbfcc80c1b35feda0ba44550b90ea94))
* **discs:** add disc boot, XA/CD-DA, MDEC and disk control ([#22](https://github.com/szTheory/schwaystation/issues/22)) ([7b3e7ba](https://github.com/szTheory/schwaystation/commit/7b3e7ba82fc2862416036fb4ba109fcbefc09f69))
* **disc:** support CHD images ([#32](https://github.com/szTheory/schwaystation/issues/32)) ([7626138](https://github.com/szTheory/schwaystation/commit/76261387d0da29ce55da0038426ee9258ac88f55))
* **hosts:** save, rewind and continue ([#63](https://github.com/szTheory/schwaystation/issues/63)) ([57dd274](https://github.com/szTheory/schwaystation/commit/57dd2740ae67ef425ca4269bab0caa2a97c60c0e))
* **input:** add GunCon and Justifier support ([#44](https://github.com/szTheory/schwaystation/issues/44)) ([c8131b0](https://github.com/szTheory/schwaystation/commit/c8131b0553e1f83db3d07675fa26cca42e536329))
* **libretro:** add verified per-game card saves ([#30](https://github.com/szTheory/schwaystation/issues/30)) ([fcd8df2](https://github.com/szTheory/schwaystation/commit/fcd8df2d76b5de0ac6befa10345da274f125d5ec))
* match the GTE hardware cases and add DMA and timers ([#12](https://github.com/szTheory/schwaystation/issues/12)) ([91a467f](https://github.com/szTheory/schwaystation/commit/91a467fa0a1179a2d0eba699d70f33fa251adea8))
* **media:** support PBP disc images ([#34](https://github.com/szTheory/schwaystation/issues/34)) ([d5b68c7](https://github.com/szTheory/schwaystation/commit/d5b68c77ee32506a80f9fd473b6ee5214143d99f))
* **movies:** import BizHawk BK2 and PSXjin PJM movies ([#74](https://github.com/szTheory/schwaystation/issues/74)) ([0e496ba](https://github.com/szTheory/schwaystation/commit/0e496ba810aeb145aeb19212d29c60af58354e9e))
* **movies:** record, replay and display runner sessions ([#65](https://github.com/szTheory/schwaystation/issues/65)) ([d152881](https://github.com/szTheory/schwaystation/commit/d1528810e101a987800859d0f9730dba342ad093))
* **phase-04:** games play in RetroArch ([#14](https://github.com/szTheory/schwaystation/issues/14)) ([bd611f2](https://github.com/szTheory/schwaystation/commit/bd611f214ecd9f66a45e7d6f88411cc147ee6937))
* **phase17:** expose exact linked WASI module size ([#50](https://github.com/szTheory/schwaystation/issues/50)) ([12aa393](https://github.com/szTheory/schwaystation/commit/12aa393061d0aeb84248c5b59d0dc93b6f90538a))
* **profile:** support regions, board revisions, and fast boot ([#40](https://github.com/szTheory/schwaystation/issues/40)) ([4915dbf](https://github.com/szTheory/schwaystation/commit/4915dbf91ff891d603bef2859c95868c12792ff1))
* publish the weekly triage artifact ([#28](https://github.com/szTheory/schwaystation/issues/28)) ([e7cd6ff](https://github.com/szTheory/schwaystation/commit/e7cd6ffc2da81f65dc88f04596740affffd1dfce))
* **retail:** one retail game plays locally ([#55](https://github.com/szTheory/schwaystation/issues/55)) ([77d56da](https://github.com/szTheory/schwaystation/commit/77d56da505a1b39f92eb38d20e144ad6d83b35b2))
* run PS-EXEs on a vector-exact R3000A CPU ([#8](https://github.com/szTheory/schwaystation/issues/8)) ([576b84c](https://github.com/szTheory/schwaystation/commit/576b84cdbbe3c6065b01f07ae93a44f2996a3f49))
* ship the test-card core and automated releases ([#4](https://github.com/szTheory/schwaystation/issues/4)) ([b236055](https://github.com/szTheory/schwaystation/commit/b2360555c081a16cf79f692321ba89bd1836bb60))
* **spu:** match console audio across hosts ([#18](https://github.com/szTheory/schwaystation/issues/18)) ([0553907](https://github.com/szTheory/schwaystation/commit/05539074c8c39a3c286de5210122202f4d0d03ef))
* **state:** deterministic save state format and visitor ([#61](https://github.com/szTheory/schwaystation/issues/61)) ([18f6ff5](https://github.com/szTheory/schwaystation/commit/18f6ff5184a043ff70b4e5ba65bf45c08d2d859f))


### Bug Fixes

* **libretro:** name the reason a content load fails ([#58](https://github.com/szTheory/schwaystation/issues/58)) ([ab8de7d](https://github.com/szTheory/schwaystation/commit/ab8de7d82e61f64a23702a43952c854db50453ef))
* **pbp:** admit other tools' PSAR size words, plus four CI fixes ([#71](https://github.com/szTheory/schwaystation/issues/71)) ([c7c5623](https://github.com/szTheory/schwaystation/commit/c7c5623804b7863d8058f3d349031a6a7a9b7ef8))


### Documentation

* **release:** document phase version overrides ([5c14572](https://github.com/szTheory/schwaystation/commit/5c14572a748af6bd09cf4a4a005938e7d94ef856))

## [0.23.0](https://github.com/szTheory/schwaystation/compare/v0.22.1...v0.23.0) (2026-12-16)


### Features

* **movies:** import BizHawk BK2 and PSXjin PJM movies ([#74](https://github.com/szTheory/schwaystation/issues/74)) ([0991880](https://github.com/szTheory/schwaystation/commit/099188046cb705f7cac4c2277d04ac6f78c09b1f))

## [0.22.1](https://github.com/szTheory/schwaystation/compare/v0.22.0...v0.22.1) (2026-12-15)


### Bug Fixes

* **pbp:** admit other tools' PSAR size words, plus four CI fixes ([#71](https://github.com/szTheory/schwaystation/issues/71)) ([8aaa72a](https://github.com/szTheory/schwaystation/commit/8aaa72a2e545b15d247cf9d072e45beaafd42d9d))

## [0.22.0](https://github.com/szTheory/schwaystation/compare/v0.21.0...v0.22.0) (2026-12-15)


### Features

* **movies:** record, replay and display runner sessions ([#65](https://github.com/szTheory/schwaystation/issues/65)) ([b930e84](https://github.com/szTheory/schwaystation/commit/b930e84ddbeaf119eaf324ab7179a567252508e7))

## [0.21.0](https://github.com/szTheory/schwaystation/compare/v0.20.0...v0.21.0) (2026-12-14)


### Features

* **hosts:** save, rewind and continue ([#63](https://github.com/szTheory/schwaystation/issues/63)) ([cf941e0](https://github.com/szTheory/schwaystation/commit/cf941e0557b2bec0be2d7ce1ad246de5354b2c97))

## [0.20.0](https://github.com/szTheory/schwaystation/compare/v0.19.1...v0.20.0) (2026-12-12)


### Features

* **state:** deterministic save state format and visitor ([#61](https://github.com/szTheory/schwaystation/issues/61)) ([60080b8](https://github.com/szTheory/schwaystation/commit/60080b8b43928a907c13be29f035853a1079c8eb))

## [0.19.1](https://github.com/szTheory/schwaystation/compare/v0.19.0...v0.19.1) (2026-12-11)


### Bug Fixes

* **libretro:** name the reason a content load fails ([#58](https://github.com/szTheory/schwaystation/issues/58)) ([242f0a3](https://github.com/szTheory/schwaystation/commit/242f0a390a7bc7b8b4726806f5e644106e35a792))

## [0.19.0](https://github.com/szTheory/schwaystation/compare/v0.18.0...v0.19.0) (2026-12-10)


### Features

* **retail:** one retail game plays locally ([#55](https://github.com/szTheory/schwaystation/issues/55)) ([3949113](https://github.com/szTheory/schwaystation/commit/3949113f28ab94ea1c2825d6819bae843478f689))

## [0.18.0](https://github.com/szTheory/schwaystation/compare/v0.17.0...v0.18.0) (2026-12-04)


### Documentation

* **release:** document phase version overrides ([723867d](https://github.com/szTheory/schwaystation/commit/723867d2a10b14d4c045c896a477c734e6361030))

## [0.17.0](https://github.com/szTheory/schwaystation/compare/v0.16.0...v0.17.0) (2026-11-30)


### Features

* **phase17:** expose exact linked WASI module size ([#50](https://github.com/szTheory/schwaystation/issues/50)) ([e288aff](https://github.com/szTheory/schwaystation/commit/e288aff5e9ea431ac713f742107b19f58e936291))

## [0.16.0](https://github.com/szTheory/schwaystation/compare/v0.15.0...v0.16.0) (2026-11-27)


### Features

* add PlayStation patches, cheats, and compatibility evidence ([#46](https://github.com/szTheory/schwaystation/issues/46)) ([39e3ba1](https://github.com/szTheory/schwaystation/commit/39e3ba1a8e89a15473d9e4e6126dd4034f41e043))

## [0.15.0](https://github.com/szTheory/schwaystation/compare/v0.14.0...v0.15.0) (2026-11-25)


### Features

* **input:** add GunCon and Justifier support ([#44](https://github.com/szTheory/schwaystation/issues/44)) ([59991f5](https://github.com/szTheory/schwaystation/commit/59991f538f44f9738184f3055a68f176170a6299))

## [0.14.0](https://github.com/szTheory/schwaystation/compare/v0.13.0...v0.14.0) (2026-11-24)


### Features

* **controllers:** add multitap and special controller support ([#42](https://github.com/szTheory/schwaystation/issues/42)) ([1256732](https://github.com/szTheory/schwaystation/commit/1256732fe7d6d75166a54bbdefa07ab78e667774))

## [0.13.0](https://github.com/szTheory/schwaystation/compare/v0.12.0...v0.13.0) (2026-11-24)


### Features

* **profile:** support regions, board revisions, and fast boot ([#40](https://github.com/szTheory/schwaystation/issues/40)) ([cb92563](https://github.com/szTheory/schwaystation/commit/cb9256364966c8d9b6d424567851b6bd76c5b628))

## [0.12.0](https://github.com/szTheory/schwaystation/compare/v0.11.0...v0.12.0) (2026-11-23)


### Features

* add SBI and LibCrypt support ([#38](https://github.com/szTheory/schwaystation/issues/38)) ([3891847](https://github.com/szTheory/schwaystation/commit/3891847a5daaa71ef8d3e9d6b4181d0a5ecc7ab2))

## [0.11.0](https://github.com/szTheory/schwaystation/compare/v0.10.0...v0.11.0) (2026-11-23)


### Features

* add ECM and CloneCD disc image support ([#36](https://github.com/szTheory/schwaystation/issues/36)) ([4ff052a](https://github.com/szTheory/schwaystation/commit/4ff052affdea117f385884e369c79a903d120bd3))

## [0.10.0](https://github.com/szTheory/schwaystation/compare/v0.9.0...v0.10.0) (2026-11-21)


### Features

* **media:** support PBP disc images ([#34](https://github.com/szTheory/schwaystation/issues/34)) ([9bf39aa](https://github.com/szTheory/schwaystation/commit/9bf39aa03ca7309ec5bf571333497937fe2fd150))

## [0.9.0](https://github.com/szTheory/schwaystation/compare/v0.8.0...v0.9.0) (2026-11-21)


### Features

* **disc:** support CHD images ([#32](https://github.com/szTheory/schwaystation/issues/32)) ([03da56c](https://github.com/szTheory/schwaystation/commit/03da56cc1fb61affffb5245c2be0dbd3122828c2))

## [0.8.0](https://github.com/szTheory/schwaystation/compare/v0.7.0...v0.8.0) (2026-11-20)


### Features

* **libretro:** add verified per-game card saves ([#30](https://github.com/szTheory/schwaystation/issues/30)) ([90a7d82](https://github.com/szTheory/schwaystation/commit/90a7d82d2c28fa183e654563bc1369622d82e3e2))

## [0.7.0](https://github.com/szTheory/schwaystation/compare/v0.6.0...v0.7.0) (2026-11-19)


### Features

* publish the weekly triage artifact ([#28](https://github.com/szTheory/schwaystation/issues/28)) ([dcd5945](https://github.com/szTheory/schwaystation/commit/dcd594553fb9a98f4bf9b32a4bb6e2b18914fc1b))

## [0.6.0](https://github.com/szTheory/schwaystation/compare/v0.5.0...v0.6.0) (2026-11-18)


### Features

* **discs:** add disc boot, XA/CD-DA, MDEC and disk control ([#22](https://github.com/szTheory/schwaystation/issues/22)) ([e6683e9](https://github.com/szTheory/schwaystation/commit/e6683e9f44a37c5b37a7f3f8e9a5f0529f3f84ce))

## [0.5.0](https://github.com/szTheory/schwaystation/compare/v0.4.0...v0.5.0) (2026-11-15)


### Features

* **spu:** match console audio across hosts ([#18](https://github.com/szTheory/schwaystation/issues/18)) ([2f21578](https://github.com/szTheory/schwaystation/commit/2f21578e20f3c39f38261b618f24d160e580b19a))

## [0.4.0](https://github.com/szTheory/schwaystation/compare/v0.3.0...v0.4.0) (2026-11-13)


### Features

* **phase-04:** games play in RetroArch ([#14](https://github.com/szTheory/schwaystation/issues/14)) ([8107033](https://github.com/szTheory/schwaystation/commit/81070335fa8bdc7807a689e13b2fc363b833b5e1))

## [0.3.0](https://github.com/szTheory/schwaystation/compare/v0.2.0...v0.3.0) (2026-11-10)


### Features

* match the GTE hardware cases and add DMA and timers ([#12](https://github.com/szTheory/schwaystation/issues/12)) ([e3dadb4](https://github.com/szTheory/schwaystation/commit/e3dadb4312993a040b82a08f99edd7d16dc512ae))

## [0.2.0](https://github.com/szTheory/schwaystation/compare/v0.1.0...v0.2.0) (2026-11-10)


### Features

* run PS-EXEs on a vector-exact R3000A CPU ([#8](https://github.com/szTheory/schwaystation/issues/8)) ([c13e2cb](https://github.com/szTheory/schwaystation/commit/c13e2cbc6a42dd6a921070a5a21403daac254099))

## 0.1.0 (2026-10-29)


### Features

* ship the test-card core and automated releases ([#4](https://github.com/szTheory/schwaystation/issues/4)) ([d966d4f](https://github.com/szTheory/schwaystation/commit/d966d4fe965da27700b6bec40f21d05ea113016a))
