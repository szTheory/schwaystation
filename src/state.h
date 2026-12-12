/* The internal state walk. One field list drives six passes over the same
   bytes: SIZE counts them, WRITE stores the fields, VALIDATE reads the bytes
   and range-checks every field without touching the instance, APPLY reads
   them into the fields, RECORD emits each field's name, offset, width, count
   and bounds for the tests' rejection sweep, and VISIT hands each field to
   the public visitor. VALIDATE and APPLY walk the same list over the same
   buffer, so once VALIDATE passes, APPLY cannot fail (ARCHITECTURE
   section 5).

   Every multi-byte value is written one byte at a time, least significant
   first, so the bytes are the same on every platform. Not installed. */
#ifndef SCHWAYSTATION_STATE_H
#define SCHWAYSTATION_STATE_H

#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "internal.h"

/* The header ahead of the body: magic (8 bytes), state format,
   behaviour revision, total size and body CRC-32 (u32 each). The body CRC
   covers every byte after it. */
#define SCHWAY__STATE_HEADER_SIZE 24u

/* The public options struct the _with entry points accept. A released caller
   passes the minimum size tag; a later field append grows the struct without
   moving that minimum, so older callers keep working. */
#define SCHWAY__STATE_OPTIONS_SIZE_FIRST 16u
_Static_assert(SCHWAY__STATE_OPTIONS_SIZE_FIRST == 16u,
               "the released options size tag stays 16 bytes across appends");
_Static_assert(sizeof(struct schway_state_options) >= SCHWAY__STATE_OPTIONS_SIZE_FIRST,
               "schway_state_options covers the released size tag");

/* One field as RECORD reports it: offset from the start of the state, width
   of one value in bytes, number of values, and the inclusive range VALIDATE
   accepts for each. */
struct schway__state_field {
    const char *name;
    uint32_t offset;
    uint32_t width;
    uint32_t count;
    uint64_t min, max;
};

/* Writes up to cap field records to out and returns how many fields the
   state has (which may exceed cap); 0 for NULL. */
size_t schway__state_record(const schway *inst, struct schway__state_field *out, size_t cap);

/* Recomputes the body checksum of a state buffer of size bytes, so a test
   can change one field and still reach the range checks. */
void schway__state_seal(void *buf, size_t size);

enum {
    SCHWAY__STATE_SIZE,
    SCHWAY__STATE_WRITE,
    SCHWAY__STATE_VALIDATE,
    SCHWAY__STATE_APPLY,
    SCHWAY__STATE_RECORD,
    SCHWAY__STATE_VISIT
};

struct schway__state_io {
    int mode;
    uint32_t flags;                   /* SCHWAY_STATE_* selected for this walk */
    uint8_t *w;                       /* WRITE cursor */
    const uint8_t *r;                 /* VALIDATE and APPLY cursor */
    size_t n;                         /* SIZE and RECORD: bytes counted so far */
    int bad;                          /* VALIDATE: a range or cross-field rule failed */
    const char *bad_detail;           /* VALIDATE: first field or failed rule */
    uint32_t bad_frame_bounds;        /* VALIDATE: failed frame-bound rule has values */
    uint64_t bad_ticks;               /* VALIDATE: ticks attached to frame-bound failure */
    uint64_t bad_frame_end;           /* VALIDATE: deadline attached to frame-bound failure */
    uint64_t bad_frame_max;           /* VALIDATE: frame maximum attached to failure */
    int disc_mismatch;                /* VALIDATE: host disc identity differs */
    uint32_t cpu_cause;               /* VALIDATE: CAUSE bits carried to the IRQ fields */
    uint32_t irq_stat, irq_mask;      /* VALIDATE: the saved interrupt registers */
    uint8_t pad_multitap[2];           /* VALIDATE: candidate tap topology */
    uint8_t tap_tx_mode[2];            /* VALIDATE: candidate tap FSM fields */
    uint8_t tap_tx_index[2];
    uint8_t tap_tx_endpoint[2];
    uint8_t tap_tx_request[2];
    uint8_t tap_tx_command[2];
    uint8_t tap_slot_mask[2];
    uint8_t card_tx_active[2];         /* VALIDATE: candidate SIO/card transaction flags */
    uint8_t card_tx_endpoint[2];       /* VALIDATE: candidate SIO/card endpoints */
    struct schway__state_field *rec;  /* RECORD: output, or NULL to only count */
    size_t rec_cap;                   /* RECORD: capacity of rec */
    size_t rec_n;                     /* RECORD: fields seen, which may exceed rec_cap */
    schway_state_visitor visitor;     /* VISIT */
    void *user;                       /* VISIT */
};

static inline void schway__state_mark_bad(struct schway__state_io *io, const char *detail)
{
    if (io->mode == SCHWAY__STATE_VALIDATE && io->bad == 0) {
        io->bad = 1;
        io->bad_detail = detail;
    }
}

static inline void schway__state_mark_bad_frame_bounds(struct schway__state_io *io,
                                                       const char *detail, uint64_t ticks,
                                                       uint64_t frame_end, uint64_t frame_max)
{
    if (io->mode == SCHWAY__STATE_VALIDATE && io->bad == 0) {
        io->bad = 1;
        io->bad_detail = detail;
        io->bad_frame_bounds = 1u;
        io->bad_ticks = ticks;
        io->bad_frame_end = frame_end;
        io->bad_frame_max = frame_max;
    }
}

static inline void schway__state_record_one(struct schway__state_io *io, const char *name,
                                            uint32_t width, uint32_t count, uint64_t min,
                                            uint64_t max)
{
    if (io->rec != NULL && io->rec_n < io->rec_cap) {
        struct schway__state_field *f = &io->rec[io->rec_n];
        f->name = name;
        f->offset = (uint32_t)io->n;
        f->width = width;
        f->count = count;
        f->min = min;
        f->max = max;
    }
    io->rec_n++;
}

/* Moves one value of width bytes, little-endian, bounded to [min, max].
   Returns the value: v for SIZE, WRITE, RECORD and VISIT, the decoded value
   for VALIDATE and APPLY. */
static inline uint64_t schway__state_field_io(struct schway__state_io *io, const char *name,
                                              uint64_t v, uint32_t width, uint64_t min,
                                              uint64_t max)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, width, 1u, min, max);
        io->n += width;
        return v;
    case SCHWAY__STATE_SIZE:
        io->n += width;
        return v;
    case SCHWAY__STATE_VISIT:
        return v;
    case SCHWAY__STATE_WRITE:
        for (uint32_t i = 0; i < width; i++) {
            io->w[i] = (uint8_t)(v >> (8u * i));
        }
        io->w += width;
        return v;
    default:
        v = 0u;
        for (uint32_t i = 0; i < width; i++) {
            v |= (uint64_t)io->r[i] << (8u * i);
        }
        io->r += width;
        if (io->mode == SCHWAY__STATE_VALIDATE && (v < min || v > max)) {
            schway__state_mark_bad(io, name);
        }
        return v;
    }
}

/* A cross-field rule: in VALIDATE, a false check records its source expression. */
static inline void schway__state_check_named(struct schway__state_io *io, const char *detail,
                                             int ok)
{
    if (!ok) {
        schway__state_mark_bad(io, detail);
    }
}

#define schway__state_check(io, ok) schway__state_check_named((io), #ok, (ok))

static inline uint32_t schway__state_u32(struct schway__state_io *io, const char *name,
                                         uint32_t *v, uint32_t min, uint32_t max)
{
    if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, name, v, 1u, 4u);
        return *v;
    }
    uint32_t x = (uint32_t)schway__state_field_io(io, name, *v, 4u, min, max);
    if (io->mode == SCHWAY__STATE_APPLY) {
        *v = x;
    }
    return x;
}

static inline uint64_t schway__state_u64(struct schway__state_io *io, const char *name,
                                         uint64_t *v, uint64_t min, uint64_t max)
{
    if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, name, v, 1u, 8u);
        return *v;
    }
    uint64_t x = schway__state_field_io(io, name, *v, 8u, min, max);
    if (io->mode == SCHWAY__STATE_APPLY) {
        *v = x;
    }
    return x;
}

/* An array of count halfwords, one field: RECORD and VISIT see it once. */
static inline void schway__state_u16_array(struct schway__state_io *io, const char *name,
                                           uint16_t *a, uint32_t count, uint16_t min,
                                           uint16_t max)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, 2u, count, min, max);
        io->n += (size_t)count * 2u;
        return;
    case SCHWAY__STATE_SIZE:
        io->n += (size_t)count * 2u;
        return;
    case SCHWAY__STATE_VISIT:
        io->visitor(io->user, name, a, count, 2u);
        return;
    case SCHWAY__STATE_WRITE:
        for (uint32_t i = 0; i < count; i++) {
            io->w[2u * i] = (uint8_t)(a[i] & 0xFFu);
            io->w[2u * i + 1u] = (uint8_t)(a[i] >> 8);
        }
        io->w += (size_t)count * 2u;
        return;
    default:
        for (uint32_t i = 0; i < count; i++) {
            uint16_t x = (uint16_t)(io->r[2u * i] | (io->r[2u * i + 1u] << 8));
            if (io->mode == SCHWAY__STATE_APPLY) {
                a[i] = x;
            } else if (x < min || x > max) {
                schway__state_mark_bad(io, name);
            }
        }
        io->r += (size_t)count * 2u;
        return;
    }
}

/* An array of count words, one field, as the halfword helper above. */
static inline void schway__state_u32_array(struct schway__state_io *io, const char *name,
                                           uint32_t *a, uint32_t count, uint32_t min,
                                           uint32_t max)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, 4u, count, min, max);
        io->n += (size_t)count * 4u;
        return;
    case SCHWAY__STATE_SIZE:
        io->n += (size_t)count * 4u;
        return;
    case SCHWAY__STATE_VISIT:
        io->visitor(io->user, name, a, count, 4u);
        return;
    case SCHWAY__STATE_WRITE:
        for (uint32_t i = 0; i < count; i++) {
            for (uint32_t k = 0; k < 4u; k++) {
                io->w[4u * i + k] = (uint8_t)(a[i] >> (8u * k));
            }
        }
        io->w += (size_t)count * 4u;
        return;
    default:
        for (uint32_t i = 0; i < count; i++) {
            uint32_t x = (uint32_t)io->r[4u * i] | ((uint32_t)io->r[4u * i + 1u] << 8) |
                         ((uint32_t)io->r[4u * i + 2u] << 16) |
                         ((uint32_t)io->r[4u * i + 3u] << 24);
            if (io->mode == SCHWAY__STATE_APPLY) {
                a[i] = x;
            } else if (x < min || x > max) {
                schway__state_mark_bad(io, name);
            }
        }
        io->r += (size_t)count * 4u;
        return;
    }
}

/* An array of count bytes, one field. */
static inline void schway__state_u8_array(struct schway__state_io *io, const char *name,
                                          uint8_t *a, uint32_t count, uint8_t min, uint8_t max)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, 1u, count, min, max);
        io->n += count;
        return;
    case SCHWAY__STATE_SIZE:
        io->n += count;
        return;
    case SCHWAY__STATE_VISIT:
        io->visitor(io->user, name, a, count, 1u);
        return;
    case SCHWAY__STATE_WRITE:
        memcpy(io->w, a, count);
        io->w += count;
        return;
    default:
        for (uint32_t i = 0; i < count; i++) {
            uint8_t x = io->r[i];
            if (io->mode == SCHWAY__STATE_APPLY) {
                a[i] = x;
            } else if (x < min || x > max) {
                schway__state_mark_bad(io, name);
            }
        }
        io->r += count;
        return;
    }
}

/* A raw block of count bytes, one field. Every byte value is legal (card
   images), so VALIDATE only advances the cursor and the body CRC covers
   corruption; no per-byte check and no allocation. */
static inline void schway__state_block(struct schway__state_io *io, const char *name,
                                       uint8_t *a, uint32_t count)
{
    switch (io->mode) {
    case SCHWAY__STATE_RECORD:
        schway__state_record_one(io, name, 1u, count, 0u, UINT8_MAX);
        io->n += count;
        return;
    case SCHWAY__STATE_SIZE:
        io->n += count;
        return;
    case SCHWAY__STATE_VISIT:
        io->visitor(io->user, name, a, count, 1u);
        return;
    case SCHWAY__STATE_WRITE:
        memcpy(io->w, a, count);
        io->w += count;
        return;
    case SCHWAY__STATE_VALIDATE:
        io->r += count;
        return;
    default: /* SCHWAY__STATE_APPLY */
        memcpy(a, io->r, count);
        io->r += count;
        return;
    }
}

/* A fixed byte identity is serialized and validated against the current
   instance, but APPLY never replaces the receiver's identity. */
static inline void schway__state_match_u8_array(struct schway__state_io *io, const char *name,
                                                const uint8_t *bytes, uint32_t count)
{
    if (io->mode == SCHWAY__STATE_RECORD) {
        schway__state_record_one(io, name, 1u, count, 0u, UINT8_MAX);
        io->n += count;
    } else if (io->mode == SCHWAY__STATE_SIZE) {
        io->n += count;
    } else if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, name, bytes, count, 1u);
    } else if (io->mode == SCHWAY__STATE_WRITE) {
        memcpy(io->w, bytes, count);
        io->w += count;
    } else if (io->mode == SCHWAY__STATE_VALIDATE) {
        for (uint32_t i = 0; i < count; i++) {
            uint64_t value = schway__state_field_io(io, name, bytes[i], 1u, 0u, UINT8_MAX);
            schway__state_check_named(io, name, value == bytes[i]);
        }
    } else if (io->mode == SCHWAY__STATE_APPLY) {
        io->r += count;
    }
}

/* The host identity is serialized for matching but never applied to the
   receiving instance. Callbacks and host handles remain outside the bytes. */
static inline void schway__state_disc_identity_io(struct schway__state_io *io,
                                                  const uint32_t *valid,
                                                  const uint8_t identity[32])
{
    static const char name_valid[] = "disc.identity_valid";
    static const char name_sha256[] = "disc.identity_sha256";
    if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, name_valid, valid, 1u, 4u);
    } else {
        uint32_t saved =
            (uint32_t)schway__state_field_io(io, name_valid, *valid, 4u, 0u, 1u);
        if (io->mode == SCHWAY__STATE_VALIDATE && saved <= 1u && saved != *valid) {
            io->disc_mismatch = 1;
        }
    }
    if (io->mode == SCHWAY__STATE_RECORD) {
        schway__state_record_one(io, name_sha256, 1u, 32u, 0u, UINT8_MAX);
        io->n += 32u;
    } else if (io->mode == SCHWAY__STATE_SIZE) {
        io->n += 32u;
    } else if (io->mode == SCHWAY__STATE_VISIT) {
        io->visitor(io->user, name_sha256, identity, 32u, 1u);
    } else if (io->mode == SCHWAY__STATE_WRITE) {
        memcpy(io->w, identity, 32u);
        io->w += 32u;
    } else if (io->mode == SCHWAY__STATE_VALIDATE) {
        for (uint32_t i = 0u; i < 32u; i++) {
            uint64_t saved = schway__state_field_io(io, name_sha256, identity[i], 1u, 0u,
                                                     UINT8_MAX);
            if (saved != identity[i]) io->disc_mismatch = 1;
        }
    } else if (io->mode == SCHWAY__STATE_APPLY) {
        io->r += 32u;
    }
}

#endif /* SCHWAYSTATION_STATE_H */
