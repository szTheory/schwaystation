#include "import.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "miniz_tinfl.h"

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

/* Header flag bits. Source: PSXjin PsxCommon.h MOVIE_FLAG_*. */
#define PJM_FLAG_FROM_SAVESTATE 0x0002u
#define PJM_FLAG_TEXT_FORMAT 0x0040u

/* Controller type codes. Source: PSXjin PSEmu_Plugin_Defs.h PSE_PAD_TYPE_*. */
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
   distinguishes a file that grew while being read. kind names the format in diagnostics. */
static schway__import_status read_file(const char *path, const char *kind, uint8_t **out_bytes,
                                       size_t *out_size, schway__import_error *error)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL) {
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot open the movie file");
    }
    if (fseek(file, 0L, SEEK_END) != 0) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot size the movie file");
    }
    long length = ftell(file);
    if (length < 0L || fseek(file, 0L, SEEK_SET) != 0) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot size the movie file");
    }
    if ((uint64_t)length > SCHWAY__IMPORT_MAX_ARCHIVE_BYTES) {
        (void)fclose(file);
        return invalid(error, 0u, "%s file exceeds 64 MiB", kind);
    }
    size_t size = (size_t)length;
    uint8_t *bytes = (uint8_t *)malloc(size != 0u ? size : 1u);
    if (bytes == NULL) {
        (void)fclose(file);
        return set_error(error, SCHWAY__IMPORT_MEMORY, 0u, "out of memory reading the movie file");
    }
    size_t read_size = fread(bytes, 1u, size, file);
    int extra = fgetc(file);
    int read_error = ferror(file);
    int close_error = fclose(file);
    if (read_size != size || read_error || extra != EOF || close_error != 0) {
        free(bytes);
        return set_error(error, SCHWAY__IMPORT_IO, 0u, "cannot read the movie file");
    }
    *out_bytes = bytes;
    *out_size = size;
    return SCHWAY__IMPORT_OK;
}

/* The bytes one port costs in a frame record, or 0 when the type is unsupported. Source:
   TASVideos "EmulatorResources/PSXjin/PJM", per-frame records. */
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
   docs/runner.md "Input scripts". */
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
   PSXjin PsxCommon.h MOVIE_CTRL_*. */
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
        return invalid(error, 0u, "invalid importer argument");
    }
    out->events = NULL;
    out->count = 0u;

    uint8_t *bytes = NULL;
    size_t size = 0u;
    schway__import_status status = read_file(path, "PJM", &bytes, &size, error);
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

/* ---- BizHawk BK2 ------------------------------------------------------------

   A BK2 movie is a zip of UTF-8 text entries. Source: TASVideos, "BizHawk/BK2Format"
   (accessed 2026-12-15), and BizHawk at fc90c78's ZipStateSaver.cs, BinaryStateLump.cs,
   Bk2Header.cs, Bk2Controller.cs and Bk2LogEntryGenerator.cs. Entries are matched by basename
   because a Unix host writes them under BizState/ while a Windows host writes them top-level.
   The Input Log LogKey names each column as "#<console>|<port 1>|<port 2>|", with control names
   separated by '|'; a frame record starts with '|' and carries the groups' values in that order.
   Every non-'.' boolean character means pressed; an axis is a decimal value up to its comma. */

enum {
    BK2_EOCD_SIGNATURE = 0x06054b50,
    BK2_CENTRAL_SIGNATURE = 0x02014b50,
    BK2_LOCAL_SIGNATURE = 0x04034b50,
    BK2_ZIP64_LOCATOR_SIGNATURE = 0x07064b50,
    BK2_MAX_ENTRIES = 64u,
    BK2_MAX_GROUPS = 3u,
    BK2_MAX_CONTROLS = 32u,
    BK2_MAX_RECORD_LINE = 4096u,
    BK2_MAX_HEADER_BYTES = 64u * 1024u,
    BK2_MAX_INPUT_LOG_BYTES = 64u * 1024u * 1024u,
    BK2_MAX_TOTAL_BYTES = 72u * 1024u * 1024u
};

typedef struct bk2_entry {
    const uint8_t *basename;
    size_t basename_length;
    uint16_t flags;
    uint16_t method;
    uint32_t compressed_size;
    uint32_t uncompressed_size;
    uint32_t local_offset;
} bk2_entry;

typedef struct bk2_control {
    int console;     /* a console-group control, recognised but never applied */
    int axis;        /* 1 for an axis value, 0 for a one-character boolean */
    uint16_t bit;    /* the port boolean's active-high glyph bit */
    int script_axis; /* 0..3 for a port axis in script order lx,ly,rx,ry */
    const char *name;
} bk2_control;

typedef struct bk2_group {
    size_t count;
    int has_axis;
    bk2_control controls[BK2_MAX_CONTROLS];
} bk2_group;

typedef struct bk2_snapshot {
    uint16_t mask[2];
    uint32_t axis[2][4];
    uint8_t present[2][4];
} bk2_snapshot;

static uint8_t ascii_lower(uint8_t value)
{
    return value >= (uint8_t)'A' && value <= (uint8_t)'Z' ? (uint8_t)(value + 32u) : value;
}

static int bk2_bytes_equal(const uint8_t *bytes, size_t length, const char *text)
{
    size_t text_length = strlen(text);
    return length == text_length && memcmp(bytes, text, text_length) == 0;
}

static int bk2_bytes_equal_ci(const uint8_t *bytes, size_t length, const char *text)
{
    size_t text_length = strlen(text);
    if (length != text_length) {
        return 0;
    }
    for (size_t i = 0u; i < length; i++) {
        if (ascii_lower(bytes[i]) != ascii_lower((uint8_t)text[i])) {
            return 0;
        }
    }
    return 1;
}

static int bk2_contains_ci(const uint8_t *bytes, size_t length, const char *needle)
{
    size_t needle_length = strlen(needle);
    if (needle_length == 0u || needle_length > length) {
        return 0;
    }
    for (size_t start = 0u; start + needle_length <= length; start++) {
        if (bk2_bytes_equal_ci(bytes + start, needle_length, needle)) {
            return 1;
        }
    }
    return 0;
}

static int bk2_basename_is(const uint8_t *basename, size_t length, const char *text)
{
    return bk2_bytes_equal(basename, length, text);
}

/* Splits the LogKey into the console, port 1 and port 2 groups. The text is mutated in place:
   '#' ends a group and '|' ends a control name. A trailing '|' is the group's delimiter, not a
   control. The grammar is BizHawk's Bk2Controller.SplitLogKey and Bk2LogEntryGenerator. */
static schway__import_status bk2_parse_logkey(char *logkey, bk2_group groups[BK2_MAX_GROUPS],
                                              size_t *out_group_count,
                                              schway__import_error *error)
{
    size_t group_total = 0u;
    for (const char *p = logkey; *p != '\0'; p++) {
        if (*p == '#') {
            group_total++;
        }
    }
    if (group_total == 0u) {
        return invalid(error, 0u, "BK2 LogKey has no control groups");
    }
    if (group_total > BK2_MAX_GROUPS) {
        return invalid(error, 0u,
                       "BK2 LogKey has %lu groups; only console, port 1 and port 2 are supported",
                       (unsigned long)group_total);
    }

    size_t group_index = 0u;
    char *cursor = logkey;
    while (*cursor == '#') {
        cursor++;
    }
    while (*cursor != '\0') {
        char *hash = strchr(cursor, '#');
        if (hash != NULL) {
            *hash = '\0';
        }
        if (group_index >= BK2_MAX_GROUPS) {
            return invalid(error, 0u, "BK2 LogKey has too many groups");
        }
        bk2_group *group = &groups[group_index];
        group->count = 0u;
        group->has_axis = 0;
        char *field = cursor;
        for (;;) {
            char *bar = strchr(field, '|');
            if (bar != NULL) {
                *bar = '\0';
            }
            if (*field == '\0') {
                if (bar == NULL || *(bar + 1) == '\0') {
                    break;
                }
                return invalid(error, 0u, "BK2 LogKey has an empty control name");
            }
            const char *name = field;
            if (group_index != 0u && name[0] == 'P' && (name[1] == '1' || name[1] == '2') &&
                name[2] == ' ') {
                name += 3;
            }
            bk2_control control;
            memset(&control, 0, sizeof control);
            control.name = field;
            int mapped = 0;
            if (group_index == 0u) {
                if (strcmp(field, "Reset") == 0 || strcmp(field, "Power") == 0 ||
                    strcmp(field, "Open Tray") == 0 || strcmp(field, "Close Tray") == 0 ||
                    strcmp(field, "Open") == 0 || strcmp(field, "Close") == 0) {
                    control.console = 1;
                    mapped = 1;
                } else if (strcmp(field, "Disk Index") == 0 ||
                           strcmp(field, "Disc Select") == 0) {
                    control.console = 1;
                    control.axis = 1;
                    mapped = 1;
                }
            } else {
                /* Both documented BizHawk PSX name sets: the older Octoshock names and the current
                   Nymashock schema, which also spells the face buttons as symbols. Source:
                   BizHawk PSXSchema.cs and Nymashock.cs at fc90c78. */
                static const struct {
                    const char *name;
                    uint16_t bit;
                } port_buttons[] = {
                    {"Up", 1u << 4},        {"Down", 1u << 6},      {"Left", 1u << 7},
                    {"Right", 1u << 5},     {"D-Pad Up", 1u << 4},  {"D-Pad Down", 1u << 6},
                    {"D-Pad Left", 1u << 7}, {"D-Pad Right", 1u << 5},
                    {"Select", 1u << 0},    {"Start", 1u << 3},
                    {"Square", 1u << 15},   {"Triangle", 1u << 12}, {"Circle", 1u << 13},
                    {"Cross", 1u << 14},    {"X", 1u << 14},
                    {"\xE2\x96\xA1", 1u << 15}, {"\xE2\x96\xB3", 1u << 12},
                    {"\xE2\x97\x8B", 1u << 13},
                    {"L1", 1u << 10},       {"R1", 1u << 11},       {"L2", 1u << 8},
                    {"R2", 1u << 9},        {"L3", 1u << 1},        {"R3", 1u << 2},
                    {"Left Stick, Button", 1u << 1}, {"Right Stick, Button", 1u << 2},
                };
                static const struct {
                    const char *name;
                    int axis;
                } port_axes[] = {
                    {"LStick X", 0}, {"LStick Y", 1}, {"RStick X", 2}, {"RStick Y", 3},
                    {"Left Stick Left / Right", 0}, {"Left Stick Up / Down", 1},
                    {"Right Stick Left / Right", 2}, {"Right Stick Up / Down", 3},
                };
                for (size_t i = 0u; i < sizeof port_axes / sizeof port_axes[0]; i++) {
                    if (strcmp(name, port_axes[i].name) == 0) {
                        control.axis = 1;
                        control.script_axis = port_axes[i].axis;
                        mapped = 1;
                        break;
                    }
                }
                for (size_t i = 0u; !mapped && i < sizeof port_buttons / sizeof port_buttons[0];
                     i++) {
                    if (strcmp(name, port_buttons[i].name) == 0) {
                        control.bit = port_buttons[i].bit;
                        mapped = 1;
                    }
                }
            }
            if (!mapped) {
                size_t shown = strlen(field);
                if (shown > 48u) {
                    shown = 48u;
                }
                return invalid(error, 0u, "unknown BK2 control name '%.*s'", (int)shown, field);
            }
            if (group->count == BK2_MAX_CONTROLS) {
                return invalid(error, 0u, "BK2 LogKey group has too many controls");
            }
            group->controls[group->count++] = control;
            if (control.axis) {
                group->has_axis = 1;
            }
            if (bar == NULL) {
                break;
            }
            field = bar + 1;
        }
        group_index++;
        if (hash == NULL) {
            break;
        }
        cursor = hash + 1;
        while (*cursor == '#') {
            cursor++;
        }
        if (*cursor == '\0') {
            break;
        }
    }
    *out_group_count = group_index;
    if (group_index != group_total) {
        return invalid(error, 0u, "BK2 LogKey group count is inconsistent");
    }
    return SCHWAY__IMPORT_OK;
}

/* Parses one '|' record line against the LogKey groups. Port values land in the group's port
   snapshot; an active console control is refused by name because our grammar has no lid or disc
   event in the imported schedule. */
static schway__import_status bk2_parse_record(const uint8_t *line, size_t length,
                                              const bk2_group groups[BK2_MAX_GROUPS],
                                              size_t group_count, uint32_t record_number,
                                              bk2_snapshot *snapshot,
                                              schway__import_error *error)
{
    memset(snapshot, 0, sizeof *snapshot);
    if (length == 0u || line[0] != (uint8_t)'|') {
        return invalid(error, record_number, "BK2 record does not start with a pipe");
    }
    size_t at = 1u;
    for (size_t group_index = 0u; group_index < group_count; group_index++) {
        const bk2_group *group = &groups[group_index];
        for (size_t control_index = 0u; control_index < group->count; control_index++) {
            const bk2_control *control = &group->controls[control_index];
            while (at < length && line[at] == (uint8_t)'|') {
                at++;
            }
            if (at >= length) {
                return invalid(error, record_number, "BK2 record ends before its controls");
            }
            if (!control->axis) {
                uint8_t value = line[at++];
                if (value != (uint8_t)'.') {
                    if (control->console) {
                        return invalid(error, record_number,
                                       "BK2 console control %s is active and cannot be imported",
                                       control->name);
                    }
                    size_t port = group_index - 1u;
                    snapshot->mask[port] =
                        (uint16_t)(snapshot->mask[port] | control->bit);
                }
            } else {
                while (at < length && line[at] == (uint8_t)' ') {
                    at++;
                }
                if (at >= length || line[at] < (uint8_t)'0' || line[at] > (uint8_t)'9') {
                    return invalid(error, record_number, "BK2 axis value is malformed");
                }
                uint32_t value = 0u;
                while (at < length && line[at] >= (uint8_t)'0' && line[at] <= (uint8_t)'9') {
                    value = value * 10u + (uint32_t)(line[at] - (uint8_t)'0');
                    if (value > 65535u) {
                        return invalid(error, record_number, "BK2 axis value exceeds 65535");
                    }
                    at++;
                }
                if (at >= length || line[at] != (uint8_t)',') {
                    return invalid(error, record_number, "BK2 axis value needs a comma");
                }
                at++;
                if (control->console) {
                    if (value != 0u) {
                        return invalid(error, record_number,
                                       "BK2 console control %s is active and cannot be imported",
                                       control->name);
                    }
                } else {
                    size_t port = group_index - 1u;
                    snapshot->axis[port][control->script_axis] = value;
                    snapshot->present[port][control->script_axis] = 1u;
                }
            }
        }
    }
    while (at < length && line[at] == (uint8_t)'|') {
        at++;
    }
    if (at != length) {
        return invalid(error, record_number, "BK2 record has trailing text");
    }
    return SCHWAY__IMPORT_OK;
}

/* The one documented axis rescale: integer round-half-up, clamped by construction. Source:
   TASVideos, "BizHawk/BK2Format"; the 0..65535 column is the pre-2.9 Nymashock stick range
   (BizHawk issue #3528). */
static uint32_t bk2_scale_axis(uint32_t value, uint32_t maximum)
{
    uint32_t scaled = (value * 255u + maximum / 2u) / maximum;
    return scaled > 255u ? 255u : scaled;
}

static int bk2_next_line(const uint8_t *text, size_t size, size_t *offset,
                         const uint8_t **line, size_t *length)
{
    if (*offset >= size) {
        return 0;
    }
    size_t start = *offset;
    size_t end = start;
    while (end < size && text[end] != (uint8_t)'\n') {
        end++;
    }
    size_t line_length = end - start;
    if (line_length != 0u && text[start + line_length - 1u] == (uint8_t)'\r') {
        line_length--;
    }
    *line = text + start;
    *length = line_length;
    *offset = end < size ? end + 1u : size;
    return 1;
}

/* Validates the zip end-of-central-directory, the central directory and every local header, and
   gathers the entry metadata. A Core* savestate entry is refused here so a savestate movie is named
   as such before any size or compression refusal. */
static schway__import_status bk2_read_entries(const uint8_t *bytes, size_t size,
                                              bk2_entry entries[BK2_MAX_ENTRIES],
                                              size_t *out_count, schway__import_error *error)
{
    if (size < 22u) {
        return invalid(error, 0u, "BK2 archive is too small to be a zip");
    }
    size_t minimum = size > 65557u ? size - 65557u : 0u;
    size_t eocd = 0u;
    int found = 0;
    for (size_t at = size - 22u + 1u; at > minimum;) {
        at--;
        if (little32(bytes + at) != BK2_EOCD_SIGNATURE) {
            continue;
        }
        uint16_t comment = little16(bytes + at + 20u);
        if ((uint64_t)at + 22u + (uint64_t)comment == (uint64_t)size) {
            eocd = at;
            found = 1;
            break;
        }
    }
    if (!found) {
        return invalid(error, 0u, "BK2 archive has no zip end-of-central-directory");
    }
    if (eocd >= 20u && little32(bytes + eocd - 20u) == BK2_ZIP64_LOCATOR_SIGNATURE) {
        return invalid(error, 0u, "BK2 ZIP64 archives are not supported");
    }
    uint16_t entry_total = little16(bytes + eocd + 10u);
    uint32_t central_size = little32(bytes + eocd + 12u);
    uint32_t central_offset = little32(bytes + eocd + 16u);
    if (entry_total == 0xFFFFu || central_size == 0xFFFFFFFFu ||
        central_offset == 0xFFFFFFFFu) {
        return invalid(error, 0u, "BK2 ZIP64 archives are not supported");
    }
    if (entry_total == 0u) {
        return invalid(error, 0u, "BK2 archive has no entries");
    }
    if (entry_total > BK2_MAX_ENTRIES) {
        return invalid(error, 0u, "BK2 archive has %u entries; at most %u are supported",
                       (unsigned)entry_total, (unsigned)BK2_MAX_ENTRIES);
    }
    if ((uint64_t)central_offset + (uint64_t)central_size > (uint64_t)size) {
        return invalid(error, 0u, "BK2 central directory is outside the archive");
    }
    size_t central_end = (size_t)central_offset + (size_t)central_size;
    size_t at = central_offset;
    size_t count = 0u;
    for (uint32_t index = 0u; index < entry_total; index++) {
        if ((uint64_t)at + 46u > (uint64_t)central_end ||
            (uint64_t)at + 46u > (uint64_t)size) {
            return invalid(error, 0u, "BK2 central directory entry is outside the archive");
        }
        if (little32(bytes + at) != BK2_CENTRAL_SIGNATURE) {
            return invalid(error, 0u, "BK2 central directory entry signature is invalid");
        }
        uint16_t flags = little16(bytes + at + 8u);
        uint16_t method = little16(bytes + at + 10u);
        uint32_t compressed_size = little32(bytes + at + 20u);
        uint32_t uncompressed_size = little32(bytes + at + 24u);
        uint32_t name_size = little16(bytes + at + 28u);
        uint32_t extra_size = little16(bytes + at + 30u);
        uint32_t comment_size = little16(bytes + at + 32u);
        uint32_t local_offset = little32(bytes + at + 42u);
        if (compressed_size == 0xFFFFFFFFu || uncompressed_size == 0xFFFFFFFFu ||
            local_offset == 0xFFFFFFFFu) {
            return invalid(error, 0u, "BK2 ZIP64 archives are not supported");
        }
        uint64_t entry_size = 46u + (uint64_t)name_size + (uint64_t)extra_size +
                              (uint64_t)comment_size;
        if ((uint64_t)at + entry_size > (uint64_t)central_end) {
            return invalid(error, 0u, "BK2 central directory entry is outside the archive");
        }
        const uint8_t *name = bytes + at + 46u;
        size_t basename_start = 0u;
        for (size_t i = 0u; i < name_size; i++) {
            if (name[i] == (uint8_t)'/') {
                basename_start = i + 1u;
            }
        }
        const uint8_t *basename = name + basename_start;
        size_t basename_length = (size_t)name_size - basename_start;
        if (bk2_basename_is(basename, basename_length, "Core.bin") ||
            bk2_basename_is(basename, basename_length, "Core.bin.zst") ||
            bk2_basename_is(basename, basename_length, "CoreText.txt")) {
            return invalid(error, 0u,
                           "the movie starts from a savestate and cannot be imported");
        }
        for (size_t i = 0u; i < count; i++) {
            if (entries[i].basename_length == basename_length &&
                memcmp(entries[i].basename, basename, basename_length) == 0) {
                return invalid(error, 0u, "BK2 archive has a duplicate entry name");
            }
        }
        entries[count].basename = basename;
        entries[count].basename_length = basename_length;
        entries[count].flags = flags;
        entries[count].method = method;
        entries[count].compressed_size = compressed_size;
        entries[count].uncompressed_size = uncompressed_size;
        entries[count].local_offset = local_offset;
        count++;
        at = (size_t)((uint64_t)at + entry_size);
    }
    *out_count = count;
    return SCHWAY__IMPORT_OK;
}

static const bk2_entry *bk2_find_entry(const bk2_entry entries[BK2_MAX_ENTRIES], size_t count,
                                       const char *name)
{
    for (size_t i = 0u; i < count; i++) {
        if (bk2_bytes_equal(entries[i].basename, entries[i].basename_length, name)) {
            return &entries[i];
        }
    }
    return NULL;
}

/* Copies or inflates one entry into a caller-owned buffer of exactly its declared size. The
   vendored MIT tinfl is used for DEFLATE; a stored entry is copied after its size check. */
static schway__import_status bk2_decode_entry(const uint8_t *archive, size_t archive_size,
                                              const bk2_entry *entry, uint8_t **out_bytes,
                                              size_t *out_size, schway__import_error *error)
{
    uint64_t local_offset = entry->local_offset;
    if (local_offset + 30u > (uint64_t)archive_size) {
        return invalid(error, 0u, "BK2 local header is outside the archive");
    }
    const uint8_t *local = archive + (size_t)local_offset;
    if (little32(local) != BK2_LOCAL_SIGNATURE) {
        return invalid(error, 0u, "BK2 local header signature is invalid");
    }
    uint32_t name_size = little16(local + 26u);
    uint32_t extra_size = little16(local + 28u);
    uint64_t data_offset = local_offset + 30u + (uint64_t)name_size + (uint64_t)extra_size;
    if (data_offset > (uint64_t)archive_size ||
        (uint64_t)entry->compressed_size > (uint64_t)archive_size - data_offset) {
        return invalid(error, 0u, "BK2 entry data is outside the archive");
    }
    size_t uncompressed_size = entry->uncompressed_size;
    uint8_t *buffer = (uint8_t *)malloc(uncompressed_size != 0u ? uncompressed_size : 1u);
    if (buffer == NULL) {
        return set_error(error, SCHWAY__IMPORT_MEMORY, 0u,
                         "out of memory decoding a BK2 entry");
    }
    if (entry->method == 0u) {
        if (entry->compressed_size != entry->uncompressed_size) {
            free(buffer);
            return invalid(error, 0u, "stored BK2 entry sizes disagree");
        }
        if (uncompressed_size != 0u) {
            memcpy(buffer, archive + (size_t)data_offset, uncompressed_size);
        }
    } else if (uncompressed_size != 0u) {
        size_t produced = tinfl_decompress_mem_to_mem(
            buffer, uncompressed_size, archive + (size_t)data_offset,
            (size_t)entry->compressed_size, 0);
        if (produced == TINFL_DECOMPRESS_MEM_TO_MEM_FAILED || produced != uncompressed_size) {
            free(buffer);
            return invalid(error, 0u, "BK2 entry could not be DEFLATE-decoded");
        }
    }
    *out_bytes = buffer;
    *out_size = uncompressed_size;
    return SCHWAY__IMPORT_OK;
}

/* Reads UTF-8 "Key Value" lines. The run's identity comes from the CLI, so only Platform and
   StartsFromSavestate matter. Source: BizHawk Bk2Header.cs and HeaderKeys.cs. */
static schway__import_status bk2_parse_header(const uint8_t *text, size_t size,
                                              int *starts_from_savestate,
                                              schway__import_error *error)
{
    int platform_seen = 0;
    *starts_from_savestate = 0;
    size_t offset = 0u;
    while (offset < size) {
        size_t start = offset;
        size_t end = start;
        while (end < size && text[end] != (uint8_t)'\n') {
            end++;
        }
        size_t length = end - start;
        if (length != 0u && text[start + length - 1u] == (uint8_t)'\r') {
            length--;
        }
        offset = end < size ? end + 1u : size;
        if (length == 0u) {
            continue;
        }
        size_t space = 0u;
        while (space < length && text[start + space] != (uint8_t)' ') {
            space++;
        }
        if (space == length) {
            return invalid(error, 0u, "BK2 header line has no value");
        }
        const uint8_t *key = text + start;
        size_t key_length = space;
        const uint8_t *value = text + start + space + 1u;
        size_t value_length = length - space - 1u;
        while (value_length != 0u && *value == (uint8_t)' ') {
            value++;
            value_length--;
        }
        while (value_length != 0u && value[value_length - 1u] == (uint8_t)' ') {
            value_length--;
        }
        if (bk2_bytes_equal(key, key_length, "Platform")) {
            platform_seen = 1;
            if (!bk2_contains_ci(value, value_length, "psx") &&
                !bk2_contains_ci(value, value_length, "playstation")) {
                size_t shown = value_length > 48u ? 48u : value_length;
                return invalid(error, 0u, "BK2 platform '%.*s' is not a PlayStation",
                               (int)shown, (const char *)value);
            }
        } else if (bk2_bytes_equal(key, key_length, "StartsFromSavestate")) {
            if (bk2_bytes_equal_ci(value, value_length, "true")) {
                *starts_from_savestate = 1;
            }
        }
    }
    if (!platform_seen) {
        return invalid(error, 0u, "BK2 header has no Platform line");
    }
    return SCHWAY__IMPORT_OK;
}

/* Builds the canonical script glyphs for a port mask, in the same order the shared formatter uses. */
static void bk2_format_glyphs(uint16_t mask, char *out, size_t capacity)
{
    size_t used = 0u;
    for (size_t i = 0u; i < sizeof IMPORT_GLYPHS / sizeof IMPORT_GLYPHS[0]; i++) {
        if ((mask & IMPORT_GLYPHS[i].bit) != 0u && used + 2u < capacity) {
            out[used++] = IMPORT_GLYPHS[i].glyph;
        }
    }
    if (used == 0u) {
        out[used++] = '.';
    }
    out[used] = '\0';
}

/* Reads, validates and converts the Input Log into the delta input schedule. The axis width is
   detected per column over the whole log before the one documented rescale is applied. */
static schway__import_status bk2_parse_input_log(const uint8_t *text, size_t size,
                                                 schway__input_event **out_events,
                                                 size_t *out_count,
                                                 schway__import_error *error)
{
    size_t offset = 0u;
    const uint8_t *line = NULL;
    size_t length = 0u;
    char logkey[BK2_MAX_RECORD_LINE];
    size_t logkey_length = 0u;
    int have_logkey = 0;
    size_t record_count = 0u;
    while (bk2_next_line(text, size, &offset, &line, &length)) {
        if (length == 0u) {
            continue;
        }
        if (length == 7u && memcmp(line, "[Input]", 7u) == 0) {
            continue;
        }
        if (length == 8u && memcmp(line, "[/Input]", 8u) == 0) {
            continue;
        }
        if (length >= 7u && memcmp(line, "LogKey:", 7u) == 0) {
            if (have_logkey) {
                return invalid(error, 0u, "BK2 Input Log has more than one LogKey line");
            }
            if (length - 7u >= sizeof logkey) {
                return invalid(error, 0u, "BK2 LogKey is too long");
            }
            logkey_length = length - 7u;
            memcpy(logkey, line + 7u, logkey_length);
            logkey[logkey_length] = '\0';
            have_logkey = 1;
            continue;
        }
        if (line[0] != (uint8_t)'|') {
            return invalid(error, 0u, "BK2 Input Log line is not a record");
        }
        if (length > BK2_MAX_RECORD_LINE) {
            return invalid(error, 0u, "BK2 record line exceeds 4096 bytes");
        }
        record_count++;
        if (record_count > SCHWAY__IMPORT_MAX_FRAMES) {
            return invalid(error, 0u, "BK2 Input Log exceeds %lu records",
                           (unsigned long)SCHWAY__IMPORT_MAX_FRAMES);
        }
    }
    if (!have_logkey) {
        return invalid(error, 0u, "BK2 Input Log has no LogKey line");
    }
    if (record_count == 0u) {
        return invalid(error, 0u, "BK2 Input Log has no records");
    }

    bk2_group groups[BK2_MAX_GROUPS];
    memset(groups, 0, sizeof groups);
    size_t group_count = 0u;
    schway__import_status status =
        bk2_parse_logkey(logkey, groups, &group_count, error);
    if (status != SCHWAY__IMPORT_OK) {
        return status;
    }

    uint32_t column_high[2][4];
    memset(column_high, 0, sizeof column_high);
    offset = 0u;
    uint32_t record_number = 0u;
    while (bk2_next_line(text, size, &offset, &line, &length)) {
        if (length == 0u || line[0] != (uint8_t)'|') {
            continue;
        }
        record_number++;
        bk2_snapshot snapshot;
        status = bk2_parse_record(line, length, groups, group_count, record_number, &snapshot,
                                  error);
        if (status != SCHWAY__IMPORT_OK) {
            return status;
        }
        for (size_t port = 0u; port < 2u; port++) {
            for (size_t axis = 0u; axis < 4u; axis++) {
                if (snapshot.present[port][axis] != 0u &&
                    snapshot.axis[port][axis] > column_high[port][axis]) {
                    column_high[port][axis] = snapshot.axis[port][axis];
                }
            }
        }
    }
    uint32_t column_max[2][4];
    for (size_t port = 0u; port < 2u; port++) {
        for (size_t axis = 0u; axis < 4u; axis++) {
            column_max[port][axis] = column_high[port][axis] > 255u ? 65535u : 255u;
        }
    }

    schway__input_event *events = NULL;
    size_t count = 0u;
    size_t capacity = 0u;
    schway_input previous;
    memset(&previous, 0, sizeof previous);
    int have_previous = 0;
    offset = 0u;
    record_number = 0u;
    while (bk2_next_line(text, size, &offset, &line, &length)) {
        if (length == 0u || line[0] != (uint8_t)'|') {
            continue;
        }
        record_number++;
        bk2_snapshot snapshot;
        status = bk2_parse_record(line, length, groups, group_count, record_number, &snapshot,
                                  error);
        if (status != SCHWAY__IMPORT_OK) {
            free(events);
            return status;
        }
        char glyphs[2][24];
        /* Wide enough for the longest port text GCC can prove: "dualshock:" plus 23 glyphs
           plus four 20-digit unsigned longs. A shorter buffer trips -Wformat-truncation. */
        char ports[2][128];
        for (size_t port = 0u; port < 2u; port++) {
            size_t group_index = port + 1u;
            int present = group_index < group_count && groups[group_index].count != 0u;
            if (!present) {
                (void)snprintf(ports[port], sizeof ports[port], ".");
                continue;
            }
            bk2_format_glyphs(snapshot.mask[port], glyphs[port], sizeof glyphs[port]);
            int port_written = 0;
            if (groups[group_index].has_axis) {
                uint32_t axes[4];
                for (size_t axis = 0u; axis < 4u; axis++) {
                    axes[axis] = snapshot.present[port][axis] != 0u
                                     ? bk2_scale_axis(snapshot.axis[port][axis],
                                                      column_max[port][axis])
                                     : 128u;
                }
                port_written = snprintf(ports[port], sizeof ports[port],
                                        "dualshock:%s:%lu,%lu,%lu,%lu", glyphs[port],
                                        (unsigned long)axes[0], (unsigned long)axes[1],
                                        (unsigned long)axes[2], (unsigned long)axes[3]);
            } else {
                port_written = snprintf(ports[port], sizeof ports[port],
                                        "digital:%s:128,128,128,128", glyphs[port]);
            }
            if (port_written < 0 || (size_t)port_written >= sizeof ports[port]) {
                free(events);
                return invalid(error, record_number, "BK2 port is too long to translate");
            }
        }
        char record_line[384];
        int written = snprintf(record_line, sizeof record_line, "%lu p1=%s p2=%s",
                               (unsigned long)(record_number), ports[0], ports[1]);
        if (written < 0 || (size_t)written >= sizeof record_line) {
            free(events);
            return invalid(error, record_number,
                           "BK2 record is too long to translate");
        }
        schway__input_event event;
        int present = 0;
        const char *reason = NULL;
        if (!schway__inputs_parse_line(record_line, record_number, &event, &present, &reason) ||
            present == 0) {
            free(events);
            return invalid(error, record_number, "BK2 record is invalid: %s",
                           reason != NULL ? reason : "no input record");
        }
        if (have_previous && schway__inputs_same(&previous, &event.input)) {
            continue;
        }
        status = grow_events(&events, &capacity, count + 1u, error);
        if (status != SCHWAY__IMPORT_OK) {
            free(events);
            return status;
        }
        events[count++] = event;
        previous = event.input;
        have_previous = 1;
    }
    *out_events = events;
    *out_count = count;
    return SCHWAY__IMPORT_OK;
}

schway__import_status schway__import_bk2(const char *path, schway__input_movie *out,
                                         schway__import_error *error)
{
    if (path == NULL || out == NULL) {
        return invalid(error, 0u, "invalid importer argument");
    }
    out->events = NULL;
    out->count = 0u;

    uint8_t *archive = NULL;
    size_t archive_size = 0u;
    schway__import_status status = read_file(path, "BK2", &archive, &archive_size, error);
    if (status != SCHWAY__IMPORT_OK) {
        return status;
    }
    bk2_entry entries[BK2_MAX_ENTRIES];
    size_t entry_count = 0u;
    status = bk2_read_entries(archive, archive_size, entries, &entry_count, error);
    if (status != SCHWAY__IMPORT_OK) {
        free(archive);
        return status;
    }
    uint64_t declared_total = 0u;
    for (size_t i = 0u; i < entry_count; i++) {
        if ((entries[i].flags & 0x0001u) != 0u) {
            free(archive);
            return invalid(error, 0u, "BK2 entry is encrypted");
        }
        if (entries[i].method != 0u && entries[i].method != 8u) {
            free(archive);
            return invalid(error, 0u, "unsupported BK2 zip compression method %u",
                           (unsigned)entries[i].method);
        }
        declared_total += entries[i].uncompressed_size;
    }
    if (declared_total > BK2_MAX_TOTAL_BYTES) {
        free(archive);
        return invalid(error, 0u, "BK2 entries declare more than 72 MiB uncompressed");
    }
    const bk2_entry *header_entry = bk2_find_entry(entries, entry_count, "Header.txt");
    const bk2_entry *log_entry = bk2_find_entry(entries, entry_count, "Input Log.txt");
    if (header_entry == NULL) {
        free(archive);
        return invalid(error, 0u, "the movie has no Header.txt entry");
    }
    if (log_entry == NULL) {
        free(archive);
        return invalid(error, 0u, "the movie has no Input Log.txt entry");
    }
    if (header_entry->uncompressed_size > BK2_MAX_HEADER_BYTES) {
        free(archive);
        return invalid(error, 0u, "BK2 header entry exceeds 64 KiB");
    }
    if (log_entry->uncompressed_size > BK2_MAX_INPUT_LOG_BYTES) {
        free(archive);
        return invalid(error, 0u, "BK2 input log entry exceeds 64 MiB");
    }

    uint8_t *header_text = NULL;
    size_t header_size = 0u;
    status = bk2_decode_entry(archive, archive_size, header_entry, &header_text, &header_size,
                              error);
    if (status != SCHWAY__IMPORT_OK) {
        free(archive);
        return status;
    }
    uint8_t *log_text = NULL;
    size_t log_size = 0u;
    status = bk2_decode_entry(archive, archive_size, log_entry, &log_text, &log_size, error);
    if (status != SCHWAY__IMPORT_OK) {
        free(header_text);
        free(archive);
        return status;
    }

    int starts_from_savestate = 0;
    status = bk2_parse_header(header_text, header_size, &starts_from_savestate, error);
    if (status == SCHWAY__IMPORT_OK && starts_from_savestate) {
        status = invalid(error, 0u,
                         "the movie starts from a savestate and cannot be imported");
    }
    if (status == SCHWAY__IMPORT_OK) {
        status = bk2_parse_input_log(log_text, log_size, &out->events, &out->count, error);
    }
    free(log_text);
    free(header_text);
    free(archive);
    if (status == SCHWAY__IMPORT_OK && error != NULL) {
        error->line = 0u;
        error->message[0] = '\0';
    }
    return status;
}
