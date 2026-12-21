/* Declarations shared by the core's source files. Not installed. */
#ifndef SCHWAYSTATION_INTERNAL_H
#define SCHWAYSTATION_INTERNAL_H

#include <stddef.h>
#include <stdint.h>

#include "schwaystation.h"
#include "bus.h"
#include "cpu.h"
#include "gpu.h"
#include "gte.h"
#include "dma.h"
#include "timers.h"
#include "sched.h"
#include "sio.h"
#include "pad.h"
#include "card.h"
#include "spu.h"
#include "cdrom.h"
#include "mdec.h"

/* Internal version numbers reported by schway_get_versions. */
#define SCHWAY__ABI_VERSION 1u
#define SCHWAY__BEHAVIOUR_REVISION 21u
#define SCHWAY__STATE_FORMAT 22u

/* VRAM is 1024 x 512 halfwords (ARCHITECTURE section 4). */
#define SCHWAY__VRAM_W 1024u
#define SCHWAY__VRAM_H 512u
#define SCHWAY__VIDEO_MAX_BYTES (SCHWAY__VRAM_W * SCHWAY__VRAM_H * 3u)

/* One frame is an exact rational number of CPU cycles: num / den, with den
   the GPU clocks per frame (ARCHITECTURE section 1). The same den is the
   denominator of the frame rate 53,693,175 / 897,619 (NTSC) and
   53,203,425 / 1,069,484 (PAL) after reduction. */
#define SCHWAY__NTSC_FRAME_NUM UINT64_C(405350378496)
#define SCHWAY__NTSC_FRAME_DEN UINT64_C(715909)
#define SCHWAY__PAL_FRAME_NUM UINT64_C(482961862656)
#define SCHWAY__PAL_FRAME_DEN UINT64_C(709379)

/* Serializable counter limits: ticks are capped at 2^62 (ARCHITECTURE
   section 1), and a frame takes at least 566,203 cycles. Loading and
   advancing use the same inclusive bounds. */
#define SCHWAY__STATE_TICKS_MAX (UINT64_C(1) << 62)
#define SCHWAY__STATE_FRAME_MAX (SCHWAY__STATE_TICKS_MAX / UINT64_C(566203))

/* The SPU makes one stereo pair every 768 CPU cycles (ARCHITECTURE
   section 1), so a frame holds 737 or 738 pairs (NTSC), 886 or 887 (PAL). */
#define SCHWAY__CYCLES_PER_PAIR 768u
#define SCHWAY__NTSC_MAX_PAIRS 738u
#define SCHWAY__PAL_MAX_PAIRS 887u

/* The audio ring holds four of the longest frames. */
#define SCHWAY__AUDIO_RING_PAIRS (4u * SCHWAY__PAL_MAX_PAIRS)

/* Display range and mode words, as GP1(05h)..GP1(08h) set them (psx-spx,
   GPU Display Control Commands). */
struct schway__display {
    uint32_t x1, x2, y1, y2;
    uint32_t dot_div;
    uint32_t field, interlaced, vres, hres;
    uint32_t start_x, start_y;
    uint32_t enabled, rgb24;
};

/* The first event since power-on that the model calls impossible or
   unmodelled (ARCHITECTURE section 6). Only the first is kept: schway__fault_latch
   writes it while kind is NONE. */
enum {
    SCHWAY__FAULT_NONE = 0,
    SCHWAY__FAULT_UNMAPPED_READ,
    SCHWAY__FAULT_UNMAPPED_WRITE,
    SCHWAY__FAULT_UNMAPPED_FETCH,
    SCHWAY__FAULT_MISALIGNED_READ,
    SCHWAY__FAULT_MISALIGNED_WRITE,
    SCHWAY__FAULT_MISALIGNED_FETCH,
    SCHWAY__FAULT_RESERVED_INSTRUCTION,
    SCHWAY__FAULT_COP_UNUSABLE,
    SCHWAY__FAULT_EXCEPTION_LOOP,
    SCHWAY__FAULT_DMA
};

struct schway__fault {
    uint32_t kind;   /* SCHWAY__FAULT_* */
    uint32_t device; /* enum schway__dev */
    uint32_t width;  /* bytes, 0 to 4 */
    uint32_t note;
    uint64_t frame, ticks;
    uint32_t line, dot;
    uint32_t pc, opcode, addr;
};

/* Bytes the guest wrote to the TTY, for the host to drain: 4 KiB, and
   outside the state. A full ring drops the new byte and counts it. */
#define SCHWAY__TTY_SIZE 4096u

struct schway__tty {
    uint8_t buf[SCHWAY__TTY_SIZE];
    uint32_t head, count, dropped;
};

/* The trace ring: the last 4,096 records of a traced run (ARCHITECTURE section
   6), 32 bytes each. cycle is the tick the access began on; frame is the low 32
   bits of the frame count, widened when a record is read; meta packs the event
   (bits 0-2), the access width in bytes (3-5), the device (6-10) and a note
   (16-31, saturating). Outside the state and every hash. */
#define SCHWAY__TRACE_CAP 4096u
#define SCHWAY__TRACE_META(event, width, device, note)                                             \
    ((uint32_t)(event) | ((uint32_t)(width) << 3) | ((uint32_t)(device) << 6) |                    \
     ((uint32_t)((note) > 0xFFFFu ? 0xFFFFu : (note)) << 16))
#define SCHWAY__TRACE_EVENT(meta) ((meta) & 7u)
#define SCHWAY__TRACE_WIDTH(meta) (((meta) >> 3) & 7u)
#define SCHWAY__TRACE_DEVICE(meta) (((meta) >> 6) & 31u)
#define SCHWAY__TRACE_NOTE(meta) ((meta) >> 16)

struct schway__trace_rec {
    uint64_t cycle;
    uint32_t frame;
    uint32_t pc, opcode, addr, value;
    uint32_t meta;
};

struct schway__trace_ring {
    struct schway__trace_rec rec[SCHWAY__TRACE_CAP];
    uint32_t head, count;
};

/* The watched-branch table is small and fixed: a polling loop has a handful of
   conditional branches, and a range wider than this is a sign the watch is not
   aimed at one loop. */
#define SCHWAY__IO_BRANCH_SLOTS 16u

/* One watched conditional branch's own outcomes, keyed by its program counter.
   last_a and last_b are the comparison operands it committed with (the
   registers its rs and rt fields named; a zero where the form compares only rs
   or the coprocessor condition line), and last_target is where control went:
   the branch target when taken, pc+8 when it fell through. The taken_* fields
   are a second snapshot written only when the branch commits taken, so the
   operands, Timer 1 count and destination of the most recent taken commit stay
   visible even after the last hit was a fall-through. */
struct schway__io_branch_slot {
    uint32_t pc; /* zero while the slot is free */
    uint64_t taken, fallthrough;
    uint32_t last_a, last_b, last_target;
    uint64_t taken_transitions;
    uint32_t taken_a, taken_b, taken_timer1, taken_target;
    /* The interval between successive taken transitions, accumulated at the
       branch: the last sample in a window cannot recover it. A field wait shows
       about one frame of ticks; a stalled loop shows a multiple. */
    uint64_t taken_ticks_sum, taken_ticks_min, taken_ticks_max;
    uint64_t last_taken_tick;
    uint32_t last_taken_valid;
};

/* Observation counters for the test-hook runner. They are not machine state:
   nothing serializes, hashes or branches on them, and a load rebuilds none.
   The trace ring keeps only a frame's tail, so a register counted where the
   access happens is the only exact count. read_gap sums the ticks between
   consecutive reads of one device, which is the loop time of a guest polling
   that device. */
struct schway__io_stats {
    /* 0 until a test hook asks for the counters. Every observer returns at
       once while it is 0, so a production run pays one load and one branch
       per access and the emulator's instruction count is unchanged. */
    uint32_t enabled;
    uint64_t reads[SCHWAY__DEV_COUNT];
    uint64_t writes[SCHWAY__DEV_COUNT];
    uint64_t read_gap[SCHWAY__DEV_COUNT];
    uint64_t last_read_tick[SCHWAY__DEV_COUNT];
    uint8_t last_read_valid[SCHWAY__DEV_COUNT];
    uint64_t gpustat_poll_reads; /* GPUSTAT reads that repeat the previous read's program counter */
    uint64_t gpustat_poll_ticks; /* the ticks between those repeats */
    uint32_t gpustat_poll_pc;
    uint64_t gpustat_last_tick;
    uint32_t gpustat_last_pc;
    uint32_t gpustat_last_valid;
    uint64_t gp1_05_writes;
    uint64_t gp1_05_changes;
    uint32_t gp1_05_last;
    /* What the polling loop is waiting on: the value the last read returned,
       and how often each ready bit was set. A loop that spins with both ready
       bits set is waiting on something other than GPU readiness. */
    uint32_t gpustat_last_value;
    uint64_t gpustat_reads_total;
    uint64_t gpustat_b26_set;
    uint64_t gpustat_b27_set;
    uint64_t gpustat_b28_set;
    /* A read whose value differs from the previous read's is the moment a
       wait-until-changed loop can leave, so this counts the loop's exits. A
       field wait exits once per field: 60 exits per 60 calls is healthy, and a
       handful is the fault. */
    uint64_t gpustat_value_changes;
    /* Transitions of bit 31, the interlace field bit a field wait masks on.
       This is that loop's exit count exactly. */
    uint64_t gpustat_b31_changes;
    /* Per-bit transition counts between consecutive GPUSTAT reads. A loop's
       exit count is the entry for the bit its mask selects, so the bit that
       actually releases the guest is the one that moves about once per frame. */
    uint64_t gpustat_bit_changes[32];
    /* Taken against fall-through, without needing the mask: a read that repeats
       the previous read's program counter is the branch taken (the loop went
       round again); a read from a different program counter straight after such
       a repeat is the loop left. exits is the loop's own exit count. */
    uint64_t gpustat_exits;
    uint32_t gpustat_last_was_repeat;
    /* A sampled register file from inside the loop, every 256th read, so the
       compare and the mask the branch uses are visible without copying the
       registers on every access. */
    uint32_t gpustat_sample_regs[32];
    uint32_t gpustat_sample_count;
    uint32_t gpustat_sample_pc;
    uint64_t gpustat_sample_tick;
    uint32_t gpustat_sample_valid;
    /* A watched conditional branch's own outcomes, so a polling loop's exit is
       read from the branch that makes it rather than from a later access's
       program counter. The range is inclusive and zero until the runner sets
       it; only a conditional branch in it is counted. A watched branch is
       matched to its own slot by program counter, so each branch in the range
       keeps separate counts instead of sharing one sum. */
    uint32_t branch_watch_lo, branch_watch_hi;
    struct schway__io_branch_slot branch_slots[SCHWAY__IO_BRANCH_SLOTS];
    uint64_t branch_unslotted; /* watched branches that found every slot taken */
    uint32_t branch_watch_hits; /* all watched conditional branches committed */
    /* The raw count the most recent read of Timer 1's COUNT (1F801110h)
       returned, so a branch snapshot can carry the value the loop tested
       rather than a later proxy. */
    uint32_t timer1_last_read;
};

/* Host callbacks and their checked TOC are not serialized device state. */
struct schway__disc_host {
    schway_disc callbacks;
    schway_toc toc;
    uint32_t attached;
    uint32_t lid_open;
    uint32_t identity_valid;
    uint8_t identity_sha256[32];
};

struct schway {
    schway_allocator allocator; /* the caller's, copied at create */
    size_t alloc_size;          /* the size given to alloc, given back to free */
    uint32_t region;            /* SCHWAY_REGION_* */
    uint32_t board;             /* SCHWAY_BOARD_* */
    uint32_t spu_revision;      /* CXD part number selected by the board */
    uint32_t cd_firmware;       /* vC0..vC3 represented as 0..3 */
    uint32_t ram_ctrl_boot;     /* board's BIOS DRAM_CTRL boot value */
    uint32_t has_parallel_port;
    uint32_t has_serial_port;
    uint32_t profile_locked;    /* 1 after the first run_frame */
    uint32_t run_active;        /* host callbacks may run only inside public run calls */
    uint64_t frame;             /* frames run since power-on */
    uint64_t ticks;             /* CPU cycles run since power-on */
    uint64_t tick_acc;          /* the frame accumulator's remainder at the frame's start, < den */
    uint64_t frame_end;         /* the tick the current frame ends on, >= ticks */
    struct schway__display display;
    uint32_t audio_head;    /* oldest queued pair */
    uint32_t audio_count;   /* pairs queued */
    uint32_t audio_dropped; /* pairs lost since the last drain */
    int16_t audio[SCHWAY__AUDIO_RING_PAIRS][2];
    uint16_t vram[SCHWAY__VRAM_H][SCHWAY__VRAM_W];
    uint8_t *video_scanout; /* Trailing derived host view; outside serialized machine state. */
    uint32_t profile_flags;     /* the profile's flags, bit 0 the debug port */
    uint32_t exe_loaded;        /* 1 when BIOS or PS-EXE execution is enabled */
    struct schway__cpu cpu;
    struct schway__gpu gpu;
    struct schway__gte gte;
    struct schway__bus bus;
    struct schway__irq irq;
    int16_t xa_decode_scratch[SCHWAY__CDXA_MAX_OUTPUT_FRAMES * 2u];
    int16_t xa_adpcm_scratch[SCHWAY__CDXA_MAX_DECODED_FRAMES * 2u]; /* derived decode workspace */
    struct schway__dma dma;
    struct schway__timers timers;
    struct schway__sio sio;
    struct schway__pad pad;
    struct schway__card card;
    struct schway__spu spu;
    struct schway__cdrom cdrom;
    struct schway__mdec mdec;
    struct schway__fault fault;
    /* Not saved: derived from the state, and rebuilt after a load. */
    struct schway__sched sched;
    /* Not saved: the host drains these, and a power reset empties them. */
    struct schway__tty tty;
    struct schway__trace_ring trace;
    uint32_t exit_pending;      /* the guest wrote the exit port */
    uint32_t exit_code;         /* the byte it wrote */
    struct schway__disc_host disc_host;
    /* Not saved: observation counters, kept last so adding to them cannot move
       a hot field and change the emulator's instruction count. */
    struct schway__io_stats io_stats;
};

/* Frame cycles per region, numerator and denominator. */
static inline uint64_t schway__instance_frame_num(uint32_t region)
{
    return region == SCHWAY_REGION_PAL ? SCHWAY__PAL_FRAME_NUM : SCHWAY__NTSC_FRAME_NUM;
}

static inline uint64_t schway__instance_frame_den(uint32_t region)
{
    return region == SCHWAY_REGION_PAL ? SCHWAY__PAL_FRAME_DEN : SCHWAY__NTSC_FRAME_DEN;
}

/* The most cycles one frame takes: the frame's cycles rounded up. */
static inline uint64_t schway__instance_frame_max(uint32_t region)
{
    uint64_t den = schway__instance_frame_den(region);
    return (schway__instance_frame_num(region) + den - 1u) / den;
}

/* The public layouts, pinned on every target. P is the pointer size. */
#define SCHWAY__P sizeof(void *)
_Static_assert(sizeof(schway_status) == 4, "status size");

_Static_assert(offsetof(schway_allocator, alloc) == 0, "allocator.alloc");
_Static_assert(offsetof(schway_allocator, free) == SCHWAY__P, "allocator.free");
_Static_assert(offsetof(schway_allocator, user) == 2 * SCHWAY__P, "allocator.user");
_Static_assert(sizeof(schway_allocator) == 3 * SCHWAY__P, "allocator size");

_Static_assert(offsetof(schway_config, size) == 0, "config.size");
_Static_assert(offsetof(schway_config, reserved0) == 4, "config.reserved0");
_Static_assert(offsetof(schway_config, allocator) == 8, "config.allocator");
_Static_assert(sizeof(schway_config) == 8 + 3 * SCHWAY__P, "config size");

_Static_assert(offsetof(schway_versions, size) == 0, "versions.size");
_Static_assert(offsetof(schway_versions, library_major) == 4, "versions.library_major");
_Static_assert(offsetof(schway_versions, library_minor) == 8, "versions.library_minor");
_Static_assert(offsetof(schway_versions, library_patch) == 12, "versions.library_patch");
_Static_assert(offsetof(schway_versions, api) == 16, "versions.api");
_Static_assert(offsetof(schway_versions, abi) == 20, "versions.abi");
_Static_assert(offsetof(schway_versions, behaviour_revision) == 24, "versions.behaviour_revision");
_Static_assert(offsetof(schway_versions, state_format) == 28, "versions.state_format");
_Static_assert(sizeof(schway_versions) == 32, "versions size");

_Static_assert(offsetof(schway_profile, size) == 0, "profile.size");
_Static_assert(offsetof(schway_profile, region) == 4, "profile.region");
_Static_assert(offsetof(schway_profile, flags) == 8, "profile.flags");
_Static_assert(offsetof(schway_profile, disc_flags) == 12, "profile.disc_flags");
_Static_assert(offsetof(schway_profile, board) == 16, "profile.board");
_Static_assert(sizeof(schway_profile) == 20, "profile size");
_Static_assert(SCHWAY__PROFILE_DEBUG_PORT == SCHWAY_PROFILE_DEBUG_PORT, "debug port flag");

_Static_assert(offsetof(schway_exe_info, size) == 0, "exe_info.size");
_Static_assert(offsetof(schway_exe_info, pc0) == 4, "exe_info.pc0");
_Static_assert(offsetof(schway_exe_info, gp0) == 8, "exe_info.gp0");
_Static_assert(offsetof(schway_exe_info, t_addr) == 12, "exe_info.t_addr");
_Static_assert(offsetof(schway_exe_info, t_size) == 16, "exe_info.t_size");
_Static_assert(offsetof(schway_exe_info, d_addr) == 20, "exe_info.d_addr");
_Static_assert(offsetof(schway_exe_info, d_size) == 24, "exe_info.d_size");
_Static_assert(offsetof(schway_exe_info, b_addr) == 28, "exe_info.b_addr");
_Static_assert(offsetof(schway_exe_info, b_size) == 32, "exe_info.b_size");
_Static_assert(offsetof(schway_exe_info, s_addr) == 36, "exe_info.s_addr");
_Static_assert(offsetof(schway_exe_info, s_size) == 40, "exe_info.s_size");
_Static_assert(offsetof(schway_exe_info, licence_area) == 44, "exe_info.licence_area");
_Static_assert(offsetof(schway_exe_info, lint) == 48, "exe_info.lint");
_Static_assert(offsetof(schway_exe_info, hash_len) == 52, "exe_info.hash_len");
_Static_assert(sizeof(schway_exe_info) == 56, "exe_info size");

_Static_assert(offsetof(schway_info, size) == 0, "info.size");
_Static_assert(offsetof(schway_info, width) == 4, "info.width");
_Static_assert(offsetof(schway_info, height) == 8, "info.height");
_Static_assert(offsetof(schway_info, fps_num) == 12, "info.fps_num");
_Static_assert(offsetof(schway_info, fps_den) == 16, "info.fps_den");
_Static_assert(offsetof(schway_info, sample_rate_num) == 20, "info.sample_rate_num");
_Static_assert(offsetof(schway_info, sample_rate_den) == 24, "info.sample_rate_den");
_Static_assert(offsetof(schway_info, max_audio_frames) == 28, "info.max_audio_frames");
_Static_assert(offsetof(schway_info, region) == 32, "info.region");
_Static_assert(sizeof(schway_info) == 36, "info size");

_Static_assert(offsetof(schway_run_result, size) == 0, "run_result.size");
_Static_assert(offsetof(schway_run_result, stop) == 4, "run_result.stop");
_Static_assert(offsetof(schway_run_result, frame) == 8, "run_result.frame");
_Static_assert(offsetof(schway_run_result, ticks) == 16, "run_result.ticks");
_Static_assert(offsetof(schway_run_result, exit_code) == 24, "run_result.exit_code");
_Static_assert(offsetof(schway_run_result, fault_present) == 28, "run_result.fault_present");
_Static_assert(offsetof(schway_run_result, lag) == 32, "run_result.lag");
_Static_assert(offsetof(schway_run_result, rumble) == 36, "run_result.rumble");
_Static_assert(sizeof(schway_run_result) == 48, "run_result size");

_Static_assert(offsetof(schway_input, size) == 0, "input.size");
_Static_assert(offsetof(schway_input, device) == 4, "input.device");
_Static_assert(offsetof(schway_input, buttons) == 12, "input.buttons");
_Static_assert(offsetof(schway_input, axes) == 16, "input.axes");
_Static_assert(offsetof(schway_input, analog_button) == 24, "input.analog_button");
_Static_assert(offsetof(schway_input, reserved0) == 26, "input.reserved0");
_Static_assert(offsetof(schway_input, multitap) == 28, "input.multitap");
_Static_assert(offsetof(schway_input, controllers) == 36, "input.controllers");
_Static_assert(offsetof(schway_input, guns) == 228, "input.guns");
_Static_assert(sizeof(schway_controller_input) == 24, "controller_input size");
_Static_assert(offsetof(schway_gun_input, x) == 0, "gun_input.x");
_Static_assert(offsetof(schway_gun_input, y) == 4, "gun_input.y");
_Static_assert(offsetof(schway_gun_input, flags) == 8, "gun_input.flags");
_Static_assert(offsetof(schway_gun_input, reserved0) == 12, "gun_input.reserved0");
_Static_assert(sizeof(schway_gun_input) == 16, "gun_input size");
_Static_assert(sizeof(schway_input) == 260, "input size");

_Static_assert(offsetof(schway_budget, size) == 0, "budget.size");
_Static_assert(offsetof(schway_budget, flags) == 4, "budget.flags");
_Static_assert(offsetof(schway_budget, max_cycles) == 8, "budget.max_cycles");
_Static_assert(sizeof(schway_budget) == 16, "budget size");

_Static_assert(offsetof(schway_fault, size) == 0, "fault.size");
_Static_assert(offsetof(schway_fault, kind) == 4, "fault.kind");
_Static_assert(offsetof(schway_fault, device) == 8, "fault.device");
_Static_assert(offsetof(schway_fault, width) == 12, "fault.width");
_Static_assert(offsetof(schway_fault, frame) == 16, "fault.frame");
_Static_assert(offsetof(schway_fault, ticks) == 24, "fault.ticks");
_Static_assert(offsetof(schway_fault, line) == 32, "fault.line");
_Static_assert(offsetof(schway_fault, dot) == 36, "fault.dot");
_Static_assert(offsetof(schway_fault, pc) == 40, "fault.pc");
_Static_assert(offsetof(schway_fault, opcode) == 44, "fault.opcode");
_Static_assert(offsetof(schway_fault, addr) == 48, "fault.addr");
_Static_assert(offsetof(schway_fault, note) == 52, "fault.note");
_Static_assert(sizeof(schway_fault) == 56, "fault size");

_Static_assert(offsetof(schway_video, size) == 0, "video.size");
_Static_assert(offsetof(schway_video, reserved0) == 4, "video.reserved0");
_Static_assert(offsetof(schway_video, frame) == 8, "video.frame");
_Static_assert(offsetof(schway_video, pixels) == 16, "video.pixels");
_Static_assert(offsetof(schway_video, width) == 16 + SCHWAY__P, "video.width");
_Static_assert(offsetof(schway_video, height) == 20 + SCHWAY__P, "video.height");
_Static_assert(offsetof(schway_video, pitch_bytes) == 24 + SCHWAY__P, "video.pitch_bytes");
_Static_assert(offsetof(schway_video, bpp) == 28 + SCHWAY__P, "video.bpp");
_Static_assert(offsetof(schway_video, field) == 32 + SCHWAY__P, "video.field");
_Static_assert(offsetof(schway_video, interlaced) == 36 + SCHWAY__P, "video.interlaced");
_Static_assert(offsetof(schway_video, vres) == 40 + SCHWAY__P, "video.vres");
_Static_assert(offsetof(schway_video, hres) == 44 + SCHWAY__P, "video.hres");
_Static_assert(offsetof(schway_video, dot_div) == 48 + SCHWAY__P, "video.dot_div");
_Static_assert(offsetof(schway_video, region) == 52 + SCHWAY__P, "video.region");
_Static_assert(offsetof(schway_video, x1) == 56 + SCHWAY__P, "video.x1");
_Static_assert(offsetof(schway_video, y1) == 60 + SCHWAY__P, "video.y1");
_Static_assert(offsetof(schway_video, start_x) == 64 + SCHWAY__P, "video.start_x");
_Static_assert(offsetof(schway_video, start_y) == 68 + SCHWAY__P, "video.start_y");
_Static_assert(offsetof(schway_video, enabled) == 72 + SCHWAY__P, "video.enabled");
_Static_assert(offsetof(schway_video, rgb24) == 76 + SCHWAY__P, "video.rgb24");
_Static_assert(offsetof(schway_video, reserved1) == 80 + SCHWAY__P, "video.reserved1");
_Static_assert(sizeof(schway_video) == 80 + 2 * SCHWAY__P, "video size");
_Static_assert(sizeof(schway_video) % 8 == 0, "video size is a multiple of 8");

_Static_assert(offsetof(schway_audio, size) == 0, "audio.size");
_Static_assert(offsetof(schway_audio, reserved0) == 4, "audio.reserved0");
_Static_assert(offsetof(schway_audio, samples) == 8, "audio.samples");
_Static_assert(offsetof(schway_audio, capacity) == 8 + SCHWAY__P, "audio.capacity");
_Static_assert(offsetof(schway_audio, written) == 12 + SCHWAY__P, "audio.written");
_Static_assert(offsetof(schway_audio, dropped) == 16 + SCHWAY__P, "audio.dropped");
_Static_assert(sizeof(schway_audio) == 16 + 2 * SCHWAY__P, "audio size");

_Static_assert(offsetof(schway_tty, size) == 0, "tty.size");
_Static_assert(offsetof(schway_tty, reserved0) == 4, "tty.reserved0");
_Static_assert(offsetof(schway_tty, bytes) == 8, "tty.bytes");
_Static_assert(offsetof(schway_tty, capacity) == 8 + SCHWAY__P, "tty.capacity");
_Static_assert(offsetof(schway_tty, written) == 12 + SCHWAY__P, "tty.written");
_Static_assert(offsetof(schway_tty, dropped) == 16 + SCHWAY__P, "tty.dropped");
_Static_assert(sizeof(schway_tty) == 16 + 2 * SCHWAY__P, "tty size");

_Static_assert(offsetof(schway_trace, size) == 0, "trace.size");
_Static_assert(offsetof(schway_trace, event) == 4, "trace.event");
_Static_assert(offsetof(schway_trace, frame) == 8, "trace.frame");
_Static_assert(offsetof(schway_trace, cycle) == 16, "trace.cycle");
_Static_assert(offsetof(schway_trace, line) == 24, "trace.line");
_Static_assert(offsetof(schway_trace, dot) == 28, "trace.dot");
_Static_assert(offsetof(schway_trace, pc) == 32, "trace.pc");
_Static_assert(offsetof(schway_trace, opcode) == 36, "trace.opcode");
_Static_assert(offsetof(schway_trace, addr) == 40, "trace.addr");
_Static_assert(offsetof(schway_trace, width) == 44, "trace.width");
_Static_assert(offsetof(schway_trace, device) == 48, "trace.device");
_Static_assert(offsetof(schway_trace, value) == 52, "trace.value");
_Static_assert(offsetof(schway_trace, note) == 56, "trace.note");
_Static_assert(offsetof(schway_trace, count) == 60, "trace.count");
_Static_assert(sizeof(schway_trace) == 64, "trace size");
_Static_assert(sizeof(struct schway__trace_rec) <= 32, "trace record size");
_Static_assert(SCHWAY_TRACE_EXEC == 1 && SCHWAY_TRACE_FAULT == 5 && SCHWAY__DEV_COUNT <= 32,
               "trace meta fields");

/* The size of each struct as first released. A caller's size tag below it
   is refused; each is pinned to the layout above, so appending a field later
   cannot move it. */
#define SCHWAY__CONFIG_SIZE_FIRST ((uint32_t)(8 + 3 * SCHWAY__P))
#define SCHWAY__VERSIONS_SIZE_FIRST 32u
#define SCHWAY__PROFILE_SIZE_FIRST 8u /* a literal: appended fields leave it alone */
#define SCHWAY__PROFILE_SIZE_FLAGS 12u /* flags ended the released v4 profile */
#define SCHWAY__PROFILE_SIZE_DISC_FLAGS 16u /* appended in API v7 */
#define SCHWAY__PROFILE_SIZE_BOARD 20u /* appended in API v8 */
#define SCHWAY__INFO_SIZE_FIRST 36u
#define SCHWAY__RUN_RESULT_SIZE_FIRST 24u /* a literal: appended fields leave it alone */
#define SCHWAY__INPUT_SIZE_FIRST 28u
#define SCHWAY__BUDGET_SIZE_FIRST 16u
#define SCHWAY__VIDEO_SIZE_FIRST ((uint32_t)(80 + 2 * SCHWAY__P))
#define SCHWAY__AUDIO_SIZE_FIRST ((uint32_t)(16 + 2 * SCHWAY__P))
#define SCHWAY__EXE_INFO_SIZE_FIRST 56u
#define SCHWAY__BIOS_INFO_SIZE_FIRST 40u
#define SCHWAY__FAULT_SIZE_FIRST 56u
#define SCHWAY__TTY_SIZE_FIRST ((uint32_t)(16 + 2 * SCHWAY__P))
#define SCHWAY__TRACE_SIZE_FIRST 64u
#define SCHWAY__DISC_TRACK_SIZE_FIRST ((uint32_t)sizeof(schway_disc_track))
#define SCHWAY__TOC_SIZE_FIRST ((uint32_t)sizeof(schway_toc))
#define SCHWAY__DISC_SIZE_FIRST ((uint32_t)offsetof(schway_disc, identity_size))
_Static_assert(SCHWAY__CONFIG_SIZE_FIRST == sizeof(schway_config), "config first size");
_Static_assert(SCHWAY__VERSIONS_SIZE_FIRST == sizeof(schway_versions), "versions first size");
_Static_assert(SCHWAY__PROFILE_SIZE_FIRST == offsetof(schway_profile, flags), "profile first size");
_Static_assert(SCHWAY__PROFILE_SIZE_FLAGS == offsetof(schway_profile, disc_flags), "profile flags size");
_Static_assert(SCHWAY__PROFILE_SIZE_DISC_FLAGS == offsetof(schway_profile, board), "profile disc flags size");
_Static_assert(SCHWAY__PROFILE_SIZE_BOARD == sizeof(schway_profile), "profile board size");
_Static_assert(SCHWAY__INFO_SIZE_FIRST == sizeof(schway_info), "info first size");
_Static_assert(SCHWAY__INPUT_SIZE_FIRST == offsetof(schway_input, multitap),
               "input first size");
_Static_assert(SCHWAY__RUN_RESULT_SIZE_FIRST == offsetof(schway_run_result, exit_code),
               "run_result first size");
_Static_assert(SCHWAY__BUDGET_SIZE_FIRST == sizeof(schway_budget), "budget first size");
_Static_assert(SCHWAY__VIDEO_SIZE_FIRST == sizeof(schway_video), "video first size");
_Static_assert(SCHWAY__AUDIO_SIZE_FIRST == sizeof(schway_audio), "audio first size");
_Static_assert(SCHWAY__EXE_INFO_SIZE_FIRST == sizeof(schway_exe_info), "exe_info first size");
_Static_assert(SCHWAY__BIOS_INFO_SIZE_FIRST == offsetof(schway_bios_info, status),
               "bios_info first size");
_Static_assert(offsetof(schway_bios_info, flags) == 4, "bios_info.flags");
_Static_assert(offsetof(schway_bios_info, sha256) == 8, "bios_info.sha256");
_Static_assert(offsetof(schway_bios_info, status) == 40, "bios_info.status");
_Static_assert(offsetof(schway_bios_info, region) == 44, "bios_info.region");
_Static_assert(sizeof(schway_bios_info) == 48, "bios_info size");
_Static_assert(SCHWAY__FAULT_SIZE_FIRST == sizeof(schway_fault), "fault first size");
_Static_assert(SCHWAY__TTY_SIZE_FIRST == sizeof(schway_tty), "tty first size");
_Static_assert(SCHWAY__TRACE_SIZE_FIRST == sizeof(schway_trace), "trace first size");
_Static_assert(SCHWAY__DISC_TRACK_SIZE_FIRST == sizeof(schway_disc_track), "disc track first size");
_Static_assert(SCHWAY__TOC_SIZE_FIRST == sizeof(schway_toc), "toc first size");
_Static_assert(SCHWAY__DISC_SIZE_FIRST == 8 + 4 * SCHWAY__P, "disc first size");
_Static_assert(offsetof(schway_disc_track, type) == 4, "disc track.type");
_Static_assert(offsetof(schway_disc_track, index0) == 8, "disc track.index0");
_Static_assert(offsetof(schway_disc_track, index1) == 12, "disc track.index1");
_Static_assert(offsetof(schway_disc_track, pregap) == 16, "disc track.pregap");
_Static_assert(offsetof(schway_disc_track, leadout) == 20, "disc track.leadout");
_Static_assert(offsetof(schway_disc_track, reserved0) == 24, "disc track.reserved0");
_Static_assert(sizeof(schway_disc_track) == 28, "disc track size");
_Static_assert(offsetof(schway_toc, track_count) == 4, "toc.track_count");
_Static_assert(offsetof(schway_toc, reserved0) == 8, "toc.reserved0");
_Static_assert(offsetof(schway_toc, tracks) == 12, "toc.tracks");
_Static_assert(sizeof(schway_toc) == 12 + SCHWAY_DISC_MAX_TRACKS * sizeof(schway_disc_track), "toc size");
_Static_assert(offsetof(schway_disc, reserved0) == 4, "disc.reserved0");
_Static_assert(offsetof(schway_disc, user) == 8, "disc.user");
_Static_assert(offsetof(schway_disc, read_sector) == 8 + SCHWAY__P, "disc.read_sector");
_Static_assert(offsetof(schway_disc, toc) == 8 + 2 * SCHWAY__P, "disc.toc");
_Static_assert(offsetof(schway_disc, bad_q) == 8 + 3 * SCHWAY__P, "disc.bad_q");
_Static_assert(offsetof(schway_disc, identity_size) == 8 + 4 * SCHWAY__P, "disc.identity_size");
_Static_assert(offsetof(schway_disc, reserved1) == 12 + 4 * SCHWAY__P, "disc.reserved1");
_Static_assert(offsetof(schway_disc, identity_sha256) == 16 + 4 * SCHWAY__P,
               "disc.identity_sha256");
_Static_assert(sizeof(schway_disc) == 48 + 4 * SCHWAY__P, "disc size");

/* The public fault kinds and devices are the internal ones, number for number. */
_Static_assert(SCHWAY_FAULT_NONE == SCHWAY__FAULT_NONE, "fault none");
_Static_assert(SCHWAY_FAULT_UNMAPPED_READ == SCHWAY__FAULT_UNMAPPED_READ, "fault unmapped read");
_Static_assert(SCHWAY_FAULT_UNMAPPED_WRITE == SCHWAY__FAULT_UNMAPPED_WRITE, "fault unmapped write");
_Static_assert(SCHWAY_FAULT_UNMAPPED_FETCH == SCHWAY__FAULT_UNMAPPED_FETCH, "fault unmapped fetch");
_Static_assert(SCHWAY_FAULT_MISALIGNED_READ == SCHWAY__FAULT_MISALIGNED_READ, "fault misaligned read");
_Static_assert(SCHWAY_FAULT_MISALIGNED_WRITE == SCHWAY__FAULT_MISALIGNED_WRITE,
               "fault misaligned write");
_Static_assert(SCHWAY_FAULT_MISALIGNED_FETCH == SCHWAY__FAULT_MISALIGNED_FETCH,
               "fault misaligned fetch");
_Static_assert(SCHWAY_FAULT_RESERVED_INSTRUCTION == SCHWAY__FAULT_RESERVED_INSTRUCTION,
               "fault reserved instruction");
_Static_assert(SCHWAY_FAULT_COP_UNUSABLE == SCHWAY__FAULT_COP_UNUSABLE, "fault cop unusable");
_Static_assert(SCHWAY_FAULT_EXCEPTION_LOOP == SCHWAY__FAULT_EXCEPTION_LOOP, "fault exception loop");
_Static_assert(SCHWAY_FAULT_DMA == SCHWAY__FAULT_DMA, "fault dma");
_Static_assert(SCHWAY_DEVICE_NONE == SCHWAY__DEV_NONE, "device none");
_Static_assert(SCHWAY_DEVICE_RAM == SCHWAY__DEV_RAM, "device ram");
_Static_assert(SCHWAY_DEVICE_SCRATCH == SCHWAY__DEV_SCRATCH, "device scratch");
_Static_assert(SCHWAY_DEVICE_BIOS == SCHWAY__DEV_BIOS, "device bios");
_Static_assert(SCHWAY_DEVICE_MEMCTL == SCHWAY__DEV_MEMCTL, "device memctl");
_Static_assert(SCHWAY_DEVICE_IRQ == SCHWAY__DEV_IRQ, "device irq");
_Static_assert(SCHWAY_DEVICE_DMA == SCHWAY__DEV_DMA, "device dma");
_Static_assert(SCHWAY_DEVICE_TIMER == SCHWAY__DEV_TIMER, "device timer");
_Static_assert(SCHWAY_DEVICE_CDROM == SCHWAY__DEV_CDROM, "device cdrom");
_Static_assert(SCHWAY_DEVICE_GPU == SCHWAY__DEV_GPU, "device gpu");
_Static_assert(SCHWAY_DEVICE_MDEC == SCHWAY__DEV_MDEC, "device mdec");
_Static_assert(SCHWAY_DEVICE_SIO == SCHWAY__DEV_SIO, "device sio");
_Static_assert(SCHWAY_DEVICE_SPU == SCHWAY__DEV_SPU, "device spu");
_Static_assert(SCHWAY_DEVICE_EXP1 == SCHWAY__DEV_EXP1, "device exp1");
_Static_assert(SCHWAY_DEVICE_EXP2 == SCHWAY__DEV_EXP2, "device exp2");
_Static_assert(SCHWAY_DEVICE_EXP3 == SCHWAY__DEV_EXP3, "device exp3");
_Static_assert(SCHWAY_DEVICE_GTE == SCHWAY__DEV_GTE, "device gte");
_Static_assert(SCHWAY_DEVICE_UNMAPPED == SCHWAY__DEV_UNMAPPED, "device unmapped");

/* Input structs: OK when the size tag at s is at least first and at most
   4096, and every byte past ours is zero; ERR_STRUCT_SIZE otherwise. */
schway_status schway__instance_check_size(const void *s, uint32_t first, uint32_t ours);

/* Output structs: OK when the size tag at s is at least first, with no upper
   bound; ERR_STRUCT_SIZE otherwise. */
schway_status schway__instance_check_out_size(const void *s, uint32_t first);

/* Writes min(caller's size tag, ours) bytes of the fully built struct full to
   out; bytes past ours are left as the caller set them. */
void schway__instance_write_out(void *out, const void *full, uint32_t ours);

/* Board tuple checks share the profile defaults table with state loading. */
int schway__instance_board_valid(uint32_t board);
int schway__instance_board_profile_valid(uint32_t board, uint32_t profile_flags);
void schway__instance_restore_board_identity(schway *inst);

_Static_assert(sizeof(struct schway__cop0) == 128, "cop0 size");
/* The scalar state of the cpu ends with exc_repeat at 312; the write-queue
   count and the cache arrays follow, then the non-state log pointer, which is
   aligned differently on 32-bit and 64-bit targets. */
_Static_assert(offsetof(struct schway__cpu, exc_repeat) == 312, "cpu state size");
_Static_assert(sizeof(struct schway__irq) == 8, "irq size");
_Static_assert(SCHWAY__DEV_COUNT == 18, "device count");
_Static_assert(offsetof(struct schway__fault, frame) == 16, "fault.frame");
_Static_assert(offsetof(struct schway__fault, line) == 32, "fault.line");
_Static_assert(offsetof(struct schway__fault, addr) == 48, "fault.addr");

/* Latches the first-fault record at the current frame and ticks, only while
   none is held. The line and dot stay 0 until the GPU keeps a beam. */
void schway__fault_latch(schway *inst, uint32_t kind, uint32_t device, uint32_t width,
                         uint32_t pc, uint32_t opcode, uint32_t addr);

/* Queues one TTY byte; a full ring drops it. */
void schway__tty_push(schway *inst, uint8_t byte);

/* Empties the audio ring and its dropped count. */
void schway__frame_audio_clear(schway *inst);
void schway__frame_gpu_wrap(schway *inst);
void schway__frame_gpu_reset(schway *inst, uint64_t tick);

/* CRC-32 as in Ethernet and PNG: reflected polynomial 0xEDB88320, initial
   value and final XOR 0xFFFFFFFF. Continue a running CRC by passing it back
   as crc; start from 0. */
uint32_t schway__crc32_update(uint32_t crc, const uint8_t *p, size_t n);

/* The stub kernel, the BIOS image mapped at BFC00000h while the host gives
   none, and its size in bytes. The array is generated from
   tests/fixtures/src/stub/stub.asm. */
extern const uint8_t schway__stub_kernel_image[];
extern const uint32_t schway__stub_kernel_size;

/* The test card's 15-bit colour word at display dot (x, y) for a frame
   counter value. */
uint16_t schway__testcard_pixel(uint32_t x, uint32_t y, uint32_t frame);

/* Draws the whole 320 x 240 card at VRAM (0, 0); vram is the 1024 x 512
   array, row-major. */
void schway__testcard_draw(uint16_t *vram, uint32_t frame);

#endif /* SCHWAYSTATION_INTERNAL_H */
