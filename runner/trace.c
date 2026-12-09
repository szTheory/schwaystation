/* The trace record formatter, the names of events, devices and fault kinds, and the aggregate
   device-register histogram. The runner uses it for --trace first-fault and --trace iohist. */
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
