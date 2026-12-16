/* The PJM importer, tested directly: header, flag, controller-type, button and control-byte
   refusals, the record-to-frame mapping, delta emission and the analog struct order. No core
   instance is created. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../../runner/import.h"
#include "../check.h"

static void put16(uint8_t *bytes, uint16_t value)
{
    bytes[0] = (uint8_t)value;
    bytes[1] = (uint8_t)(value >> 8);
}

static void put32(uint8_t *bytes, uint32_t value)
{
    bytes[0] = (uint8_t)value;
    bytes[1] = (uint8_t)(value >> 8);
    bytes[2] = (uint8_t)(value >> 16);
    bytes[3] = (uint8_t)(value >> 24);
}

/* The fixed little-endian header. The author string is written by the caller between 0x34 and the
   controller-data offset. */
static void header(uint8_t *bytes, uint32_t frames, uint16_t flags, uint8_t port1, uint8_t port2,
                   uint32_t controller_offset, uint32_t author_length, uint32_t savestate_offset)
{
    memset(bytes, 0, 0x34u);
    memcpy(bytes, "PJM ", 4u);
    put32(bytes + 0x004, 2u);
    put16(bytes + 0x00C, flags);
    bytes[0x00E] = port1;
    bytes[0x00F] = port2;
    put32(bytes + 0x010, frames);
    put32(bytes + 0x018, savestate_offset);
    put32(bytes + 0x02C, controller_offset);
    put32(bytes + 0x030, author_length);
}

static int write_file(const char *path, const uint8_t *bytes, size_t size)
{
    FILE *file = fopen(path, "wb");
    if (file == NULL) {
        return 0;
    }
    size_t written = fwrite(bytes, 1u, size, file);
    int closed = fclose(file);
    return written == size && closed == 0;
}

static schway__import_status import(const char *path, schway__input_movie *movie,
                                    schway__import_error *error)
{
    memset(movie, 0, sizeof *movie);
    memset(error, 0, sizeof *error);
    return schway__import_pjm(path, movie, error);
}

/* Builds a power-on movie with port 1 standard and the given port 2 type; one two-byte mask per
   connected port then one zero control byte per frame. */
static size_t standard_pjm(uint8_t *out, const uint16_t *masks1, const uint16_t *masks2,
                           uint32_t frames, uint8_t port2_type)
{
    header(out, frames, 0u, 0x04u, port2_type, 0x38u, 4u, 0u);
    memcpy(out + 0x34, "test", 4u);
    size_t at = 0x38u;
    for (uint32_t i = 0u; i < frames; i++) {
        put16(out + at, masks1[i]);
        at += 2u;
        if (port2_type != 0x08u) {
            put16(out + at, masks2[i]);
            at += 2u;
        }
        out[at++] = 0u;
    }
    return at;
}

static void expect_message(const schway__import_error *error, const char *fragment)
{
    CHECK(strstr(error->message, fragment) != NULL);
}

/* --- a small stored-zip writer, so BK2 container refusals can be tested directly --- */

#define ZIP_MAX_ENTRIES 8u
#define ZIP_BUFFER_BYTES 8192u

typedef struct zip_writer {
    uint8_t bytes[ZIP_BUFFER_BYTES];
    size_t size;
    size_t count;
    struct {
        char name[64];
        size_t offset;
        size_t size;
    } entries[ZIP_MAX_ENTRIES];
} zip_writer;

static uint16_t get16(const uint8_t *bytes)
{
    return (uint16_t)(bytes[0] | ((uint16_t)bytes[1] << 8));
}

static uint32_t get32(const uint8_t *bytes)
{
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) | ((uint32_t)bytes[2] << 16) |
           ((uint32_t)bytes[3] << 24);
}

static void zip_put(zip_writer *zip, const void *data, size_t size)
{
    if (zip->size + size > sizeof zip->bytes) {
        return;
    }
    memcpy(zip->bytes + zip->size, data, size);
    zip->size += size;
}

static void zip_put16(zip_writer *zip, uint16_t value)
{
    uint8_t field[2];
    put16(field, value);
    zip_put(zip, field, sizeof field);
}

static void zip_put32(zip_writer *zip, uint32_t value)
{
    uint8_t field[4];
    put32(field, value);
    zip_put(zip, field, sizeof field);
}

static void zip_init(zip_writer *zip)
{
    memset(zip, 0, sizeof *zip);
}

static int zip_add(zip_writer *zip, const char *name, const char *data)
{
    size_t name_size = strlen(name);
    size_t data_size = strlen(data);
    if (zip->count == ZIP_MAX_ENTRIES || name_size >= sizeof zip->entries[0].name ||
        data_size > 0xFFFFu) {
        return 0;
    }
    size_t offset = zip->size;
    zip_put32(zip, 0x04034b50u);
    zip_put16(zip, 20u);
    zip_put16(zip, 0u);
    zip_put16(zip, 0u);
    zip_put16(zip, 0u);
    zip_put16(zip, 0u);
    zip_put32(zip, 0u);
    zip_put32(zip, (uint32_t)data_size);
    zip_put32(zip, (uint32_t)data_size);
    zip_put16(zip, (uint16_t)name_size);
    zip_put16(zip, 0u);
    zip_put(zip, name, name_size);
    zip_put(zip, data, data_size);
    memcpy(zip->entries[zip->count].name, name, name_size + 1u);
    zip->entries[zip->count].offset = offset;
    zip->entries[zip->count].size = data_size;
    zip->count++;
    return 1;
}

static void zip_finish(zip_writer *zip)
{
    size_t central_start = zip->size;
    for (size_t i = 0u; i < zip->count; i++) {
        size_t name_size = strlen(zip->entries[i].name);
        zip_put32(zip, 0x02014b50u);
        zip_put16(zip, 20u);
        zip_put16(zip, 20u);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put32(zip, 0u);
        zip_put32(zip, (uint32_t)zip->entries[i].size);
        zip_put32(zip, (uint32_t)zip->entries[i].size);
        zip_put16(zip, (uint16_t)name_size);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put16(zip, 0u);
        zip_put32(zip, 0u);
        zip_put32(zip, (uint32_t)zip->entries[i].offset);
        zip_put(zip, zip->entries[i].name, name_size);
    }
    size_t central_size = zip->size - central_start;
    zip_put32(zip, 0x06054b50u);
    zip_put16(zip, 0u);
    zip_put16(zip, 0u);
    zip_put16(zip, (uint16_t)zip->count);
    zip_put16(zip, (uint16_t)zip->count);
    zip_put32(zip, (uint32_t)central_size);
    zip_put32(zip, (uint32_t)central_start);
    zip_put16(zip, 0u);
}

static size_t zip_eocd(const uint8_t *bytes, size_t size)
{
    if (size < 22u) {
        return SIZE_MAX;
    }
    for (size_t at = size - 22u + 1u; at > 0u;) {
        at--;
        if (get32(bytes + at) == 0x06054b50u) {
            return at;
        }
    }
    return SIZE_MAX;
}

static size_t zip_central(const uint8_t *bytes, size_t size, const char *name)
{
    size_t eocd = zip_eocd(bytes, size);
    if (eocd == SIZE_MAX) {
        return SIZE_MAX;
    }
    size_t count = get16(bytes + eocd + 10u);
    size_t at = get32(bytes + eocd + 16u);
    for (size_t i = 0u; i < count; i++) {
        size_t name_size = get16(bytes + at + 28u);
        size_t extra_size = get16(bytes + at + 30u);
        size_t comment_size = get16(bytes + at + 32u);
        if (name_size == strlen(name) && memcmp(bytes + at + 46u, name, name_size) == 0) {
            return at;
        }
        at += 46u + name_size + extra_size + comment_size;
    }
    return SIZE_MAX;
}

static schway__import_status import_bk2(const char *path, schway__input_movie *movie,
                                        schway__import_error *error)
{
    memset(movie, 0, sizeof *movie);
    memset(error, 0, sizeof *error);
    return schway__import_bk2(path, movie, error);
}

static void write_zip(zip_writer *zip, const char *path, int *written)
{
    zip_finish(zip);
    *written = write_file(path, zip->bytes, zip->size);
}

#define BK2_HEADER                                                             \
    "MovieVersion 1\n"                                                         \
    "emuVersion 2.9.1\n"                                                       \
    "Platform PSX\n"                                                           \
    "StartsFromSavestate false\n"

#define BK2_OLD_LOGKEY                                                         \
    "LogKey:#Reset|Open|#Up|Down|Left|Right|Select|Start|Square|Triangle|"     \
    "Circle|Cross|L1|R1|L2|R2|#|\n"

/* The older-name control order, so a record line can be built from a mask. */
static const struct {
    const char *name;
    uint16_t bit;
} BK2_OLD_CONTROLS[] = {
    {"Up", 1u << 4},       {"Down", 1u << 6},     {"Left", 1u << 7},     {"Right", 1u << 5},
    {"Select", 1u << 0},   {"Start", 1u << 3},    {"Square", 1u << 15},  {"Triangle", 1u << 12},
    {"Circle", 1u << 13},  {"Cross", 1u << 14},   {"L1", 1u << 10},      {"R1", 1u << 11},
    {"L2", 1u << 8},       {"R2", 1u << 9},
};

static void old_log(char *out, size_t capacity, const uint16_t *masks, size_t count,
                    int reset_pressed)
{
    int written = snprintf(out, capacity, "[Input]\n%s", BK2_OLD_LOGKEY);
    size_t used = written > 0 ? (size_t)written : 0u;
    for (size_t i = 0u; i < count; i++) {
        if (used + 32u >= capacity) {
            break;
        }
        out[used++] = '|';
        out[used++] = reset_pressed ? 'X' : '.';
        out[used++] = '.';
        out[used++] = '|';
        for (size_t c = 0u; c < sizeof BK2_OLD_CONTROLS / sizeof BK2_OLD_CONTROLS[0]; c++) {
            out[used++] = (masks[i] & BK2_OLD_CONTROLS[c].bit) != 0u ? 'X' : '.';
        }
        out[used++] = '|';
        out[used++] = '|';
        out[used++] = '\n';
    }
    const char tail[] = "[/Input]\n";
    if (used + sizeof tail <= capacity) {
        memcpy(out + used, tail, sizeof tail);
    } else if (capacity != 0u) {
        out[capacity - 1u] = '\0';
    }
}

#define BK2_CURRENT_LOGKEY                                                     \
    "LogKey:#Reset|Power|Open Tray|Close Tray|Disk Index|#"                    \
    "P1 D-Pad Up|P1 \xE2\x96\xA1|P1 \xE2\x96\xB3|P1 \xE2\x97\x8B|P1 X|"       \
    "P1 Left Stick, Button|P1 Right Stick, Button|"                            \
    "P1 Left Stick Left / Right|P1 Left Stick Up / Down|"                      \
    "P1 Right Stick Left / Right|P1 Right Stick Up / Down|#|\n"

#define BK2_AXIS_LOGKEY                                                        \
    "LogKey:#Reset|#P1 Left Stick Left / Right|P1 Left Stick Up / Down|"       \
    "P1 Right Stick Left / Right|P1 Right Stick Up / Down|#|\n"

int main(void)
{
    uint8_t buffer[512];
    char path[] = "schway-import-unit-test.pjm";
    schway__input_movie movie;
    schway__import_error error;

    /* A NULL path is an invalid argument, named as such, and allocates nothing. */
    {
        CHECK_EQ_U64(import(NULL, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "invalid importer argument");
        CHECK_EQ_U64(movie.count, 0u);
        CHECK(movie.events == NULL);
        CHECK_EQ_U64(import_bk2(NULL, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "invalid importer argument");
        CHECK_EQ_U64(movie.count, 0u);
        CHECK(movie.events == NULL);
    }

    /* One record is exactly one frame-1 event. */
    {
        const uint16_t masks1[1] = {0x4000u};
        const uint16_t masks2[1] = {0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 1u, 0x08u);
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 1u);
        if (movie.count == 1u) {
            CHECK_EQ_U64(movie.events[0].frame, 1u);
            CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x4000u);
        }
        schway__inputs_release(&movie);
    }

    /* A 34-byte zero-frame header and a frame count that would overflow the record product are
       both refused by the frame count, never read as a short file. */
    {
        header(buffer, 0u, 0u, 0x04u, 0x08u, 0x34u, 0u, 0u);
        CHECK(write_file(path, buffer, 0x34u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        header(buffer, 0xFFFFFFFFu, 0u, 0x04u, 0x08u, 0x34u, 0u, 0u);
        CHECK(write_file(path, buffer, 0x34u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
    }

    /* The record width comes from the declared controller type: a standard port needs two bytes
       per record, so a one-byte record is a width/count overrun, not another controller type. */
    {
        header(buffer, 1u, 0u, 0x04u, 0x08u, 0x34u, 0u, 0u);
        CHECK(write_file(path, buffer, 0x35u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        CHECK(strstr(error.message, "truncat") != NULL);
        CHECK(strstr(error.message, "0x07") == NULL);
    }

    /* Two distinct records map to frames 1 and 2. */
    {
        const uint16_t masks1[2] = {0u, 0x4000u}; /* neutral, Cross */
        const uint16_t masks2[2] = {0u, 0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 2u, 0x08u);
        CHECK_EQ_U64(size, 0x38u + 2u * 3u);
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 2u);
        if (movie.count == 2u) {
            CHECK_EQ_U64(movie.events[0].frame, 1u);
            CHECK_EQ_U64(movie.events[1].frame, 2u);
            CHECK_EQ_U64(movie.events[0].input.device[0], SCHWAY_INPUT_DEVICE_DIGITAL);
            CHECK_EQ_U64(movie.events[0].input.device[1], SCHWAY_INPUT_DEVICE_NONE);
            CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0u);
            CHECK_EQ_HEX(movie.events[1].input.buttons[0], 0x4000u);
            CHECK_EQ_U64(movie.events[0].input.axes[0][0], 128u);
        }
        schway__inputs_release(&movie);
    }

    /* Identical consecutive records collapse to one frame-1 event. */
    {
        const uint16_t masks1[2] = {0x4000u, 0x4000u};
        const uint16_t masks2[2] = {0u, 0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 2u, 0x08u);
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 1u);
        if (movie.count == 1u) {
            CHECK_EQ_U64(movie.events[0].frame, 1u);
            CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x4000u);
        }
        schway__inputs_release(&movie);
    }

    /* A non-zero author length moves the controller-data start; the offset stays authoritative. */
    {
        const uint32_t author_length = 7u;
        const uint32_t controller_offset = 0x34u + author_length;
        header(buffer, 1u, 0u, 0x04u, 0x08u, controller_offset, author_length, 0u);
        memcpy(buffer + 0x34, "journal", author_length);
        size_t at = controller_offset;
        put16(buffer + at, 0x4000u);
        at += 2u;
        buffer[at++] = 0u;
        CHECK(write_file(path, buffer, at));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 1u);
        if (movie.count == 1u) {
            CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x4000u);
        }
        schway__inputs_release(&movie);
    }

    /* Port 2 standard is emitted, with its own mask. */
    {
        const uint16_t masks1[1] = {0u};
        const uint16_t masks2[1] = {0x4000u};
        size_t size = standard_pjm(buffer, masks1, masks2, 1u, 0x04u);
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 1u);
        if (movie.count == 1u) {
            CHECK_EQ_U64(movie.events[0].input.device[1], SCHWAY_INPUT_DEVICE_DIGITAL);
            CHECK_EQ_HEX(movie.events[0].input.buttons[1], 0x4000u);
        }
        schway__inputs_release(&movie);
    }

    /* An analog record's values land in the struct's RX,RY,LX,LY slots. The source record is
       lx,ly,rx,ry = 10,20,30,40. */
    {
        header(buffer, 1u, 0u, 0x07u, 0x08u, 0x38u, 4u, 0u);
        memcpy(buffer + 0x34, "test", 4u);
        size_t at = 0x38u;
        put16(buffer + at, 0u);
        at += 2u;
        buffer[at++] = 10u; /* lx */
        buffer[at++] = 20u; /* ly */
        buffer[at++] = 30u; /* rx */
        buffer[at++] = 40u; /* ry */
        buffer[at++] = 0u;
        CHECK(write_file(path, buffer, at));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_OK);
        CHECK_EQ_U64(movie.count, 1u);
        if (movie.count == 1u) {
            CHECK_EQ_U64(movie.events[0].input.device[0], SCHWAY_INPUT_DEVICE_DUALSHOCK);
            CHECK_EQ_U64(movie.events[0].input.axes[0][0], 30u);
            CHECK_EQ_U64(movie.events[0].input.axes[0][1], 40u);
            CHECK_EQ_U64(movie.events[0].input.axes[0][2], 10u);
            CHECK_EQ_U64(movie.events[0].input.axes[0][3], 20u);
        }
        schway__inputs_release(&movie);
    }

    /* A savestate start is refused by the flag or by a non-zero offset, naming the reason. */
    {
        header(buffer, 1u, 0x0002u, 0x04u, 0x08u, 0x38u, 4u, 0u);
        memcpy(buffer + 0x34, "test", 4u);
        CHECK(write_file(path, buffer, 0x38u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "savestate");
    }
    {
        header(buffer, 1u, 0u, 0x04u, 0x08u, 0x38u, 4u, 0x100u);
        memcpy(buffer + 0x34, "test", 4u);
        CHECK(write_file(path, buffer, 0x38u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "savestate");
    }

    /* The text-format flag is refused by name. */
    {
        header(buffer, 1u, 0x0040u, 0x04u, 0x08u, 0x38u, 4u, 0u);
        memcpy(buffer + 0x34, "test", 4u);
        CHECK(write_file(path, buffer, 0x38u));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "text");
    }

    /* Every unsupported controller type is refused and names its two-digit code. */
    {
        static const uint8_t unsupported[] = {0x01u, 0x02u, 0x03u, 0x05u, 0x06u};
        for (size_t i = 0u; i < sizeof unsupported; i++) {
            char fragment[8];
            header(buffer, 1u, 0u, unsupported[i], 0x08u, 0x38u, 4u, 0u);
            memcpy(buffer + 0x34, "test", 4u);
            CHECK(write_file(path, buffer, 0x38u));
            CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
            (void)snprintf(fragment, sizeof fragment, "0x%02x", (unsigned)unsupported[i]);
            expect_message(&error, fragment);
        }
    }

    /* An undefined button bit (byte 0 bits 1 and 2) is refused. */
    {
        const uint16_t masks1[1] = {0x0002u};
        const uint16_t masks2[1] = {0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 1u, 0x08u);
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "undefined");
    }

    /* A non-zero control byte is refused, naming Reset. */
    {
        const uint16_t masks1[1] = {0u};
        const uint16_t masks2[1] = {0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 1u, 0x08u);
        buffer[size - 1u] = 0x01u;
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "Reset");
    }

    /* A zero-byte and a short header are truncated. */
    CHECK(write_file(path, buffer, 0u));
    CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
    expect_message(&error, "truncated");
    header(buffer, 1u, 0u, 0x04u, 0x08u, 0x38u, 4u, 0u);
    CHECK(write_file(path, buffer, 0x20u));
    CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
    expect_message(&error, "truncated");

    /* A zero frame count is refused. */
    header(buffer, 0u, 0u, 0x04u, 0x08u, 0x38u, 4u, 0u);
    memcpy(buffer + 0x34, "test", 4u);
    CHECK(write_file(path, buffer, 0x38u));
    CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);

    /* A record area shorter than the frame count requires is truncated. */
    header(buffer, 1u, 0u, 0x04u, 0x08u, 0x38u, 4u, 0u);
    memcpy(buffer + 0x34, "test", 4u);
    CHECK(write_file(path, buffer, 0x38u));
    CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
    expect_message(&error, "truncated");

    {
        const uint16_t masks1[1] = {0u};
        const uint16_t masks2[1] = {0u};
        size_t size = standard_pjm(buffer, masks1, masks2, 1u, 0x08u);
        put32(buffer + 0x010, 2u); /* claim two frames but supply one record */
        CHECK(write_file(path, buffer, size));
        CHECK_EQ_U64(import(path, &movie, &error), SCHWAY__IMPORT_INVALID);
        expect_message(&error, "truncated");
    }

    /* A missing path is an I/O failure, not a rejected movie. */
    CHECK_EQ_U64(import("schway-import-unit-test-missing.pjm", &movie, &error),
                 SCHWAY__IMPORT_IO);

    {
        char bk2_path[] = "schway-import-unit-test.bk2";
        char bk2_log[1024];
        zip_writer zip;
        int written = 0;

        /* Top-level and BizState/-prefixed entries both import; record i is frame i + 1. */
        {
            const uint16_t masks[2] = {0u, 0x4000u};
            old_log(bk2_log, sizeof bk2_log, masks, 2u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 2u);
            if (movie.count == 2u) {
                CHECK_EQ_U64(movie.events[0].frame, 1u);
                CHECK_EQ_U64(movie.events[1].frame, 2u);
                CHECK_EQ_U64(movie.events[0].input.device[0], SCHWAY_INPUT_DEVICE_DIGITAL);
                CHECK_EQ_U64(movie.events[0].input.device[1], SCHWAY_INPUT_DEVICE_NONE);
                CHECK_EQ_HEX(movie.events[1].input.buttons[0], 0x4000u);
            }
            schway__inputs_release(&movie);

            zip_init(&zip);
            CHECK(zip_add(&zip, "BizState/Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "BizState/Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 2u);
            schway__inputs_release(&movie);
        }

        /* An empty zip, a one-frame movie and a LogKey whose group count disagrees with its
           delimiters each have one defined outcome. */
        {
            zip_init(&zip);
            zip_finish(&zip);
            CHECK(write_file(bk2_path, zip.bytes, zip.size));
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "no entries");

            const uint16_t masks[1] = {0x4000u};
            old_log(bk2_log, sizeof bk2_log, masks, 1u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 1u);
            if (movie.count == 1u) {
                CHECK_EQ_U64(movie.events[0].frame, 1u);
                CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x4000u);
            }
            schway__inputs_release(&movie);

            static const char mismatch_log[] =
                "[Input]\nLogKey:#Reset|#\n|.|||\n[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", mismatch_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "group count");
        }

        /* A value above the axis maximum is refused rather than clamped or wrapped. */
        {
            static const char over_log[] =
                "[Input]\n" BK2_AXIS_LOGKEY
                "|.|65536,0,0,0,||\n"
                "[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", over_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "65535");
        }

        /* Identical consecutive records collapse to one frame-1 event. */
        {
            const uint16_t masks[2] = {0x4000u, 0x4000u};
            old_log(bk2_log, sizeof bk2_log, masks, 2u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 1u);
            if (movie.count == 1u) {
                CHECK_EQ_U64(movie.events[0].frame, 1u);
                CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x4000u);
            }
            schway__inputs_release(&movie);
        }

        /* The current names, symbol buttons, P1 prefixes, comma-bearing stick buttons and the
           script-order axes all map. The pads in the record are D-Pad Up, Square, both stick
           buttons and the four axes. */
        {
            static const char current_log[] =
                "[Input]\n" BK2_CURRENT_LOGKEY
                "|....0,|XX...xy10,20,30,40,||\n"
                "[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", current_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 1u);
            if (movie.count == 1u) {
                CHECK_EQ_U64(movie.events[0].input.device[0], SCHWAY_INPUT_DEVICE_DUALSHOCK);
                CHECK_EQ_HEX(movie.events[0].input.buttons[0], 0x8016u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][2], 10u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][3], 20u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][0], 30u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][1], 40u);
            }
            schway__inputs_release(&movie);
        }

        /* A 16-bit axis column is detected once: 32768 -> 128, 0 -> 0 and 65535 -> 255. */
        {
            static const char wide_log[] =
                "[Input]\n" BK2_AXIS_LOGKEY
                "|.|32768,0,65535,65535,||\n"
                "[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", wide_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 1u);
            if (movie.count == 1u) {
                CHECK_EQ_U64(movie.events[0].input.device[0], SCHWAY_INPUT_DEVICE_DUALSHOCK);
                CHECK_EQ_U64(movie.events[0].input.axes[0][2], 128u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][3], 0u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][0], 255u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][1], 255u);
            }
            schway__inputs_release(&movie);
        }

        /* A 0..255 column is the identity. */
        {
            static const char narrow_log[] =
                "[Input]\n" BK2_AXIS_LOGKEY
                "|.|10,20,30,40,||\n"
                "[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", narrow_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_OK);
            CHECK_EQ_U64(movie.count, 1u);
            if (movie.count == 1u) {
                CHECK_EQ_U64(movie.events[0].input.axes[0][2], 10u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][3], 20u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][0], 30u);
                CHECK_EQ_U64(movie.events[0].input.axes[0][1], 40u);
            }
            schway__inputs_release(&movie);
        }

        /* A malformed axis value is refused. */
        {
            static const char bad_axis_log[] =
                "[Input]\n" BK2_AXIS_LOGKEY
                "|.|12x,20,30,40,||\n"
                "[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bad_axis_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "axis");
        }

        /* A non-PlayStation platform is refused by name. */
        {
            const char gb_header[] = "MovieVersion 1\nPlatform GB\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", gb_header));
            CHECK(zip_add(&zip, "Input Log.txt", BK2_OLD_LOGKEY));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "GB");
        }

        /* An unknown LogKey token is refused by name. */
        {
            static const char unknown_log[] =
                "[Input]\nLogKey:#Reset|#Bogus|#|\n|.|||\n[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", unknown_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "Bogus");
        }

        /* A LogKey with a fourth group is refused by its group count. */
        {
            static const char group_log[] =
                "[Input]\nLogKey:#Reset|#Up|#Down|#Left|#|\n|.|||\n[/Input]\n";
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", group_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "groups");
        }

        /* An active console control is refused by name. */
        {
            const uint16_t masks[1] = {0u};
            old_log(bk2_log, sizeof bk2_log, masks, 1u, 1);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "Reset");
        }

        /* StartsFromSavestate and a CoreText.txt entry each refuse naming the savestate. */
        {
            const uint16_t masks[1] = {0u};
            const char state_header[] =
                "MovieVersion 1\nPlatform PSX\nStartsFromSavestate true\n";
            old_log(bk2_log, sizeof bk2_log, masks, 1u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", state_header));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "savestate");

            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            CHECK(zip_add(&zip, "CoreText.txt", "state"));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "savestate");
        }

        /* Missing entries and a duplicate basename are refused. */
        {
            const uint16_t masks[1] = {0u};
            old_log(bk2_log, sizeof bk2_log, masks, 1u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "Input Log");

            zip_init(&zip);
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "Header");

            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            write_zip(&zip, bk2_path, &written);
            CHECK(written);
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "duplicate");
        }

        /* A file with no end-of-central-directory is refused. */
        {
            const uint8_t empty[32] = {0u};
            CHECK(write_file(bk2_path, empty, sizeof empty));
            CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
            expect_message(&error, "end-of-central-directory");
        }

        /* An unsupported method, the encrypted flag, a ZIP64 count and an oversized declaration
           each refuse by name. Each patch edits one central-directory or EOCD field. */
        {
            const uint16_t masks[1] = {0u};
            old_log(bk2_log, sizeof bk2_log, masks, 1u, 0);
            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            zip_finish(&zip);
            size_t central = zip_central(zip.bytes, zip.size, "Input Log.txt");
            CHECK(central != SIZE_MAX);
            if (central != SIZE_MAX) {
                put16(zip.bytes + central + 10u, 12u);
                CHECK(write_file(bk2_path, zip.bytes, zip.size));
                CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
                expect_message(&error, "method");
            }

            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            zip_finish(&zip);
            central = zip_central(zip.bytes, zip.size, "Input Log.txt");
            CHECK(central != SIZE_MAX);
            if (central != SIZE_MAX) {
                put16(zip.bytes + central + 8u, (uint16_t)(get16(zip.bytes + central + 8u) | 1u));
                CHECK(write_file(bk2_path, zip.bytes, zip.size));
                CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
                expect_message(&error, "encrypt");
            }

            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            zip_finish(&zip);
            size_t eocd = zip_eocd(zip.bytes, zip.size);
            CHECK(eocd != SIZE_MAX);
            if (eocd != SIZE_MAX) {
                put16(zip.bytes + eocd + 10u, 0xFFFFu);
                CHECK(write_file(bk2_path, zip.bytes, zip.size));
                CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
                expect_message(&error, "ZIP64");
            }

            zip_init(&zip);
            CHECK(zip_add(&zip, "Header.txt", BK2_HEADER));
            CHECK(zip_add(&zip, "Input Log.txt", bk2_log));
            zip_finish(&zip);
            central = zip_central(zip.bytes, zip.size, "Input Log.txt");
            CHECK(central != SIZE_MAX);
            if (central != SIZE_MAX) {
                put32(zip.bytes + central + 24u, 0x05000000u);
                CHECK(write_file(bk2_path, zip.bytes, zip.size));
                CHECK_EQ_U64(import_bk2(bk2_path, &movie, &error), SCHWAY__IMPORT_INVALID);
                expect_message(&error, "MiB");
            }
        }

        (void)remove(bk2_path);
    }

    (void)remove(path);
    CHECK_DONE();
}
