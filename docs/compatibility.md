# Compatibility results

Generated from the compatibility ledgers, pinned DAT summary and required capability matrix.

## Redump inventory

| Entries | Pass | Fail | Unknown | Missing serial | Duplicate-serial entries |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 13407 | 0 | 0 | 13407 | 177 | 988 |

[Source at the pinned revision](https://github.com/libretro/libretro-database/blob/12c21cf79f1e20eff6ac68b80875816c717d0a7a/metadat/redump/Sony%20-%20PlayStation.dat), CC BY-SA 4.0. [Reproduce the inventory](compatibility-inventory.md). Inventory counts describe the source entries.

## Required capabilities

Libretro stays experimental while any required result is missing or fails. Provider and profile rows require boot, input-driven control, changing picture and audible output. CHD is required when the core includes it. The checked-in summary records unknowns until it has current build evidence.

| Category | Pass | Fail | Unknown |
| --- | ---: | ---: | ---: |
| card | 0 | 0 | 1 |
| cheat | 0 | 0 | 2 |
| patch | 0 | 0 | 4 |
| peripheral | 0 | 0 | 9 |
| profile | 0 | 0 | 27 |
| provider | 0 | 0 | 8 |

## Counts

| Status | Region | Media | Rows |
| --- | --- | --- | ---: |
| pass | ntsc-u | bios | 1 |
| pass | ntsc-u | exe | 4 |
| pass | pal | chd | 1 |

## Results

| Title | Serial | Status | Predicate | Confidence | Evidence | Date |
| --- | --- | --- | --- | --- | --- | --- |
| OpenBIOS shell | fixture/openbios-shell | pass | frame@240=df2704d7cf3f01ff70ab4534a443729bba77bf73e3488c836513f9f8b86a9372 | measured fixture | built.openbios.shell:exit=0;bios_sha256=92c2f6d5e6ff056bf2ba177f37246e5468b6164337935297cf7b22266af20cc8;core=5cc1dc2 | 2026-11-13 |
| Point Blank 3 (Europe) | retail/point-blank-3-europe | pass | gameplay=yes+input_change=yes+picture_motion=yes+audible_game_audio=yes | measured retail session | retail.point_blank_3.pal.scph5502.chd:observed=2026-12-09 | 2026-12-09 |
| gpu_motion | fixture/gpu_motion | pass | frame@60=20c3dcac8ba7b17ac4a6fd611164d1ca2c1aab03419f72c9ef58f04fe6d47042 | measured fixture | fixtures.gpu_motion.hash.60:exit=0;core=59ad2c5d589b | 2026-11-11 |
| gpu_motion | fixture/gpu_motion-frame120 | pass | frame@120=f92191242105428b4345519f237979aaf0b50b33431ce945f209f03b1d47257d | measured fixture | fixtures.gpu_motion.hash.120:exit=0;core=e844b7c | 2026-11-28 |
| memcard_roundtrip | fixture/memcard_roundtrip | pass | frame@120=cd1c037ef800397a9c95eb23ebc5524710f55db2eca8e03c975f841f0e9232db | measured fixture | fixtures.memcard_roundtrip.persistence:exit=0;core=59ad2c5d589b | 2026-11-11 |
| pad_counter | fixture/pad_counter | pass | frame@300=cfcae1a726602580ac1741eb597c951cd3977f8f96a8df6be30c9ea50d9543b4 | measured fixture | fixtures.pad_counter.press60:exit=0;core=59ad2c5d589b | 2026-11-11 |

## Historical feature evidence

Prior passes cannot regress or disappear without a dated allowance. Each row describes the named predicate and source. Profile selection and protocol checks leave boot-to-play unknown. See [patches](patches.md) and [cheats](cheats.md) for supported subsets.

| Provider | Profile | Protection | Peripheral | Predicate | Status | Evidence | Date |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ccd | ntsc-u | none | cdrom | disc_boot.mixed.64data+158audio+toc+indexes+pregap+subcode+guest.boot+read+audio+fmv | pass | disc.image.ccd.exit0;disc.image.legacy_parity.ccd.222x1+sub.21312.exit0;runner.disc.legacy.exit0;libretro.content.legacy.exit0;disc.fixture.ccd.boot+read+audio+fmv.exit0;package.chd_off.archive_contents+notices.exit0;example.sdl2.staged.compile.exit0;build.chd_on.runner+libretro+ecm+ccd.exit0;disc.image.ecm.exit0;disc.image.ccd.exit0;libretro.info.claims.exit0;install.consumer.exit0;hosted_main.unknown;hosted_nightly.unknown;hosted_release.unknown;fuzz.unknown | 2026-11-22 |
| ccd | ntsc-u | none | cdrom | sbi.selected_provider+bad_q_data+previous_good_getlocp | pass | disc.image.sbi.provider_binding.exit0;cdrom.sbi.selected_child_bad_q.exit0 | 2026-11-23 |
| chd | ntsc-u | none | cdrom | disc_boot.toc+sectors+subcode | pass | provider.disc.image.chd_parity.222x2;runner.disc.chd.exit0;libretro.content.chd.exit0;release.archive_contents+notices.chd_on_off;disc.fixture.chd.boot+read+audio+fmv.exit0 | 2026-11-20 |
| core | ntsc-j.pm41-2.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pm41.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu18.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu20.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu22.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu23.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu7.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu8-early.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-j.pu8-late.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pm41-2.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pm41.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu18.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu20.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu22.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu23.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu7.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu8-early.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu8-late.v2 | none | sensor | beam.bright_dark+threshold48+edge+offscreen_reload | pass | gpu.gun.sample.exit0;gpu.gun.geometry.exit0;gpu.gun.irq_order.exit0 | 2026-11-25 |
| core | ntsc-u.pu8-late.v2 | none | dual-analog-flight | buttons.axes.frame_latch+unsupported_mode.refusal+host.mapping | pass | sio.special.flight.exit0;libretro.input.special.exit0 | 2026-11-24 |
| core | ntsc-u.pu8-late.v2 | none | justifier | buttons_enable+irq10_timer_order+state_continuation | pass | sio.gun.justifier.exit0;gpu.gun.irq_order.exit0;gpu.gun.state.exit0 | 2026-11-25 |
| core | ntsc-u.pu8-late.v2 | none | multitap | eight_socket.card_protocol+independent.persistence | pass | card.tap.protocol.exit0;card.tap.state.exit0;runner.cards.multitap.exit0;runner.cards.persistence.exit0;libretro.cards.multitap.exit0;libretro.cards.persistence.exit0 | 2026-11-24 |
| core | ntsc-u.pu8-late.v2 | none | none | gameshark.byte+halfword+frame_write+state_continuation | pass | libretro.cheats.apply;libretro.cheats.state;runner.cheats.cli;runner.cheats.hash | 2026-11-26 |
| core | ntsc-u.pu8-late.v2 | none | lightgun | host.lightgun+pointer_subset+fail_closed+frame_latch+direct_ports | pass | libretro.input.lightgun.exit0;libretro.input.pointer.exit0;libretro.input.gun_unavailable.exit0;libretro.input.multitap.exit0 | 2026-11-25 |
| core | ntsc-u.pu8-late.v2 | none | state | malformed_reject+host_pending_excluded+stable_bytes | pass | sio.gun.state.exit0;gpu.gun.state.exit0;core.state.stable_bytes.exit0 | 2026-11-25 |
| core | ntsc-u.pu8-late.v2 | none | jogcon | native_poll_payload+config_refusal+host.mapping | pass | sio.special.jogcon.exit0;libretro.input.special.exit0 | 2026-11-24 |
| core | ntsc-u.pu8-late.v2 | none | negcon | native_poll_payload+host.mapping | pass | sio.special.negcon.exit0;libretro.input.special.exit0 | 2026-11-24 |
| core | ntsc-u.pu8-late.v2 | none | guncon | poll.active_low+xy_units+frame_latch+state_continuation | pass | sio.gun.guncon.exit0;sio.gun.latch.exit0;sio.gun.state.exit0 | 2026-11-25 |
| core | ntsc-u.pu8-late.v2 | none | multitap | poll_methods+request_history+host.topology | pass | sio.tap.history_edges.exit0;sio.tap.poll_methods.exit0;libretro.input.multitap.exit0;libretro.input.descriptors.exit0 | 2026-11-24 |
| core | ntsc-u.pu8-late.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | ntsc-u.pu8-late.v2 | none | mouse | relative_motion.frame_latch+active_low_buttons+host.mapping | pass | sio.special.mouse.exit0;libretro.input.special.exit0 | 2026-11-24 |
| core | pal.pm41-2.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pm41.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu18.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu20.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu22.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu23.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu7.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu8-early.v0 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| core | pal.pu8-late.v2 | none | none | profile.select | pass | core.profile.machine.exit0;libretro.options.profile.exit0 | 2026-11-23 |
| cue-bin | ntsc-u | none | cdrom | bps.crc+staging+transaction | pass | disc.patch.bps;disc.patch.atomic;runner.patch.cli | 2026-11-26 |
| cue-bin | ntsc-u | none | cdrom | ppf1.identity+sector_overlay | pass | disc.patch.ppf1 | 2026-11-26 |
| cue-bin | ntsc-u | none | cdrom | ppf2.size+validation_block+sector_overlay | pass | disc.patch.ppf2 | 2026-11-26 |
| cue-bin | ntsc-u | none | cdrom | ppf3.bin+offset64+undo+sector_overlay | pass | disc.patch.ppf3 | 2026-11-26 |
| ecm | ntsc-u | none | cdrom | disc_boot.one_data_track.64x1+toc+sectors+guest.boot+read+fmv | pass | disc.image.ecm.literal+modeled.exit0;disc.image.legacy_parity.ecm.64x1.exit0;runner.disc.legacy.exit0;libretro.content.legacy.exit0;disc.fixture.ecm.boot+read+fmv.exit0;package.chd_off.archive_contents+notices.exit0;example.sdl2.staged.compile.exit0;build.chd_on.runner+libretro+ecm+ccd.exit0;disc.image.ecm.exit0;disc.image.ccd.exit0;libretro.info.claims.exit0;install.consumer.exit0;hosted_main.unknown;hosted_nightly.unknown;hosted_release.unknown;fuzz.unknown | 2026-11-22 |
| pbp | ntsc-u | none | cdrom | disc_boot.one_data_track+toc+sectors+subcode+guest.boot+read+fmv_first_frame | pass | provider.disc.image.pbp_parity.64x1.exit0;runner.disc.pbp.exit0;libretro.content.pbp.exit0;release.archive_contents+notices.chd_on_off;disc.fixture.pbp.boot+read+fmv.exit0;hosted_ci.not_run | 2026-11-21 |
