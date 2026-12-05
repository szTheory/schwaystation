# Phase 19 source evidence

## DEV0 memory contract

Sources checked on 2026-12-04:

| Source | Revision/date | Relevant sections |
|---|---|---|
| [psx-spx Memory Map](https://psx-spx.consoledev.net/memorymap/) | [source revision `3691915bd0fa9cebc0a0e834b885376eaa7662ee`](https://github.com/psx-spx/psx-spx.github.io/commit/3691915bd0fa9cebc0a0e834b885376eaa7662ee), 2026-10-08 | Memory Map, Memory Mirrors, Memory Exceptions |
| [psx-spx Memory Control](https://psx-spx.consoledev.net/memorycontrol/) | [source revision `386f231a217602c56a7e034cca33b1733dd67367`](https://github.com/psx-spx/psx-spx.github.io/commit/386f231a217602c56a7e034cca33b1733dd67367), 2026-10-08 | DEV0 Base Address, DEV0 Delay/Size, COM_DELAY |
| [psx-spx CPU Specifications](https://psx-spx.consoledev.net/cpuspecifications/) | [source revision `0d531d3248b4aa85cbc990ee8a3e3a5331df6c81`](https://github.com/psx-spx/psx-spx.github.io/commit/0d531d3248b4aa85cbc990ee8a3e3a5331df6c81), 2026-10-08 | Load/Store Opcodes, Exceptions |

The Memory Map assigns physical `1F000000h`–`1F7FFFFFh` to the DEV0 expansion region, described as ROM/RAM. It says expansion hardware, if present, may mirror within that region. It separately describes bus errors for unused memory regions, including I/O gaps, unless a RAM/BIOS/expansion mirror is mapped there. The text does not say whether an address in the named DEV0 window becomes an unused region when no cartridge or other expansion device is attached. The mapped DEV0 window is therefore not a genuine unmapped gap, but the absent-device response remains unspecified.

Memory Control documents `1F801000h` as the configurable DEV0 base, aligned according to the DEV0 size/address-line setting (with a separate PIO-DMA qualification). `1F801008h` selects read/write timing, bus width, and address-line count; the documented maximum window is 8 MiB. An address outside the selected size causes a bus exception. The published timing formula explains first and sequential transfers and how byte/halfword/word transaction costs depend on the 8- or 16-bit bus. These are expansion-port configuration rules; they do not identify an electrically absent DEV0 read value or its fault-cycle cost.

CPU Specifications distinguishes IBE for an instruction-fetch bus error from DBE for a data load/store bus error. It says a faulting load leaves its destination register untouched. It does not define the absent-DEV0 data-bus value, lane behavior, or whether a disconnected DEV0 responds differently from another invalid address. No cited public source gives a DEV0-specific absent-device rule for writes or fetches.

**Unresolved hardware fact:** the consulted public sources do not establish whether a read from an unpopulated but decoded DEV0 window completes or raises a bus exception; they give no returned value by access width or lane, no disconnected-device write/fetch rule, and no access cost for that absent-device case. The address `1F000084h` is a reported observation only. These sources do not support using it as a title-specific exception or choosing a fill value. Do not change bus behavior on this evidence. Plan 19-02 remains blocked until this exact absent-DEV0 contract is established.

This leaves an evidence gap in [DEC.26](../../preparation/DECISIONS.md#exceptions-and-faults), which says unused-region reads and I/O gaps fault and never return open bus, and in [the bus page](../../../docs/hardware/bus.md#expansion-regions-and-the-debug-ports), which extends read/fetch faults and dropped writes to the first expansion region. Those statements describe current project policy/behavior, but the cited psx-spx rules do not prove that an *absent device inside the assigned DEV0 window* is equivalent to a genuinely unmapped gap.

Current code keeps the physical DEV0 range as `1F000000h`–`1F7FFFFFh`, records read/fetch faults there, and drops writes while charging the configured expansion write cost. The access decoder does not apply the programmable DEV0 base/size settings to this region. This is a description of the current implementation, not a claim about disconnected hardware. No emulator behavior or source documentation was changed by this plan.

### Owned normal-boot tracer

`cmake --preset ci && cmake --build --preset ci && ctest --test-dir build/ci -R '^fixtures[.]disc[.]normal_boot$' --output-on-failure --no-tests=error` exited 0. The exact test was present and passed 1/1 in 2.56 seconds. Its runner path validated the checked OpenBIOS handoff, booted the generated owned `disc_boot` fixture, reached the expected guest mailbox, and verified bounded frame/audio hashes and a PNG. This is the existing normal OpenBIOS path; no retail BIOS, retail disc, or title data was used. The generated PNG is task output and is removed after verification.
