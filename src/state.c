/* Save states and the public field visitor (ARCHITECTURE section 5).

   Layout. A 24-byte header, then the body:
     header  magic (8 bytes), state format (u32), behaviour revision (u32),
             total size (u32), body CRC-32 (u32)
     body    instance.frame, instance.region, instance.board, instance.ticks,
             instance.tick_acc, instance.frame_end, GPU and VRAM, CPU and cop0
             registers, the geometry engine, instance.profile_flags,
             instance.exe_loaded, the bus (RAM, scratchpad, memory control,
             unbuilt-device counters), irq, dma, the root counters and the
             first-fault record, digital pad, SIO0 transport and card protocol,
             including staged write payloads, then, only in the cards mode, the
             two primary cards' byte images and fresh bits, then SPU, CD-ROM
             and MDEC machine state
   One field list drives every pass (state.h), so they cannot drift apart. A
   struct is never copied as a whole: padding, pointers and the allocator
   never reach the bytes. The audio ring is not saved; a load empties it.
   The body CRC-32 covers every byte after the header. */
#include <string.h>

#include "state.h"
#include "state_diagnostic.h"

#define H_FORMAT 8u
#define H_BEHAVIOUR 12u
#define H_TOTAL 16u
#define H_BODY_CRC 20u

/* PNG-style magic: a high-bit byte, "PSX", CR LF, DOS end of file, LF. A
   text-mode transfer that strips the high bit or rewrites line ends breaks
   it. */
static const uint8_t state_magic[8] = {0x8Au, 0x50u, 0x53u, 0x58u, 0x0Du, 0x0Au, 0x1Au, 0x0Au};

/* Field names handed to the visitor; static, so a host may keep them. */
static const char name_frame[] = "instance.frame";
static const char name_region[] = "instance.region";
static const char name_board[] = "instance.board";
static const char name_ticks[] = "instance.ticks";
static const char name_tick_acc[] = "instance.tick_acc";
static const char name_frame_end[] = "instance.frame_end";
static const char name_profile_flags[] = "instance.profile_flags";
static const char name_exe_loaded[] = "instance.exe_loaded";
static const char name_fault_kind[] = "fault.kind";
static const char name_fault_device[] = "fault.device";
static const char name_fault_width[] = "fault.width";
static const char name_fault_note[] = "fault.note";
static const char name_fault_frame[] = "fault.frame";
static const char name_fault_ticks[] = "fault.ticks";
static const char name_fault_line[] = "fault.line";
static const char name_fault_dot[] = "fault.dot";
static const char name_fault_pc[] = "fault.pc";
static const char name_fault_opcode[] = "fault.opcode";
static const char name_fault_addr[] = "fault.addr";

/* One header field whose only valid value is v, named for the visitor record. */
static void fixed_named(struct schway__state_io *io, const char *name, uint64_t v, uint32_t width)
{
    (void)schway__state_field_io(io, name, v, width, v, v);
}

static void header_io(struct schway__state_io *io, uint32_t total)
{
    uint32_t format = SCHWAY__STATE_FORMAT |
                      (((io->flags & SCHWAY_STATE_INCLUDE_CARDS) != 0u) ? 0x80000000u : 0u);
    uint32_t behaviour = SCHWAY__BEHAVIOUR_REVISION;
    /* WRITE stores zero here; a host recomputes the CRC from the body. */
    uint32_t crc = 0u;
    /* schway__state_field_io does not call the visitor, so VISIT is explicit.
       The four-word locals are uint32_t so each is handed over as four bytes. */
    if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, "header.magic", state_magic, 8u, 1u);
        io->visitor(io->user, "header.format", &format, 1u, 4u);
        io->visitor(io->user, "header.behaviour_revision", &behaviour, 1u, 4u);
        io->visitor(io->user, "header.total", &total, 1u, 4u);
        io->visitor(io->user, "header.crc", &crc, 1u, 4u);
        return;
    }
    for (uint32_t i = 0; i < sizeof state_magic; i++) {
        fixed_named(io, "header.magic", state_magic[i], 1u);
    }
    fixed_named(io, "header.format", format, 4u);
    fixed_named(io, "header.behaviour_revision", behaviour, 4u);
    fixed_named(io, "header.total", total, 4u);
    /* Checked against the body before VALIDATE runs; any value passes here. */
    (void)schway__state_field_io(io, "header.crc", 0u, 4u, 0u, UINT32_MAX);
}

/* The first-fault record: the kind and device are the known ones. */
static void fault_io(struct schway__state_io *io, struct schway__fault *f)
{
    (void)schway__state_u32(io, name_fault_kind, &f->kind, SCHWAY__FAULT_NONE,
                            SCHWAY__FAULT_DMA);
    (void)schway__state_u32(io, name_fault_device, &f->device, 0u, SCHWAY__DEV_COUNT - 1u);
    (void)schway__state_u32(io, name_fault_width, &f->width, 0u, 4u);
    (void)schway__state_u32(io, name_fault_note, &f->note, 0u, UINT32_MAX);
    (void)schway__state_u64(io, name_fault_frame, &f->frame, 0u, SCHWAY__STATE_FRAME_MAX);
    (void)schway__state_u64(io, name_fault_ticks, &f->ticks, 0u, SCHWAY__STATE_TICKS_MAX);
    (void)schway__state_u32(io, name_fault_line, &f->line, 0u, UINT32_MAX);
    (void)schway__state_u32(io, name_fault_dot, &f->dot, 0u, UINT32_MAX);
    (void)schway__state_u32(io, name_fault_pc, &f->pc, 0u, UINT32_MAX);
    (void)schway__state_u32(io, name_fault_opcode, &f->opcode, 0u, UINT32_MAX);
    (void)schway__state_u32(io, name_fault_addr, &f->addr, 0u, UINT32_MAX);
}

/* The cards-included mode: the two primary memory cards' raw bytes and fresh
   bits (bit 3 of the slot flags). Multitap sockets B-D and the generation
   counters stay outside the bytes. APPLY sets bit 3 with an explicit mask so
   every other flag bit stays with the receiver, then bumps both generations
   so a host that persists cards writes the restored image. */
static void cards_io(struct schway__state_io *io, schway *inst)
{
    if ((io->flags & SCHWAY_STATE_INCLUDE_CARDS) == 0u) {
        return;
    }
    static const char bytes_name[2][18] = {
        "card.slot1.bytes", "card.slot2.bytes"
    };
    static const char fresh_name[2][18] = {
        "card.slot1.fresh", "card.slot2.fresh"
    };
    struct schway__card_slot *slot[2] = {&inst->card.slot[0], &inst->card.slot[4]};
    for (uint32_t k = 0u; k < 2u; k++) {
        uint32_t fresh = (slot[k]->flags >> 3) & 1u;
        schway__state_block(io, bytes_name[k], slot[k]->bytes, SCHWAY__CARD_SIZE);
        (void)schway__state_u32(io, fresh_name[k], &fresh, 0u, 1u);
        if (io->mode == SCHWAY__STATE_APPLY) {
            slot[k]->flags = (slot[k]->flags & ~0x08u) | (fresh << 3);
            slot[k]->generation++;
        }
    }
}

static void body_io(struct schway__state_io *io, schway *inst)
{
    uint64_t den = schway__instance_frame_den(inst->region);
    (void)schway__state_u64(io, name_frame, &inst->frame, 0u, SCHWAY__STATE_FRAME_MAX);
    /* A state loads only into an instance of the same region. */
    (void)schway__state_u32(io, name_region, &inst->region, inst->region, inst->region);
    uint32_t board = schway__state_u32(io, name_board, &inst->board, 0u, SCHWAY_BOARD_PM41_2);
    uint64_t ticks = schway__state_u64(io, name_ticks, &inst->ticks, 0u, SCHWAY__STATE_TICKS_MAX);
    (void)schway__state_u64(io, name_tick_acc, &inst->tick_acc, 0u, den - 1u);
    /* Keep the saved frame horizon for the cross-field check after the
       execution mode is read below. */
    uint64_t frame_max = schway__instance_frame_max(inst->region);
    uint64_t frame_end =
        schway__state_u64(io, name_frame_end, &inst->frame_end, 0u,
                          SCHWAY__STATE_TICKS_MAX + frame_max);
    schway__gpu_state_io(io, inst, ticks);
    uint64_t cycle = schway__cpu_state_io(io, inst);
    schway__gte_state_io(io, inst, cycle);
    uint32_t profile_flags = schway__state_u32(io, name_profile_flags, &inst->profile_flags, 0u,
                                                31u);
    schway__state_check_named(io, name_profile_flags,
                              (profile_flags & ~(SCHWAY_PROFILE_DEBUG_PORT |
                                                 SCHWAY_PROFILE_CD_LICENSED |
                                                 SCHWAY_PROFILE_GPU_V0 |
                                                 SCHWAY_PROFILE_CD_UNLOCK |
                                                 SCHWAY_PROFILE_FAST_BOOT)) == 0u);
    /* Explicit board/GPU pairs are checked when selected. Older profile
       sizes can change the GPU flag while inheriting the current board, so
       both values must be valid independently when loading a state. */
    schway__state_check_named(io, "instance.board", schway__instance_board_valid(board));
    uint32_t exe_loaded = schway__state_u32(io, name_exe_loaded, &inst->exe_loaded, 0u, 1u);
    /* Loaded execution can stop at the first instruction boundary after the
       nominal frame deadline. Keep that normal overrun bounded by one maximum
       instruction. The no-content path uses frame_end as its actual stop
       point, so its state must keep the deadline ahead of ticks. */
    if (!((ticks <= frame_end && frame_end - ticks <= frame_max) ||
          (exe_loaded != 0u && ticks > frame_end &&
           ticks - frame_end <= SCHWAY__INSN_CYCLES_MAX))) {
        schway__state_mark_bad_frame_bounds(io, "instance.frame_bounds", ticks, frame_end,
                                            frame_max);
    }
    schway__state_disc_identity_io(io, &inst->disc_host.identity_valid,
                                   inst->disc_host.identity_sha256);
    schway__bus_state_io(io, inst);
    schway__state_check_named(io, "irq.cause_status_mask",
                              ((io->cpu_cause & 0x00000400u) != 0u) ==
                                  ((io->irq_stat & io->irq_mask & SCHWAY__IRQ_BITS) != 0u));
    schway__dma_state_io(io, inst, ticks);
    schway__timers_state_io(io, inst);
    fault_io(io, &inst->fault);
    schway__pad_state_io(io, inst);
    schway__sio_state_io(io, inst, ticks);
    schway__card_state_io(io, inst);
    cards_io(io, inst);
    schway__spu_state_io(io, inst, ticks);
    schway__cdrom_state_io(io, inst, ticks);
    schway__mdec_state_io(io, inst, ticks);
}

/* The whole state, in the order the format fixes. */
static void state_io(struct schway__state_io *io, schway *inst, uint32_t total)
{
    header_io(io, total);
    body_io(io, inst);
}

/* SIZE, WRITE, RECORD and VISIT only read through the field pointers, and an
   instance is never a const object, so walking a const instance is defined.
   The pointer is copied, not cast, to say so once. */
static schway *walkable(const schway *inst)
{
    schway *w;
    memcpy(&w, &inst, sizeof w);
    return w;
}

static uint32_t get_u32(const uint8_t *b)
{
    return (uint32_t)b[0] | ((uint32_t)b[1] << 8) | ((uint32_t)b[2] << 16) |
           ((uint32_t)b[3] << 24);
}

static uint32_t body_crc(const uint8_t *b, size_t size)
{
    return schway__crc32_update(0u, b + SCHWAY__STATE_HEADER_SIZE,
                                size - SCHWAY__STATE_HEADER_SIZE);
}

/* SIZE for one options mask. The four _with entry points share it so the size
   always matches the bytes their write, load and visit walks move. */
static size_t state_size_flags(const schway *inst, uint32_t flags)
{
    struct schway__state_io io;
    memset(&io, 0, sizeof io);
    io.mode = SCHWAY__STATE_SIZE;
    io.flags = flags;
    state_io(&io, walkable(inst), 0u);
    return io.n;
}

/* Validates a size-tagged options struct before any instance field is read:
   NULL means default flags, a short tag is ERR_STRUCT_SIZE, and a nonzero
   reserved word or a flag outside allowed is ERR_ARGUMENT. */
static schway_status state_options(const schway_state_options *options, uint32_t allowed,
                                   uint32_t *flags)
{
    *flags = 0u;
    if (options == NULL) {
        return SCHWAY_STATUS_OK;
    }
    if (schway__instance_check_size(options, SCHWAY__STATE_OPTIONS_SIZE_FIRST,
                                    (uint32_t)sizeof *options) != SCHWAY_STATUS_OK) {
        return SCHWAY_STATUS_ERR_STRUCT_SIZE;
    }
    if (options->reserved0 != 0u || options->reserved1 != 0u) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    if ((options->flags & ~allowed) != 0u) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    *flags = options->flags;
    return SCHWAY_STATUS_OK;
}

size_t schway_state_size(const schway *inst)
{
    if (inst == NULL) {
        return 0u;
    }
    return state_size_flags(inst, 0u);
}

size_t schway__state_record(const schway *inst, struct schway__state_field *out, size_t cap)
{
    size_t size = schway_state_size(inst);
    if (size == 0u) {
        return 0u;
    }
    struct schway__state_io io;
    memset(&io, 0, sizeof io);
    io.mode = SCHWAY__STATE_RECORD;
    io.rec = out;
    io.rec_cap = cap;
    state_io(&io, walkable(inst), (uint32_t)size);
    return io.rec_n;
}

void schway__state_seal(void *buf, size_t size)
{
    uint8_t *b = (uint8_t *)buf;
    if (b == NULL || size < SCHWAY__STATE_HEADER_SIZE) {
        return;
    }
    uint32_t crc = body_crc(b, size);
    for (uint32_t i = 0; i < 4u; i++) {
        b[H_BODY_CRC + i] = (uint8_t)(crc >> (8u * i));
    }
}

static schway_status save_state_flags(const schway *inst, uint32_t flags, void *buf, size_t size)
{
    if (inst == NULL || buf == NULL) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    if (inst->disc_host.attached != 0u && inst->disc_host.identity_valid == 0u) {
        return SCHWAY_STATUS_ERR_STATE_DISC;
    }
    size_t need = state_size_flags(inst, flags);
    if (size < need) {
        return SCHWAY_STATUS_ERR_BUFFER_TOO_SMALL;
    }
    struct schway__state_io io;
    memset(&io, 0, sizeof io);
    io.mode = SCHWAY__STATE_WRITE;
    io.flags = flags;
    io.w = (uint8_t *)buf;
    state_io(&io, walkable(inst), (uint32_t)need);
    schway__state_seal(buf, need);
    return SCHWAY_STATUS_OK;
}

schway_status schway_save_state(const schway *inst, void *buf, size_t size)
{
    return save_state_flags(inst, 0u, buf, size);
}

schway_status schway_save_state_with(const schway *inst, const schway_state_options *options,
                                     void *buf, size_t size)
{
    uint32_t flags;
    schway_status status = state_options(options, SCHWAY_STATE_INCLUDE_CARDS, &flags);
    if (status != SCHWAY_STATUS_OK) {
        return status;
    }
    return save_state_flags(inst, flags, buf, size);
}

schway_status schway__state_load_diagnostic(schway *inst, const void *buf, size_t size,
                                            struct schway__state_diagnostic *diagnostic,
                                            uint32_t flags)
{
    const uint8_t *b = (const uint8_t *)buf;
    if (diagnostic != NULL) {
        memset(diagnostic, 0, sizeof *diagnostic);
    }
    if (inst == NULL || b == NULL) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    if (size < sizeof state_magic || memcmp(b, state_magic, sizeof state_magic) != 0) {
        return SCHWAY_STATUS_ERR_STATE_MAGIC;
    }
    if (size < SCHWAY__STATE_HEADER_SIZE) {
        return SCHWAY_STATUS_ERR_STATE_FIELD;
    }
    if (get_u32(b + H_FORMAT) !=
        (SCHWAY__STATE_FORMAT |
         (((flags & SCHWAY_STATE_INCLUDE_CARDS) != 0u) ? 0x80000000u : 0u))) {
        return SCHWAY_STATUS_ERR_STATE_VERSION;
    }
    if (get_u32(b + H_BEHAVIOUR) != SCHWAY__BEHAVIOUR_REVISION) {
        return SCHWAY_STATUS_ERR_STATE_BEHAVIOUR;
    }
    size_t need = state_size_flags(inst, flags);
    if (size != need || get_u32(b + H_TOTAL) != (uint32_t)need) {
        return SCHWAY_STATUS_ERR_STATE_FIELD;
    }
    if (get_u32(b + H_BODY_CRC) != body_crc(b, size)) {
        return SCHWAY_STATUS_ERR_STATE_CRC;
    }
    if ((flags & SCHWAY_STATE_LOAD_IGNORE_DISC) == 0u &&
        inst->disc_host.attached != 0u && inst->disc_host.identity_valid == 0u) {
        return SCHWAY_STATUS_ERR_STATE_DISC;
    }
    /* VALIDATE walks the same fields over the same bytes that APPLY reads
       and writes nothing, so a refused state has changed nothing. */
    struct schway__state_io io;
    memset(&io, 0, sizeof io);
    io.mode = SCHWAY__STATE_VALIDATE;
    io.flags = flags;
    io.r = b;
    state_io(&io, inst, (uint32_t)need);
    if (io.bad) {
        if (diagnostic != NULL) {
            diagnostic->detail = io.bad_detail;
            diagnostic->has_frame_bounds = io.bad_frame_bounds;
            diagnostic->ticks = io.bad_ticks;
            diagnostic->frame_end = io.bad_frame_end;
            diagnostic->frame_max = io.bad_frame_max;
        }
        return SCHWAY_STATUS_ERR_STATE_FIELD;
    }
    if (io.disc_mismatch != 0 && (flags & SCHWAY_STATE_LOAD_IGNORE_DISC) == 0u) {
        return SCHWAY_STATUS_ERR_STATE_DISC;
    }
    /* APPLY cannot fail. */
    io.mode = SCHWAY__STATE_APPLY;
    io.r = b;
    state_io(&io, inst, (uint32_t)need);
    schway__instance_restore_board_identity(inst);
    schway__sched_sync(inst);
    schway__sched_recalc(inst);
    schway__frame_audio_clear(inst);
    return SCHWAY_STATUS_OK;
}

schway_status schway_load_state(schway *inst, const void *buf, size_t size)
{
    return schway__state_load_diagnostic(inst, buf, size, NULL, 0u);
}

schway_status schway_load_state_with(schway *inst, const schway_state_options *options,
                                     const void *buf, size_t size)
{
    uint32_t flags;
    schway_status status = state_options(
        options, SCHWAY_STATE_INCLUDE_CARDS | SCHWAY_STATE_LOAD_IGNORE_DISC, &flags);
    if (status != SCHWAY_STATUS_OK) {
        return status;
    }
    return schway__state_load_diagnostic(inst, buf, size, NULL, flags);
}

static schway_status visit_state_flags(const schway *inst, uint32_t flags,
                                       schway_state_visitor visitor, void *user)
{
    if (inst == NULL || visitor == NULL) {
        return SCHWAY_STATUS_ERR_ARGUMENT;
    }
    struct schway__state_io io;
    memset(&io, 0, sizeof io);
    io.mode = SCHWAY__STATE_VISIT;
    io.flags = flags;
    io.visitor = visitor;
    io.user = user;
    state_io(&io, walkable(inst), (uint32_t)state_size_flags(inst, flags));
    return SCHWAY_STATUS_OK;
}

schway_status schway_state_visit(const schway *inst, schway_state_visitor visitor, void *user)
{
    return visit_state_flags(inst, 0u, visitor, user);
}

schway_status schway_state_visit_with(const schway *inst, const schway_state_options *options,
                                      schway_state_visitor visitor, void *user)
{
    uint32_t flags;
    schway_status status = state_options(options, SCHWAY_STATE_INCLUDE_CARDS, &flags);
    if (status != SCHWAY_STATUS_OK) {
        return status;
    }
    return visit_state_flags(inst, flags, visitor, user);
}

size_t schway_state_size_with(const schway *inst, const schway_state_options *options)
{
    uint32_t flags;
    /* Unlike save, load and visit, a NULL options pointer is not "default
       flags" here: the release convention is 0 for any unusable input, since
       the return type carries no status. */
    if (inst == NULL || options == NULL) {
        return 0u;
    }
    if (state_options(options, SCHWAY_STATE_INCLUDE_CARDS, &flags) != SCHWAY_STATUS_OK) {
        return 0u;
    }
    return state_size_flags(inst, flags);
}
