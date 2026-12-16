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

int main(void)
{
    uint8_t buffer[512];
    char path[] = "schway-import-unit-test.pjm";
    schway__input_movie movie;
    schway__import_error error;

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

    (void)remove(path);
    CHECK_DONE();
}
