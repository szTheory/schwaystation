/* The runner's trace and fault text: the one formatter for a trace record and the names the fault line
   uses (docs/runner.md describes the lines). Runner-only: the core hands over numbers. */
#ifndef SCHWAYSTATION_RUNNER_TRACE_H
#define SCHWAYSTATION_RUNNER_TRACE_H

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

#include "schwaystation.h"

/* The longest line schway__trace_write_record can write, its NUL included. */
#define SCHWAY__TRACE_LINE_MAX 160u

/* Writes record r to buf as twelve tab-separated fields, with no line feed and a NUL at the end:
     frame line dot cycle pc opcode event addr width device value note
   frame, line, dot, cycle, width and note are decimal; pc, opcode, addr and value are "0x" and eight
   lowercase hex digits. Returns the length written, or -1 when buf (cap bytes) is too small or r is
   NULL. */
int schway__trace_write_record(char *buf, size_t cap, const schway_trace *r);

/* Names of the SCHWAY_TRACE_*, SCHWAY_DEVICE_* and SCHWAY_FAULT_* values: "exec", "rd", "wr", "irq" and
   "fault"; "none", "ram", "scratch", ... "unmapped"; "unmapped_read", ... "exception_loop". A value
   outside the enum is "unknown". Never NULL. */
const char *schway__trace_event_name(uint32_t event);
const char *schway__trace_device_name(uint32_t device);
const char *schway__trace_kind_name(uint32_t kind);

/* Writes the device-register histogram of inst's trace ring to out. One line per distinct
   (device, address) pair reached by a SCHWAY_TRACE_RD or SCHWAY_TRACE_WR record, in ascending
   device then address order, and then one trailer:
     iohist dev=<name> reg=0x<8 hex digits> rd=<count> wr=<count>
     iohist records=<ring count>
   The address is the record's raw 32-bit CPU virtual address; device-I/O therefore appears in its
   KSEG1 form, and guest RAM/BIOS addresses may appear too. No pc, opcode, value or line field is
   printed. Returns 0, or -1 when inst or out is NULL, the ring cannot be read or memory runs out.
   Callers keep the output local: it names guest addresses from the supplied BIOS and disc. */
int schway__trace_io_histogram(const schway *inst, FILE *out);

/* A whole-run accumulator fed one frame at a time. It counts SCHWAY_TRACE_RD and SCHWAY_TRACE_WR
   records by (device, raw address) across every drained frame, counts SCHWAY_TRACE_IRQ records,
   and keeps a fixed-size table of the distinct GPUSTAT read values and GP1 write values seen at the
   physical GPU status/control register 0x1F801814 (the KUSEG and KSEG1 aliases fold together). The
   drain feeds only records newer than the last frame it saw, so a frame is counted once even though
   the ring still holds its records. No pc, opcode, line or width is retained. */
typedef struct schway__trace_cumulative schway__trace_cumulative;

/* Allocates an empty accumulator, or returns NULL when memory runs out. */
schway__trace_cumulative *schway__trace_cumulative_create(void);

/* Releases an accumulator; NULL-safe. */
void schway__trace_cumulative_destroy(schway__trace_cumulative *acc);

/* Reads inst's ring and adds every record newer than the last drained frame. The first call adds
   every record, frame 0 included. Returns 0, or -1 when acc or inst is NULL or the ring cannot be
   read. The ring holds 4096 records, so a frame that produces more under-reports only that frame's
   earliest records; every other frame is exact. */
int schway__trace_cumulative_drain(schway__trace_cumulative *acc, const schway *inst);

/* Writes the whole-run aggregate to out: one iohist line per distinct (device, address) pair in
   ascending device then address order, then iohist irq=, iohist records= and, only when the
   4,096-pair cap or a 256-value GPU table overflowed, iohist overflow= and gpuval kind=... overflow=
   lines; then the sorted gpuval kind=rd and kind=wr value lines. The records= trailer is the
   whole-run RD/WR/IRQ total and is not capped at 4096. Returns 0, or -1 when acc or out is NULL or
   memory runs out. Keep the output local: it names guest addresses. */
int schway__trace_cumulative_write(const schway__trace_cumulative *acc, FILE *out);

#endif /* SCHWAYSTATION_RUNNER_TRACE_H */
