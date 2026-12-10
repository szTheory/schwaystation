/* The trace record formatter, the names of events, devices and fault kinds, the aggregate
   device-register histogram, and the whole-run cumulative accumulator with its bounded GPU value
   table. The runner uses it for --trace first-fault, --trace iohist and --trace iohist-cumulative. */
#include "trace.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

const char *schway__trace_event_name(uint32_t event)
{
    switch (event) {
    case SCHWAY_TRACE_EXEC:
        return "exec";
    case SCHWAY_TRACE_RD:
        return "rd";
    case SCHWAY_TRACE_WR:
        return "wr";
    case SCHWAY_TRACE_IRQ:
        return "irq";
    case SCHWAY_TRACE_FAULT:
        return "fault";
    default:
        return "unknown";
    }
}

const char *schway__trace_device_name(uint32_t device)
{
    switch (device) {
    case SCHWAY_DEVICE_NONE:
        return "none";
    case SCHWAY_DEVICE_RAM:
        return "ram";
    case SCHWAY_DEVICE_SCRATCH:
        return "scratch";
    case SCHWAY_DEVICE_BIOS:
        return "bios";
    case SCHWAY_DEVICE_MEMCTL:
        return "memctl";
    case SCHWAY_DEVICE_IRQ:
        return "irq";
    case SCHWAY_DEVICE_DMA:
        return "dma";
    case SCHWAY_DEVICE_TIMER:
        return "timer";
    case SCHWAY_DEVICE_CDROM:
        return "cdrom";
    case SCHWAY_DEVICE_GPU:
        return "gpu";
    case SCHWAY_DEVICE_MDEC:
        return "mdec";
    case SCHWAY_DEVICE_SIO:
        return "sio";
    case SCHWAY_DEVICE_SPU:
        return "spu";
    case SCHWAY_DEVICE_EXP1:
        return "exp1";
    case SCHWAY_DEVICE_EXP2:
        return "exp2";
    case SCHWAY_DEVICE_EXP3:
        return "exp3";
    case SCHWAY_DEVICE_GTE:
        return "gte";
    case SCHWAY_DEVICE_UNMAPPED:
        return "unmapped";
    default:
        return "unknown";
    }
}

const char *schway__trace_kind_name(uint32_t kind)
{
    switch (kind) {
    case SCHWAY_FAULT_NONE:
        return "none";
    case SCHWAY_FAULT_UNMAPPED_READ:
        return "unmapped_read";
    case SCHWAY_FAULT_UNMAPPED_WRITE:
        return "unmapped_write";
    case SCHWAY_FAULT_UNMAPPED_FETCH:
        return "unmapped_fetch";
    case SCHWAY_FAULT_MISALIGNED_READ:
        return "misaligned_read";
    case SCHWAY_FAULT_MISALIGNED_WRITE:
        return "misaligned_write";
    case SCHWAY_FAULT_MISALIGNED_FETCH:
        return "misaligned_fetch";
    case SCHWAY_FAULT_RESERVED_INSTRUCTION:
        return "reserved_instruction";
    case SCHWAY_FAULT_COP_UNUSABLE:
        return "cop_unusable";
    case SCHWAY_FAULT_EXCEPTION_LOOP:
        return "exception_loop";
    case SCHWAY_FAULT_DMA:
        return "dma";
    default:
        return "unknown";
    }
}

int schway__trace_write_record(char *buf, size_t cap, const schway_trace *r)
{
    if (buf == NULL || r == NULL || cap == 0u) {
        return -1;
    }
    int n = snprintf(buf, cap, "%llu\t%lu\t%lu\t%llu\t0x%08lx\t0x%08lx\t%s\t0x%08lx\t%lu\t%s\t0x%08lx\t%lu",
                     (unsigned long long)r->frame, (unsigned long)r->line, (unsigned long)r->dot,
                     (unsigned long long)r->cycle, (unsigned long)r->pc, (unsigned long)r->opcode,
                     schway__trace_event_name(r->event), (unsigned long)r->addr,
                     (unsigned long)r->width, schway__trace_device_name(r->device),
                     (unsigned long)r->value, (unsigned long)r->note);
    return n < 0 || (size_t)n >= cap ? -1 : n;
}

/* One (device, address) key's read and write counts. */
typedef struct {
    uint32_t device;
    uint32_t addr;
    unsigned long rd;
    unsigned long wr;
} io_histogram_entry;

/* Total order over the histogram keys, so the output is the same on every run. */
static int io_histogram_compare(const void *left, const void *right)
{
    const io_histogram_entry *a = (const io_histogram_entry *)left;
    const io_histogram_entry *b = (const io_histogram_entry *)right;
    if (a->device != b->device) {
        return a->device < b->device ? -1 : 1;
    }
    if (a->addr != b->addr) {
        return a->addr < b->addr ? -1 : 1;
    }
    return 0;
}

int schway__trace_io_histogram(const schway *inst, FILE *out)
{
    schway_trace record;
    io_histogram_entry *entries;
    uint32_t total = 0u;
    size_t used = 0u;

    if (inst == NULL || out == NULL) {
        return -1;
    }
    memset(&record, 0, sizeof record);
    record.size = (uint32_t)sizeof record;
    while (schway_get_trace(inst, total, &record) == SCHWAY_STATUS_OK) {
        total++;
    }
    entries = total == 0u ? NULL : (io_histogram_entry *)malloc((size_t)total * sizeof *entries);
    if (total != 0u && entries == NULL) {
        return -1;
    }
    for (uint32_t i = 0u; i < total; i++) {
        if (schway_get_trace(inst, i, &record) != SCHWAY_STATUS_OK) {
            free(entries);
            return -1;
        }
        if (record.event != SCHWAY_TRACE_RD && record.event != SCHWAY_TRACE_WR) {
            continue;
        }
        size_t at = 0u;
        while (at < used &&
               (entries[at].device != record.device || entries[at].addr != record.addr)) {
            at++;
        }
        if (at == used) {
            entries[used].device = record.device;
            entries[used].addr = record.addr;
            entries[used].rd = 0u;
            entries[used].wr = 0u;
            used++;
        }
        if (record.event == SCHWAY_TRACE_RD) {
            entries[at].rd++;
        } else {
            entries[at].wr++;
        }
    }
    if (used > 1u) {
        qsort(entries, used, sizeof *entries, io_histogram_compare);
    }
    for (size_t i = 0u; i < used; i++) {
        if (fprintf(out, "iohist dev=%s reg=0x%08lx rd=%lu wr=%lu\n",
                    schway__trace_device_name(entries[i].device),
                    (unsigned long)entries[i].addr, entries[i].rd, entries[i].wr) < 0) {
            free(entries);
            return -1;
        }
    }
    free(entries);
    return fprintf(out, "iohist records=%lu\n", (unsigned long)total) < 0 ? -1 : 0;
}

/* The cumulative accumulator's fixed bounds: at most 4096 distinct (device, address) pairs in a
   half-full open-addressing table of 8192 slots, and at most 256 distinct values per GPU kind. */
enum {
    TRACE_CUMULATIVE_IO_SLOTS = 8192,
    TRACE_CUMULATIVE_IO_MAX = 4096,
    TRACE_CUMULATIVE_GPU_MAX = 256
};

/* The physical GPU status/control register: KUSEG 0x1F801814 and KSEG1 0xBF801814 both fold here. */
#define TRACE_CUMULATIVE_GPU_REG 0x1F801814u

/* One histogram slot; a zero used flag marks a free slot. */
typedef struct {
    io_histogram_entry entry;
    int used;
} io_slot;

/* One distinct GPU register value and how many times it was seen. */
typedef struct {
    uint32_t value;
    unsigned long count;
} gpu_value_entry;

struct schway__trace_cumulative {
    io_slot io[TRACE_CUMULATIVE_IO_SLOTS];
    uint32_t io_used;
    unsigned long io_overflow;
    unsigned long irq;
    unsigned long records; /* whole-run RD/WR/IRQ total */
    gpu_value_entry gpu_rd[TRACE_CUMULATIVE_GPU_MAX];
    gpu_value_entry gpu_wr[TRACE_CUMULATIVE_GPU_MAX];
    uint32_t gpu_rd_used;
    uint32_t gpu_wr_used;
    unsigned long gpu_rd_overflow;
    unsigned long gpu_wr_overflow;
    int have_seen;
    uint64_t last_seen_frame;
};

schway__trace_cumulative *schway__trace_cumulative_create(void)
{
    return (schway__trace_cumulative *)calloc(1u, sizeof(schway__trace_cumulative));
}

void schway__trace_cumulative_destroy(schway__trace_cumulative *acc)
{
    free(acc);
}

/* The slot for (device, address): the matching one, or the first free one on its probe chain. */
static io_slot *io_slot_find(schway__trace_cumulative *acc, uint32_t device, uint32_t addr)
{
    uint32_t mask = TRACE_CUMULATIVE_IO_SLOTS - 1u;
    uint32_t at = ((device * 2654435761u) ^ (addr * 2246822519u)) & mask;
    for (uint32_t probe = 0u; probe < TRACE_CUMULATIVE_IO_SLOTS; probe++) {
        io_slot *slot = &acc->io[at];
        if (!slot->used) {
            return slot;
        }
        if (slot->entry.device == device && slot->entry.addr == addr) {
            return slot;
        }
        at = (at + 1u) & mask;
    }
    return NULL;
}

/* Adds one RD/WR record to the histogram, or counts it as overflow past the pair cap. */
static void cumulative_count_io(schway__trace_cumulative *acc, uint32_t device, uint32_t addr,
                                int is_read)
{
    io_slot *slot = io_slot_find(acc, device, addr);
    if (slot == NULL) {
        acc->io_overflow++;
        return;
    }
    if (!slot->used) {
        if (acc->io_used >= TRACE_CUMULATIVE_IO_MAX) {
            acc->io_overflow++;
            return;
        }
        slot->used = 1;
        slot->entry.device = device;
        slot->entry.addr = addr;
        slot->entry.rd = 0u;
        slot->entry.wr = 0u;
        acc->io_used++;
    }
    if (is_read) {
        slot->entry.rd++;
    } else {
        slot->entry.wr++;
    }
}

/* Adds one distinct GPU register value to its kind's bounded table, or counts overflow. */
static void cumulative_count_gpu(gpu_value_entry *table, uint32_t *used, unsigned long *overflow,
                                 uint32_t value)
{
    for (uint32_t i = 0u; i < *used; i++) {
        if (table[i].value == value) {
            table[i].count++;
            return;
        }
    }
    if (*used >= TRACE_CUMULATIVE_GPU_MAX) {
        (*overflow)++;
        return;
    }
    table[*used].value = value;
    table[*used].count = 1u;
    (*used)++;
}

/* Feeds one record into the histogram, the IRQ count and the GPU value table. */
static void cumulative_feed(schway__trace_cumulative *acc, const schway_trace *record)
{
    if (record->event == SCHWAY_TRACE_RD || record->event == SCHWAY_TRACE_WR) {
        int is_read = record->event == SCHWAY_TRACE_RD;
        acc->records++;
        cumulative_count_io(acc, record->device, record->addr, is_read);
        if ((record->addr & 0x1FFFFFFFu) == TRACE_CUMULATIVE_GPU_REG) {
            if (is_read) {
                cumulative_count_gpu(acc->gpu_rd, &acc->gpu_rd_used, &acc->gpu_rd_overflow,
                                     record->value);
            } else {
                cumulative_count_gpu(acc->gpu_wr, &acc->gpu_wr_used, &acc->gpu_wr_overflow,
                                     record->value);
            }
        }
    } else if (record->event == SCHWAY_TRACE_IRQ) {
        acc->irq++;
        acc->records++;
    }
}

int schway__trace_cumulative_drain(schway__trace_cumulative *acc, const schway *inst)
{
    schway_trace record;
    uint64_t max_frame;

    if (acc == NULL || inst == NULL) {
        return -1;
    }
    memset(&record, 0, sizeof record);
    record.size = (uint32_t)sizeof record;
    max_frame = acc->last_seen_frame;
    for (uint32_t i = 0u; schway_get_trace(inst, i, &record) == SCHWAY_STATUS_OK; i++) {
        if (acc->have_seen && record.frame <= acc->last_seen_frame) {
            continue;
        }
        if (record.frame > max_frame) {
            max_frame = record.frame;
        }
        cumulative_feed(acc, &record);
    }
    acc->have_seen = 1;
    if (max_frame > acc->last_seen_frame) {
        acc->last_seen_frame = max_frame;
    }
    return 0;
}

/* Total order over GPU values, so the output is the same on every run. */
static int gpu_value_compare(const void *left, const void *right)
{
    const gpu_value_entry *a = (const gpu_value_entry *)left;
    const gpu_value_entry *b = (const gpu_value_entry *)right;
    if (a->value != b->value) {
        return a->value < b->value ? -1 : 1;
    }
    return 0;
}

/* Writes one kind's sorted value lines, then its overflow line when the table overflowed. */
static int cumulative_write_gpu(FILE *out, const char *kind, const gpu_value_entry *table,
                                uint32_t used, unsigned long overflow)
{
    if (used > 0u) {
        gpu_value_entry *sorted = (gpu_value_entry *)malloc((size_t)used * sizeof *sorted);
        if (sorted == NULL) {
            return -1;
        }
        memcpy(sorted, table, (size_t)used * sizeof *sorted);
        qsort(sorted, used, sizeof *sorted, gpu_value_compare);
        for (uint32_t i = 0u; i < used; i++) {
            if (fprintf(out, "gpuval kind=%s reg=0x1f801814 value=0x%08lx n=%lu\n", kind,
                        (unsigned long)sorted[i].value, sorted[i].count) < 0) {
                free(sorted);
                return -1;
            }
        }
        free(sorted);
    }
    if (overflow != 0u &&
        fprintf(out, "gpuval kind=%s overflow=%lu\n", kind, overflow) < 0) {
        return -1;
    }
    return 0;
}

int schway__trace_cumulative_write(const schway__trace_cumulative *acc, FILE *out)
{
    io_histogram_entry *entries = NULL;
    size_t used = 0u;

    if (acc == NULL || out == NULL) {
        return -1;
    }
    if (acc->io_used > 0u) {
        entries = (io_histogram_entry *)malloc((size_t)acc->io_used * sizeof *entries);
        if (entries == NULL) {
            return -1;
        }
        for (uint32_t i = 0u; i < TRACE_CUMULATIVE_IO_SLOTS; i++) {
            if (acc->io[i].used) {
                entries[used++] = acc->io[i].entry;
            }
        }
        qsort(entries, used, sizeof *entries, io_histogram_compare);
        for (size_t i = 0u; i < used; i++) {
            if (fprintf(out, "iohist dev=%s reg=0x%08lx rd=%lu wr=%lu\n",
                        schway__trace_device_name(entries[i].device),
                        (unsigned long)entries[i].addr, entries[i].rd, entries[i].wr) < 0) {
                free(entries);
                return -1;
            }
        }
        free(entries);
    }
    if (fprintf(out, "iohist irq=%lu\n", acc->irq) < 0 ||
        fprintf(out, "iohist records=%lu\n", acc->records) < 0) {
        return -1;
    }
    if (acc->io_overflow != 0u &&
        fprintf(out, "iohist overflow=%lu\n", acc->io_overflow) < 0) {
        return -1;
    }
    if (cumulative_write_gpu(out, "rd", acc->gpu_rd, acc->gpu_rd_used, acc->gpu_rd_overflow) != 0 ||
        cumulative_write_gpu(out, "wr", acc->gpu_wr, acc->gpu_wr_used, acc->gpu_wr_overflow) != 0) {
        return -1;
    }
    return 0;
}
