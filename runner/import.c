#include "import.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The PJM sizes and offsets. Source: TASVideos, "EmulatorResources/PSXjin/PJM" (accessed
   2026-12-15): a fixed little-endian header, an author string, then one fixed-size record per
   frame with a control byte after all ports. The header length is 0x34 + authorLength, but the
   controller-data offset at 0x02C is authoritative. */
enum {
    PJM_SIGNATURE = 0x000,
    PJM_VERSION = 0x004,
    PJM_FLAGS = 0x00C,
    PJM_PORT1_TYPE = 0x00E,
    PJM_PORT2_TYPE = 0x00F,
    PJM_FRAMES = 0x010,
    PJM_SAVESTATE_OFFSET = 0x018,
    PJM_CONTROLLER_OFFSET = 0x02C,
    PJM_AUTHOR_LENGTH = 0x030,
    PJM_HEADER_MIN = 0x034
};

/* Header flag bits. Source: PSXjin PsxCommon.h MOVIE_FLAG_*, cited in 23-RESEARCH.md section 1. */
#define PJM_FLAG_FROM_SAVESTATE 0x0002u
#define PJM_FLAG_TEXT_FORMAT 0x0040u

/* Controller type codes. Source: PSXjin PSEmu_Plugin_Defs.h PSE_PAD_TYPE_*, cited in
   23-RESEARCH.md section 1. */
#define PJM_PAD_STANDARD 0x04u
#define PJM_PAD_ANALOG 0x07u
#define PJM_PAD_NONE 0x08u

static schway__import_status set_error(schway__import_error *error, schway__import_status status,
                                       uint32_t line, const char *message)
{
    if (error != NULL) {
        error->line = line;
        (void)snprintf(error->message, sizeof error->message, "%s", message);
    }
    return status;
}

static schway__import_status invalid(schway__import_error *error, uint32_t line,
                                     const char *format, ...)
{
    if (error != NULL) {
        va_list arguments;
        error->line = line;
        va_start(arguments, format);
        (void)vsnprintf(error->message, sizeof error->message, format, arguments);
        va_end(arguments);
    }
    return SCHWAY__IMPORT_INVALID;
}

static uint16_t little16(const uint8_t *bytes)
{
    return (uint16_t)(bytes[0] | ((uint16_t)bytes[1] << 8));
}

static uint32_t little32(const uint8_t *bytes)
{
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) | ((uint32_t)bytes[2] << 16) |
           ((uint32_t)bytes[3] << 24);
}

/* Reads the whole file into one allocation no larger than the 64 MiB cap. The extra-byte probe
   distinguishes a file that grew while being read. */
static schway__import_status read_file(const char *path, uint8_t **out_bytes, size_t *out_size,
                                       schway__import_error *error)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL) {
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot open the PJM file");
    }
    if (fseek(file, 0L, SEEK_END) != 0) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot size the PJM file");
    }
    long length = ftell(file);
    if (length < 0L || fseek(file, 0L, SEEK_SET) != 0) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot size the PJM file");
    }
    if ((uint64_t)length > SCHWAY__IMPORT_MAX_ARCHIVE_BYTES) {
        (void)fclose(file);
        return invalid(error, 0u, "PJM file exceeds 64 MiB");
    }
    size_t size = (size_t)length;
    uint8_t *bytes = (uint8_t *)malloc(size != 0u ? size : 1u);
    if (bytes == NULL) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_MEMORY, 0u, "out of memory reading the PJM file");
    }
    size_t read_size = fread(bytes, 1u, size, file);
    int extra = fgetc(file);
    int read_error = ferror(file);
    int close_error = fclose(file);
    if (read_size != size || read_error || extra != EOF || close_error != 0) {
        free(bytes);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot read the PJM file");
    }
    *out_bytes = bytes;
    *out_size = size;
    return SCHWAY__IMPORT_OK;
}

/* The bytes one port costs in a frame record, or 0 when the type is unsupported. Source:
   23-RESEARCH.md section 1, per-frame records. */
static uint32_t port_width(uint8_t type)
{
    switch (type) {
    case PJM_PAD_STANDARD: return 2u;
    case PJM_PAD_ANALOG: return 6u;
    case PJM_PAD_NONE: return 0u;
    default: return 0u;
    }
}

/* Reads one port's record into a button mask and the script's lx,ly,rx,ry axes. */
static void read_port(uint8_t type, const uint8_t *bytes, uint16_t *mask, uint8_t axes[4])
{
    *mask = 0u;
    for (size_t axis = 0u; axis < 4u; axis++) {
        axes[axis] = 128u;
    }
    if (type == PJM_PAD_NONE) {
        return;
    }
    *mask = little16(bytes);
    if (type == PJM_PAD_ANALOG) {
        axes[0] = bytes[2];
        axes[1] = bytes[3];
        axes[2] = bytes[4];
        axes[3] = bytes[5];
    }
}

/* The documented glyph order, mapped to the active-high bits the shared parser accepts. The PJM
   button mask uses the same layout with bits 1 and 2 of byte 0 undefined. Source:
   docs/runner.md "Input scripts"; 23-RESEARCH.md section 1. */
static const struct {
    char glyph;
    uint16_t bit;
} IMPORT_GLYPHS[] = {
    {'U', 1u << 4},  {'D', 1u << 6},  {'L', 1u << 7},  {'R', 1u << 5},
    {'S', 1u << 3},  {'s', 1u << 0},  {'T', 1u << 12}, {'O', 1u << 13},
    {'X', 1u << 14}, {'Q', 1u << 15}, {'1', 1u << 10}, {'2', 1u << 11},
    {'3', 1u << 8},  {'4', 1u << 9},  {'<', 1u << 1},  {'>', 1u << 2},
};

static void format_port(char *out, size_t capacity, uint8_t type, uint16_t mask,
                        const uint8_t axes[4])
{
    if (type == PJM_PAD_NONE) {
        (void)snprintf(out, capacity, ".");
        return;
    }
    char glyphs[sizeof IMPORT_GLYPHS + 1u];
    size_t used = 0u;
    for (size_t i = 0u; i < sizeof IMPORT_GLYPHS / sizeof IMPORT_GLYPHS[0]; i++) {
        if ((mask & IMPORT_GLYPHS[i].bit) != 0u) {
            glyphs[used++] = IMPORT_GLYPHS[i].glyph;
        }
    }
    if (used == 0u) {
        glyphs[used++] = '.';
    }
    glyphs[used] = '\0';
    if (type == PJM_PAD_STANDARD) {
        (void)snprintf(out, capacity, "digital:%s:128,128,128,128", glyphs);
    } else {
        (void)snprintf(out, capacity, "dualshock:%s:%u,%u,%u,%u", glyphs, (unsigned)axes[0],
                       (unsigned)axes[1], (unsigned)axes[2], (unsigned)axes[3]);
    }
}

/* Names the first set control function so a refusal says what the movie asks for. Bit order from
   PsxCommon.h MOVIE_CTRL_*, cited in 23-RESEARCH.md section 1. */
static const char *control_name(uint8_t control, char *scratch, size_t capacity)
{
    static const char *const names[] = {
        "Reset", "lid", "SIO-IRQ", "SPU-IRQ", "cheats", "RE2/3", "Parasite-Eve-2"
    };
    for (size_t bit = 0u; bit < sizeof names / sizeof names[0]; bit++) {
        if ((control & (uint8_t)(1u << bit)) != 0u) {
            return names[bit];
        }
    }
    (void)snprintf(scratch, capacity, "control function 0x%02x", (unsigned)control);
    return scratch;
}

static schway__import_status grow_events(schway__input_event **events, size_t *capacity,
                                         size_t needed, schway__import_error *error)
{
    if (needed <= *capacity) {
        return SCHWAY__IMPORT_OK;
    }
    size_t next = *capacity == 0u ? 16u : *capacity * 2u;
    if (next < needed) {
        next = needed;
    }
    if (next > SCHWAY__IMPORT_MAX_FRAMES) {
        next = SCHWAY__IMPORT_MAX_FRAMES;
    }
    if (next > SIZE_MAX / sizeof **events) {
        return set_error(error, SCHWAY__IMPORT_MEMORY, 0u, "the imported schedule is too large");
    }
    schway__input_event *grown =
        (schway__input_event *)realloc(*events, next * sizeof *grown);
    if (grown == NULL) {
        return set_error(error, SCHWAY__IMPORT_MEMORY, 0u, "out of memory importing the PJM file");
    }
    *events = grown;
    *capacity = next;
    return SCHWAY__IMPORT_OK;
}

schway__import_status schway__import_pjm(const char *path, schway__input_movie *out,
                                         schway__import_error *error)
{
    if (path == NULL || out == NULL) {
        return invalid(error, 0u, "invalid PJM import argument");
    }
    out->events = NULL;
    out->count = 0u;

    uint8_t *bytes = NULL;
    size_t size = 0u;
    schway__import_status status = read_file(path, &bytes, &size, error);
    if (status != SCHWAY__IMPORT_OK) {
        return status;
    }
    if (size < PJM_HEADER_MIN) {
        free(bytes);
        return invalid(error, 0u, "PJM header is truncated");
    }
    if (memcmp(bytes + PJM_SIGNATURE, "PJM ", 4u) != 0) {
        free(bytes);
        return invalid(error, 0u, "file is not a PJM movie");
    }
    uint32_t version = little32(bytes + PJM_VERSION);
    if (version != 2u) {
        free(bytes);
        return invalid(error, 0u, "unsupported PJM version %lu; only version 2 binary is supported",
                       (unsigned long)version);
    }
    uint16_t flags = little16(bytes + PJM_FLAGS);
    uint32_t savestate_offset = little32(bytes + PJM_SAVESTATE_OFFSET);
    if ((flags & PJM_FLAG_FROM_SAVESTATE) != 0u || savestate_offset != 0u) {
        free(bytes);
        return invalid(error, 0u, "the movie starts from a savestate and cannot be imported");
    }
    if ((flags & PJM_FLAG_TEXT_FORMAT) != 0u) {
        free(bytes);
        return invalid(error, 0u, "the PJM text format is unsupported; re-save it as binary");
    }
    uint32_t frames = little32(bytes + PJM_FRAMES);
    if (frames == 0u || frames > SCHWAY__IMPORT_MAX_FRAMES) {
        free(bytes);
        return invalid(error, 0u, "PJM frame count must be 1 to %lu",
                       (unsigned long)SCHWAY__IMPORT_MAX_FRAMES);
    }
    uint8_t port1_type = bytes[PJM_PORT1_TYPE];
    uint8_t port2_type = bytes[PJM_PORT2_TYPE];
    uint32_t width1 = port_width(port1_type);
    uint32_t width2 = port_width(port2_type);
    if (width1 == 0u && port1_type != PJM_PAD_NONE) {
        free(bytes);
        return invalid(error, 0u, "unsupported PJM controller type 0x%02x", (unsigned)port1_type);
    }
    if (width2 == 0u && port2_type != PJM_PAD_NONE) {
        free(bytes);
        return invalid(error, 0u, "unsupported PJM controller type 0x%02x", (unsigned)port2_type);
    }
    uint32_t author_length = little32(bytes + PJM_AUTHOR_LENGTH);
    uint64_t header_length = (uint64_t)PJM_HEADER_MIN + (uint64_t)author_length;
    if (header_length > (uint64_t)size) {
        free(bytes);
        return invalid(error, 0u, "PJM header is truncated");
    }
    uint32_t controller_offset = little32(bytes + PJM_CONTROLLER_OFFSET);
    if ((uint64_t)controller_offset < header_length) {
        free(bytes);
        return invalid(error, 0u, "PJM controller-data offset is inside the header");
    }
    if ((uint64_t)controller_offset > (uint64_t)size) {
        free(bytes);
        return invalid(error, 0u, "PJM controller-data offset is beyond the file");
    }
    uint32_t frame_bytes = width1 + width2 + 1u;
    uint64_t required = (uint64_t)frames * (uint64_t)frame_bytes;
    uint64_t available = (uint64_t)size - (uint64_t)controller_offset;
    if (required > available) {
        free(bytes);
        return invalid(error, 0u, "PJM record data is truncated");
    }

    schway__input_event *events = NULL;
    size_t count = 0u;
    size_t capacity = 0u;
    schway_input previous;
    memset(&previous, 0, sizeof previous);
    int have_previous = 0;
    const uint8_t *record = bytes + controller_offset;
    for (uint32_t index = 0u; index < frames; index++) {
        uint16_t mask1 = 0u;
        uint16_t mask2 = 0u;
        uint8_t axes1[4];
        uint8_t axes2[4];
        read_port(port1_type, record, &mask1, axes1);
        record += width1;
        read_port(port2_type, record, &mask2, axes2);
        record += width2;
        uint8_t control = *record++;
        if (control != 0u) {
            char scratch[32];
            const char *name = control_name(control, scratch, sizeof scratch);
            free(events);
            free(bytes);
            return invalid(error, index + 1u, "PJM control function %s is unsupported", name);
        }
        uint16_t undefined = (uint16_t)((mask1 & 0x0006u) | (mask2 & 0x0006u));
        if (undefined != 0u) {
            free(events);
            free(bytes);
            return invalid(error, index + 1u, "undefined PJM button bit 0x%04x",
                           (unsigned)undefined);
        }
        char port1[64];
        char port2[64];
        format_port(port1, sizeof port1, port1_type, mask1, axes1);
        format_port(port2, sizeof port2, port2_type, mask2, axes2);
        char line[192];
        (void)snprintf(line, sizeof line, "%lu p1=%s p2=%s", (unsigned long)(index + 1u), port1,
                       port2);
        schway__input_event event;
        int present = 0;
        const char *reason = NULL;
        if (!schway__inputs_parse_line(line, index + 1u, &event, &present, &reason) ||
            present == 0) {
            free(events);
            free(bytes);
            return invalid(error, index + 1u, "PJM record is invalid: %s",
                           reason != NULL ? reason : "no input record");
        }
        if (have_previous && schway__inputs_same(&previous, &event.input)) {
            continue;
        }
        status = grow_events(&events, &capacity, count + 1u, error);
        if (status != SCHWAY__IMPORT_OK) {
            free(events);
            free(bytes);
            return status;
        }
        events[count++] = event;
        previous = event.input;
        have_previous = 1;
    }
    free(bytes);
    out->events = events;
    out->count = count;
    if (error != NULL) {
        error->line = 0u;
        error->message[0] = '\0';
    }
    return SCHWAY__IMPORT_OK;
}
