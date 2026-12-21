/* GPU command tests enter the ports through the real bus. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "internal.h"
#include "bus.h"
#include "state.h"

#define GP0 0x1F801810u
#define GP1 0x1F801814u

static int failures;

#define CHECK(expr)                                                                               \
    do {                                                                                          \
        if (!(expr)) {                                                                            \
            fprintf(stderr, "%s:%d: %s\n", __FILE__, __LINE__, #expr);                          \
            failures++;                                                                           \
        }                                                                                         \
    } while (0)

static void *plain_alloc(void *user, size_t size)
{
    (void)user;
    return malloc(size);
}

static void plain_free(void *user, void *ptr, size_t size)
{
    (void)user;
    (void)size;
    free(ptr);
}

static schway *make_instance(void)
{
    schway_config cfg;
    memset(&cfg, 0, sizeof cfg);
    cfg.size = (uint32_t)sizeof cfg;
    cfg.allocator.alloc = plain_alloc;
    cfg.allocator.free = plain_free;
    schway *inst = NULL;
    CHECK(schway_create(&cfg, &inst) == SCHWAY_STATUS_OK);
    return inst;
}

static void write_port(schway *inst, uint32_t addr, uint32_t word)
{
    uint32_t cycles = 0u;
    CHECK(schway__bus_write(inst, addr, 4u, word, &cycles) == 0);
}

static uint32_t read_port(schway *inst, uint32_t addr)
{
    uint32_t cycles = 0u;
    uint32_t value = 0u;
    CHECK(schway__bus_read(inst, addr, 4u, &value, &cycles) == 0);
    return value;
}

/* Writes one word of RAM through the uncached segment, emptying the
   instruction cache so a rewritten word is fetched again. */
static void put_word(schway *inst, uint32_t addr, uint32_t word)
{
    uint32_t cycles = 0u;
    memset(inst->cpu.icache_valid, 0, sizeof inst->cpu.icache_valid);
    CHECK(schway__bus_write(inst, 0xA0000000u | (addr & 0x1FFFFFFFu), 4u, word, &cycles) == 0);
}

/* Runs the instruction at pc through the executor the run loop uses. */
static void step_word(schway *inst, uint32_t pc)
{
    inst->cpu.pc = pc;
    schway__cpu_step_one(inst, NULL);
}

static void put_le32(uint8_t *p, uint32_t value)
{
    p[0] = (uint8_t)value;
    p[1] = (uint8_t)(value >> 8);
    p[2] = (uint8_t)(value >> 16);
    p[3] = (uint8_t)(value >> 24);
}

struct body_offset {
    const char *wanted;
    size_t cursor;
    size_t offset;
    int found;
};

static void locate_field(void *user, const char *name, const void *data, uint32_t count,
                         uint32_t width)
{
    struct body_offset *field = (struct body_offset *)user;
    (void)data;
    if (!field->found && strcmp(name, field->wanted) == 0) {
        field->found = 1;
        field->offset = field->cursor;
    }
    field->cursor += (size_t)count * width;
}

static int corrupt_and_refuse(schway *target, schway *source, const char *name, uint32_t value)
{
    size_t size = schway_state_size(source);
    uint8_t *candidate = (uint8_t *)malloc(size);
    uint8_t *before = (uint8_t *)malloc(size);
    uint8_t *after = (uint8_t *)malloc(size);
    CHECK(candidate != NULL && before != NULL && after != NULL);
    if (candidate == NULL || before == NULL || after == NULL) {
        free(candidate);
        free(before);
        free(after);
        return 0;
    }
    CHECK(schway_save_state(source, candidate, size) == SCHWAY_STATUS_OK);
    struct body_offset field = {name, 0u, 0u, 0};
    CHECK(schway_state_visit(source, locate_field, &field) == SCHWAY_STATUS_OK);
    CHECK(field.found);
    if (!field.found) {
        free(candidate);
        free(before);
        free(after);
        return 0;
    }
    put_le32(candidate + field.offset, value);
    schway__state_seal(candidate, size);
    CHECK(schway_save_state(target, before, size) == SCHWAY_STATUS_OK);
    CHECK(schway_load_state(target, candidate, size) == SCHWAY_STATUS_ERR_STATE_FIELD);
    CHECK(schway_save_state(target, after, size) == SCHWAY_STATUS_OK);
    CHECK(memcmp(before, after, size) == 0);
    free(candidate);
    free(before);
    free(after);
    return 1;
}

static void test_state_partial_fill(void)
{
    schway *source = make_instance();
    schway *target = make_instance();
    if (source == NULL || target == NULL) {
        schway_destroy(source);
        schway_destroy(target);
        return;
    }
    write_port(source, GP0, 0x020000F8u);
    write_port(source, GP0, (7u << 16) | 19u);
    size_t size = schway_state_size(source);
    uint8_t *state = (uint8_t *)malloc(size);
    CHECK(state != NULL);
    if (state != NULL) {
        CHECK(schway_save_state(source, state, size) == SCHWAY_STATUS_OK);
        CHECK(schway_load_state(target, state, size) == SCHWAY_STATUS_OK);
        write_port(target, GP0, (2u << 16) | 17u);
        CHECK(target->vram[7][16] == 0x001Fu);
        CHECK(target->vram[8][47] == 0x001Fu);
        free(state);
    }

    schway *packet = make_instance();
    if (packet != NULL) {
        write_port(packet, GP0, 0x020000F8u);
        write_port(packet, GP0, (7u << 16) | 19u);
        CHECK(corrupt_and_refuse(target, packet, "gpu.fifo_count", 17u));
        schway_destroy(packet);
    }

    schway *transfer = make_instance();
    if (transfer != NULL) {
        write_port(transfer, GP0, 0xA0000000u);
        write_port(transfer, GP0, (6u << 16) | 100u);
        write_port(transfer, GP0, (1u << 16) | 16u);
        CHECK(corrupt_and_refuse(target, transfer, "gpu.phase", 99u));
        CHECK(corrupt_and_refuse(target, transfer, "gpu.transfer_x", SCHWAY__VRAM_W));
        schway_destroy(transfer);
    }
    schway_destroy(target);
    schway_destroy(source);
}

static void test_state_cache_roundtrip(void)
{
    schway *source = make_instance();
    schway *target = make_instance();
    if (source == NULL || target == NULL) {
        CHECK(0);
        schway_destroy(source);
        schway_destroy(target);
        return;
    }
    source->vram[0][0] = 0x1234u;
    CHECK(schway__gpu_texture_read(source, 0u, 0u) == 0x1234u);
    source->vram[0][0] = 0x5678u;
    source->vram[4][1023] = 0x3456u;
    CHECK(schway__gpu_clut_read(source, 1023u, 4u, 0u, 16u) == 0x3456u);
    source->vram[4][1023] = 0x789Au;

    size_t size = schway_state_size(source);
    uint8_t *state = (uint8_t *)malloc(size);
    CHECK(state != NULL);
    if (state != NULL) {
        CHECK(schway_save_state(source, state, size) == SCHWAY_STATUS_OK);
        CHECK(schway_load_state(target, state, size) == SCHWAY_STATUS_OK);
        CHECK(target->vram[0][0] == 0x5678u);
        CHECK(target->vram[4][1023] == 0x789Au);
        CHECK(target->gpu.texture_valid[0] == 1u);
        CHECK(target->gpu.texture_tags[0] == 0u);
        CHECK(target->gpu.texture_cache[0][0] == 0x1234u);
        CHECK(target->gpu.clut_valid == 1u);
        CHECK(target->gpu.clut_count == 16u);
        CHECK(target->gpu.clut_cache[0] == 0x3456u);
        CHECK(schway__gpu_texture_read(target, 0u, 0u) == 0x1234u);
        CHECK(schway__gpu_clut_read(target, 1023u, 4u, 0u, 16u) == 0x3456u);
        free(state);
    }

    CHECK(corrupt_and_refuse(target, source, "gpu.texture_tags", 512u));
    CHECK(corrupt_and_refuse(target, source, "gpu.clut_count", 0u));
    schway_destroy(target);
    schway_destroy(source);
}

static void test_fill_mmio(void)
{
    schway *inst = make_instance();
    if (inst == NULL) {
        return;
    }
    write_port(inst, GP0, 0x020000F8u); /* fill, RGB888 red */
    write_port(inst, GP0, (7u << 16) | 19u); /* x aligns down to 16 */
    write_port(inst, GP0, (2u << 16) | 17u); /* width rounds up to 32 */
    CHECK(inst->vram[7][15] == 0u);
    CHECK(inst->vram[7][16] == 0x001Fu);
    CHECK(inst->vram[7][47] == 0x001Fu);
    CHECK(inst->vram[7][48] == 0u);
    CHECK(inst->vram[8][16] == 0x001Fu);
    CHECK(inst->vram[9][16] == 0u);

    write_port(inst, GP0, 0x0200F800u); /* wrap at the lower-right VRAM edge */
    write_port(inst, GP0, (511u << 16) | 1009u);
    write_port(inst, GP0, (2u << 16) | 17u);
    CHECK(inst->vram[511][1008] == 0x03E0u);
    CHECK(inst->vram[511][0] == 0x03E0u);
    CHECK(inst->vram[0][1008] == 0x03E0u);
    CHECK(inst->vram[0][0] == 0x03E0u);

    write_port(inst, GP0, 0x020000F8u);
    write_port(inst, GP0, 0u);
    write_port(inst, GP0, (512u << 16) | 16u); /* height masks to zero */
    CHECK(inst->vram[0][0] == 0x03E0u);
    schway_destroy(inst);
}

static void test_partial_packet_reset(void)
{
    schway *inst = make_instance();
    if (inst == NULL) {
        return;
    }
    write_port(inst, GP0, 0x020000F8u);
    write_port(inst, GP0, (7u << 16) | 19u);
    write_port(inst, GP1, 0x01000000u); /* reset command buffer */
    write_port(inst, GP0, (2u << 16) | 17u);
    CHECK(inst->vram[7][16] == 0u);
    schway_destroy(inst);
}

static void test_register_images(void)
{
    schway *inst = make_instance();
    if (inst == NULL) {
        return;
    }
    CHECK(read_port(inst, GP1) == 0x14802000u);

    write_port(inst, GP0, 0xE1123456u);
    CHECK((read_port(inst, GP1) & 0x000007FFu) == (0x123456u & 0x7FFu));
    write_port(inst, GP0, 0xE2000000u | 0xABCDEu);
    write_port(inst, GP0, 0xE3000000u | (0x12Au << 10) | 0x155u);
    write_port(inst, GP0, 0xE4000000u | (0x1ABu << 10) | 0x2AAu);
    write_port(inst, GP0, 0xE5000000u | 0x234567u);
    write_port(inst, GP0, 0xE6000003u);

    write_port(inst, GP1, 0x10000002u);
    uint32_t peeked = 0u;
    CHECK(schway__gpu_peek(inst, GP0, 4u, &peeked) == 0);
    CHECK(peeked == 0xABCDEu);
    CHECK(read_port(inst, GP0) == 0xABCDEu);
    write_port(inst, GP1, 0x10000003u);
    CHECK(read_port(inst, GP0) == ((0x12Au << 10) | 0x155u));
    write_port(inst, GP1, 0x10000004u);
    CHECK(read_port(inst, GP0) == ((0x1ABu << 10) | 0x2AAu));
    write_port(inst, GP1, 0x10000005u);
    CHECK(read_port(inst, GP0) == (0x234567u & 0x003FFFFFu));
    write_port(inst, GP1, 0x10000007u);
    CHECK(read_port(inst, GP0) == 2u);
    write_port(inst, GP1, 0x10000006u); /* unknown query preserves the latch */
    CHECK(read_port(inst, GP0) == 2u);
    CHECK((read_port(inst, GP1) & 0x00001800u) == 0x00001800u);

    write_port(inst, GP1, 0x09000000u);
    write_port(inst, GP0, 0xE1000800u);
    CHECK((read_port(inst, GP1) & 0x00008000u) == 0u);
    write_port(inst, GP1, 0x09000001u);
    write_port(inst, GP0, 0xE1000800u);
    CHECK((read_port(inst, GP1) & 0x00008000u) != 0u);
    write_port(inst, GP1, 0x09000000u);
    CHECK((read_port(inst, GP1) & 0x00008000u) != 0u);
    write_port(inst, GP0, 0xE1000000u);
    CHECK((read_port(inst, GP1) & 0x00008000u) == 0u);

    write_port(inst, GP0, 0x1F000000u);
    CHECK((read_port(inst, GP1) & 0x01000000u) != 0u);
    CHECK((inst->irq.stat & (1u << 1)) != 0u);
    write_port(inst, GP1, 0x02000000u);
    CHECK((read_port(inst, GP1) & 0x01000000u) == 0u);
    CHECK((inst->irq.stat & (1u << 1)) == 0u);

    write_port(inst, GP1, 0x09000001u);
    write_port(inst, GP0, 0x1F000000u);
    write_port(inst, GP1, 0x00000000u);
    CHECK(read_port(inst, GP1) == 0x14802000u);
    CHECK((inst->irq.stat & (1u << 1)) == 0u);
    CHECK(inst->gpu.allow_2mb == 1u);
    schway_destroy(inst);

    schway *v0 = make_instance();
    if (v0 == NULL) {
        return;
    }
    schway_profile profile;
    memset(&profile, 0, sizeof profile);
    profile.size = (uint32_t)sizeof profile;
    profile.region = SCHWAY_REGION_NTSC_U;
    profile.flags = SCHWAY_PROFILE_GPU_V0;
    CHECK(schway_set_profile(v0, &profile) == SCHWAY_STATUS_OK);
    write_port(v0, GP1, 0x09000001u);
    CHECK(v0->gpu.allow_2mb == 0u);
    write_port(v0, GP0, 0xE1000800u);
    CHECK((read_port(v0, GP1) & 0x00008000u) == 0u);
    schway_destroy(v0);
}

static void test_dma_ready_budget(void)
{
    schway *inst = make_instance();
    uint32_t status = read_port(inst, GP1);
    CHECK((status & ((1u << 26) | (1u << 28))) == ((1u << 26) | (1u << 28)));
    CHECK((status & (1u << 25)) == 0u);

    write_port(inst, GP1, 0x04000001u);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) != 0u);
    CHECK((inst->dma.dreq & (1u << 2)) != 0u);

    write_port(inst, GP1, 0x04000002u);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) != 0u);
    CHECK((inst->dma.dreq & (1u << 2)) != 0u);

    write_port(inst, GP0, 0x020000FFu);
    write_port(inst, GP0, 0u);
    write_port(inst, GP0, 0x00010001u);
    uint64_t deadline = schway__gpu_next(inst);
    CHECK(deadline > inst->ticks);
    CHECK(deadline != UINT64_MAX);
    status = read_port(inst, GP1);
    CHECK((status & ((1u << 26) | (1u << 28))) == 0u);
    CHECK((status & (1u << 25)) == 0u);
    CHECK((inst->dma.dreq & (1u << 2)) == 0u);

    schway__gpu_event(inst, deadline);
    CHECK(schway__gpu_peek(inst, GP1, 4u, &status) == 0);
    CHECK((status & ((1u << 26) | (1u << 28))) == ((1u << 26) | (1u << 28)));
    CHECK((status & (1u << 25)) != 0u);
    CHECK((inst->dma.dreq & (1u << 2)) != 0u);

    write_port(inst, GP1, 0x04000001u);
    write_port(inst, GP0, 0x020000FFu);
    write_port(inst, GP0, 0u);
    write_port(inst, GP0, 0x00010001u);
    deadline = schway__gpu_next(inst);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) != 0u);
    CHECK((status & ((1u << 26) | (1u << 28))) == 0u);
    CHECK((inst->dma.dreq & (1u << 2)) != 0u);
    CHECK(deadline > inst->ticks);
    schway__gpu_event(inst, deadline);

    write_port(inst, GP1, 0x04000003u);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) == 0u);
    write_port(inst, GP1, 0x04000000u);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) == 0u);
    write_port(inst, GP0, 0x020000FFu);
    write_port(inst, GP0, 0u);
    write_port(inst, GP0, 0x00010001u);
    status = read_port(inst, GP1);
    CHECK((status & (1u << 25)) == 0u);
    CHECK((status & (1u << 26)) == 0u);
    CHECK((status & (1u << 28)) != 0u);
    schway_destroy(inst);
}

/* The test-hook observation counters are fed where the access happens. Two
   GPUSTAT reads from one program counter are one polling-loop iteration, so the
   loop time is the gap between them; a GP1 05h write that moves the display
   start is a flip. None of it may reach the machine state. */
static void test_io_stats(void)
{
    schway *inst = make_instance();
    if (inst == NULL) {
        return;
    }
    CHECK(inst->io_stats.gpustat_reads_total == 0u);
    /* The counters are off until a test hook asks for them, so a production run
       pays nothing; this case is that hook. */
    inst->io_stats.enabled = 1u;

    inst->cpu.pc = 0x8004E844u;
    uint32_t first = read_port(inst, GP1);
    CHECK(inst->io_stats.gpustat_reads_total == 1u);
    CHECK(inst->io_stats.gpustat_poll_reads == 0u);
    CHECK(inst->io_stats.gpustat_last_value == first);
    CHECK(inst->io_stats.gpustat_poll_pc == 0u);

    inst->cpu.pc = 0x8004E844u;
    (void)read_port(inst, GP1);
    CHECK(inst->io_stats.gpustat_reads_total == 2u);
    CHECK(inst->io_stats.gpustat_poll_reads == 1u);
    CHECK(inst->io_stats.gpustat_poll_pc == 0x8004E844u);
    CHECK(inst->io_stats.gpustat_b26_set + inst->io_stats.gpustat_b28_set != 0u);

    /* A field wait masks bit 31 and leaves when it toggles, so the transition
       count is that loop's exit count. */
    CHECK(inst->io_stats.gpustat_b31_changes == 0u);
    write_port(inst, GP1, 0x08000020u);
    inst->cpu.pc = 0x8004E844u;
    (void)read_port(inst, GP1);
    CHECK(inst->io_stats.gpustat_value_changes != 0u);

    CHECK(inst->io_stats.gp1_05_writes == 0u);
    write_port(inst, GP1, 0x05000000u);
    CHECK(inst->io_stats.gp1_05_writes == 1u);
    CHECK(inst->io_stats.gp1_05_changes == 1u);
    write_port(inst, GP1, 0x05000000u);
    CHECK(inst->io_stats.gp1_05_writes == 2u);
    CHECK(inst->io_stats.gp1_05_changes == 1u);
    write_port(inst, GP1, 0x05000800u);
    CHECK(inst->io_stats.gp1_05_writes == 3u);
    CHECK(inst->io_stats.gp1_05_changes == 2u);

    /* Each watched branch keeps its own slot, so two conditional branches in
       the range never share a sum: an always-taken BGEZ and an
       always-falling-through BEQ, each with the operands it compared and where
       control went (the target when taken, pc+8 when not). */
    /* Timer 1's COUNT is what a polling loop compares, so the counter keeps
       the raw value the most recent read returned, and a taken branch
       snapshots it. */
    uint32_t timer1 = read_port(inst, 0x1F801110u);
    CHECK(inst->io_stats.timer1_last_read == timer1);
    inst->io_stats.branch_watch_lo = 0x80001000u;
    inst->io_stats.branch_watch_hi = 0x80001000u + 96u;
    inst->cpu.watch_lo = 0x80001000u;
    inst->cpu.watch_hi = 0x80001000u + 96u;
    inst->cpu.r[1] = 0x7FFFFFFFu;
    put_word(inst, 0x80001000u, 0x04210001u); /* BGEZ r1, +1 */
    step_word(inst, 0x80001000u);
    CHECK(inst->io_stats.branch_watch_hits == 1u);
    CHECK(inst->io_stats.branch_unslotted == 0u);
    CHECK(inst->io_stats.branch_slots[0].pc == 0x80001000u);
    CHECK(inst->io_stats.branch_slots[0].taken == 1u);
    CHECK(inst->io_stats.branch_slots[0].fallthrough == 0u);
    CHECK(inst->io_stats.branch_slots[0].last_a == 0x7FFFFFFFu);
    CHECK(inst->io_stats.branch_slots[0].last_b == 0u);
    CHECK(inst->io_stats.branch_slots[0].last_target == 0x80001008u);
    /* The taken commit's own snapshot: operands, raw Timer 1 count and
       destination. */
    CHECK(inst->io_stats.branch_slots[0].taken_transitions == 1u);
    CHECK(inst->io_stats.branch_slots[0].taken_a == 0x7FFFFFFFu);
    CHECK(inst->io_stats.branch_slots[0].taken_b == 0u);
    CHECK(inst->io_stats.branch_slots[0].taken_timer1 == timer1);
    CHECK(inst->io_stats.branch_slots[0].taken_target == 0x80001008u);

    inst->cpu.r[2] = 0x11111111u;
    inst->cpu.r[3] = 0x22222222u;
    inst->cpu.branch_take = 0u; /* a fresh fetch, not the previous branch's delay slot */
    put_word(inst, 0x80001004u, 0x10430001u); /* BEQ r2, r3, +1 */
    step_word(inst, 0x80001004u);
    CHECK(inst->io_stats.branch_watch_hits == 2u);
    CHECK(inst->io_stats.branch_slots[1].pc == 0x80001004u);
    CHECK(inst->io_stats.branch_slots[1].taken == 0u);
    CHECK(inst->io_stats.branch_slots[1].fallthrough == 1u);
    CHECK(inst->io_stats.branch_slots[1].last_a == 0x11111111u);
    CHECK(inst->io_stats.branch_slots[1].last_b == 0x22222222u);
    CHECK(inst->io_stats.branch_slots[1].last_target == 0x8000100Cu);

    /* A fall-through takes no taken snapshot: its own taken fields stay zero,
       and the other slot's taken snapshot is untouched. */
    CHECK(inst->io_stats.branch_slots[1].taken_transitions == 0u);
    CHECK(inst->io_stats.branch_slots[1].taken_a == 0u);
    CHECK(inst->io_stats.branch_slots[0].taken_transitions == 1u);
    CHECK(inst->io_stats.branch_slots[0].taken_a == 0x7FFFFFFFu);
    /* The two branches are separate slots, not one sum. */
    CHECK(inst->io_stats.branch_slots[0].taken + inst->io_stats.branch_slots[1].taken == 1u);

    /* A jump in the range always goes but is not conditional, so it counts as
       neither and consumes no slot. */
    put_word(inst, 0x80001008u, 0x08000410u); /* J 80001040h */
    step_word(inst, 0x80001008u);
    CHECK(inst->io_stats.branch_watch_hits == 2u);
    CHECK(inst->io_stats.branch_slots[2].pc == 0u);
    /* A conditional branch outside the range is not counted. */
    inst->cpu.branch_take = 0u;
    put_word(inst, 0x80001064u, 0x10000001u); /* BEQ r0, r0, +1 */
    step_word(inst, 0x80001064u);
    CHECK(inst->io_stats.branch_watch_hits == 2u);
    CHECK(inst->io_stats.branch_unslotted == 0u);

    /* The control the transition diagnosis depends on: the same branch, taken
       once and then falling through. The taken snapshot must hold the values
       from the taken commit while the last-hit fields move, otherwise a later
       fall-through overwrites the very transition being read. */
    inst->cpu.r[1] = 0x80000000u; /* negative, so BGEZ falls through */
    inst->cpu.branch_take = 0u;
    step_word(inst, 0x80001000u);
    CHECK(inst->io_stats.branch_watch_hits == 3u);
    CHECK(inst->io_stats.branch_slots[0].taken == 1u);
    CHECK(inst->io_stats.branch_slots[0].fallthrough == 1u);
    CHECK(inst->io_stats.branch_slots[0].taken_transitions == 1u);
    CHECK(inst->io_stats.branch_slots[0].taken_a == 0x7FFFFFFFu);
    CHECK(inst->io_stats.branch_slots[0].taken_b == 0u);
    CHECK(inst->io_stats.branch_slots[0].taken_timer1 == timer1);
    CHECK(inst->io_stats.branch_slots[0].taken_target == 0x80001008u);
    CHECK(inst->io_stats.branch_slots[0].last_a == 0x80000000u);
    schway_destroy(inst);
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: schwaystation-test-gpu <case>\n");
        return 2;
    }
    if (strcmp(argv[1], "fill_mmio") == 0) {
        test_fill_mmio();
    } else if (strcmp(argv[1], "partial_packet_reset") == 0) {
        test_partial_packet_reset();
    } else if (strcmp(argv[1], "register_images") == 0) {
        test_register_images();
    } else if (strcmp(argv[1], "state_partial_fill") == 0) {
        test_state_partial_fill();
    } else if (strcmp(argv[1], "state_cache_roundtrip") == 0) {
        test_state_cache_roundtrip();
    } else if (strcmp(argv[1], "dma_ready_budget") == 0) {
        test_dma_ready_budget();
    } else if (strcmp(argv[1], "io_stats") == 0) {
        test_io_stats();
    } else {
        fprintf(stderr, "unknown GPU case: %s\n", argv[1]);
        return 2;
    }
    if (failures != 0) {
        fprintf(stderr, "GPU test %s: %d assertion(s) failed\n", argv[1], failures);
        return 1;
    }
    return 0;
}
