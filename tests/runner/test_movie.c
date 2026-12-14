/* The version-1 movie text module: a round trip through the formatter and the strict reader, the
   shared body grammar's inverse, and the identity check. No core instance is created. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../../runner/movie.h"
#include "../check.h"

static const char *const PATH = "schway-movie-unit-test.movie";

static int write_file(const char *bytes, size_t size)
{
    FILE *file = fopen(PATH, "wb");
    if (file == NULL) {
        return 0;
    }
    size_t written = fwrite(bytes, 1u, size, file);
    int closed = fclose(file);
    return written == size && closed == 0;
}

static void fill_digest(uint8_t digest[32], uint8_t seed)
{
    for (size_t i = 0u; i < 32u; i++) {
        digest[i] = (uint8_t)(seed + i);
    }
}

static void fill_hex(char hex[65], char digit)
{
    memset(hex, digit, 64u);
    hex[64] = '\0';
}

/* A snapshot with a distinct device, buttons and axes so the round trip exercises the reorder. */
static void example_input(schway_input *input)
{
    memset(input, 0, sizeof *input);
    input->size = (uint32_t)sizeof *input;
    input->device[0] = SCHWAY_INPUT_DEVICE_DIGITAL;
    input->buttons[0] = (uint16_t)((1u << 4) | (1u << 0)); /* U and s */
    input->axes[0][0] = 200u; /* right X */
    input->axes[0][1] = 100u; /* right Y */
    input->axes[0][2] = 50u;  /* left X */
    input->axes[0][3] = 60u;  /* left Y */
    input->device[1] = SCHWAY_INPUT_DEVICE_NONE;
    for (size_t axis = 0u; axis < 4u; axis++) {
        input->axes[1][axis] = 128u;
    }
}

static void base_movie(schway__movie *movie)
{
    memset(movie, 0, sizeof *movie);
    movie->behaviour_revision = 21u;
    movie->state_format = 22u;
    movie->library_major = 0u;
    movie->library_minor = 1u;
    movie->library_patch = 0u;
    movie->profile.board = 4u;  /* pu18 */
    movie->profile.region = 2u; /* ntsc-u */
    movie->profile.flags = 0u;
    movie->profile.disc_flags = 0u;
    movie->profile.multitap[0] = 0u;
    movie->profile.multitap[1] = 0u;
    movie->frames = 20u;
    strcpy(movie->stop, "frame");
    movie->identity.bios_present = 1;
    fill_digest(movie->identity.bios, 0x10u);
    movie->identity.disc_count = 0u;
    movie->lag_total = 0u;
    fill_hex(movie->hash_frame, 'a');
    fill_hex(movie->hash_audio, 'b');
    fill_hex(movie->hash_state, 'c');
    movie->has_state_hash = 1;
}

static void round_trip(void)
{
    schway__movie movie;
    base_movie(&movie);
    schway__input_event events[3];
    memset(events, 0, sizeof events);
    example_input(&events[0].input);
    events[0].frame = 2u;
    events[0].kind = SCHWAY__INPUT_EVENT_INPUT;
    events[1].frame = 5u;
    events[1].kind = SCHWAY__INPUT_EVENT_LID;
    events[1].value = 1u;
    example_input(&events[2].input);
    events[2].frame = 6u;
    events[2].kind = SCHWAY__INPUT_EVENT_INPUT;
    events[2].input.device[0] = SCHWAY_INPUT_DEVICE_DUALSHOCK;
    events[2].input.analog_button[0] = 1u;
    movie.events.events = events;
    movie.events.count = 3u;
    uint32_t lags[2] = {3u, 9u};
    movie.lag_frames = lags;
    movie.lag_count = 2u;
    movie.lag_total = 2u;

    size_t size = 0u;
    char *bytes = schway__movie_format(&movie, &size);
    CHECK(bytes != NULL);
    if (bytes == NULL) {
        return;
    }
    CHECK(write_file(bytes, size));

    schway__movie loaded;
    schway__movie_error error;
    schway__movie_status status = schway__movie_load(PATH, &loaded, &error);
    CHECK_EQ_U64(status, SCHWAY__MOVIE_OK);
    if (status != SCHWAY__MOVIE_OK) {
        fprintf(stderr, "load failed at line %u: %s\n", error.line, error.message);
        free(bytes);
        return;
    }

    CHECK_EQ_U64(loaded.behaviour_revision, movie.behaviour_revision);
    CHECK_EQ_U64(loaded.state_format, movie.state_format);
    CHECK_EQ_U64(loaded.library_major, movie.library_major);
    CHECK_EQ_U64(loaded.library_minor, movie.library_minor);
    CHECK_EQ_U64(loaded.library_patch, movie.library_patch);
    CHECK_EQ_U64(loaded.profile.board, movie.profile.board);
    CHECK_EQ_U64(loaded.profile.region, movie.profile.region);
    CHECK_EQ_U64(loaded.profile.flags, movie.profile.flags);
    CHECK_EQ_U64(loaded.profile.disc_flags, movie.profile.disc_flags);
    CHECK_EQ_U64(loaded.profile.multitap[0], 0u);
    CHECK_EQ_U64(loaded.profile.multitap[1], 0u);
    CHECK_EQ_U64(loaded.frames, movie.frames);
    CHECK(strcmp(loaded.stop, movie.stop) == 0);
    CHECK_EQ_U64(loaded.identity.bios_present, 1u);
    CHECK(memcmp(loaded.identity.bios, movie.identity.bios, 32u) == 0);
    CHECK_EQ_U64(loaded.identity.disc_count, 0u);
    CHECK_EQ_U64(loaded.lag_total, 2u);
    CHECK_EQ_U64(loaded.lag_count, 2u);
    CHECK_EQ_U64(loaded.lag_frames[0], 3u);
    CHECK_EQ_U64(loaded.lag_frames[1], 9u);
    CHECK_EQ_U64(loaded.events.count, 3u);
    CHECK_EQ_U64(loaded.events.events[0].frame, 2u);
    CHECK_EQ_U64(loaded.events.events[0].kind, SCHWAY__INPUT_EVENT_INPUT);
    CHECK(schway__inputs_same(&loaded.events.events[0].input, &events[0].input));
    CHECK_EQ_U64(loaded.events.events[1].frame, 5u);
    CHECK_EQ_U64(loaded.events.events[1].kind, SCHWAY__INPUT_EVENT_LID);
    CHECK_EQ_U64(loaded.events.events[1].value, 1u);
    CHECK_EQ_U64(loaded.events.events[2].frame, 6u);
    CHECK_EQ_U64(loaded.events.events[2].kind, SCHWAY__INPUT_EVENT_INPUT);
    CHECK_EQ_U64(loaded.events.events[2].input.device[0], SCHWAY_INPUT_DEVICE_DUALSHOCK);
    CHECK_EQ_U64(loaded.events.events[2].input.analog_button[0], 1u);
    CHECK(strcmp(loaded.hash_frame, movie.hash_frame) == 0);
    CHECK(strcmp(loaded.hash_audio, movie.hash_audio) == 0);
    CHECK(strcmp(loaded.hash_state, movie.hash_state) == 0);
    CHECK_EQ_U64(loaded.has_state_hash, 1u);

    /* A second format of the loaded movie is byte-identical to the first. */
    size_t again_size = 0u;
    char *again = schway__movie_format(&loaded, &again_size);
    CHECK(again != NULL);
    if (again != NULL) {
        CHECK_EQ_U64(again_size, size);
        CHECK(memcmp(again, bytes, size < again_size ? size : again_size) == 0);
        free(again);
    }

    /* Every event's line parses back to the same snapshot through the shared grammar. */
    for (size_t i = 0u; i < loaded.events.count; i++) {
        char line[128];
        size_t length = schway__inputs_format_line(line, sizeof line, &loaded.events.events[i]);
        CHECK(length > 0u);
        char copy[128];
        memcpy(copy, line, length + 1u);
        schway__input_event parsed;
        int present = 0;
        const char *reason = NULL;
        CHECK(schway__inputs_parse_line(copy, 7u, &parsed, &present, &reason));
        CHECK_EQ_U64(present, 1u);
        CHECK_EQ_U64(parsed.frame, loaded.events.events[i].frame);
        CHECK_EQ_U64(parsed.kind, loaded.events.events[i].kind);
        if (parsed.kind == SCHWAY__INPUT_EVENT_INPUT) {
            CHECK(schway__inputs_same(&parsed.input, &loaded.events.events[i].input));
        } else {
            CHECK_EQ_U64(parsed.value, loaded.events.events[i].value);
        }
    }

    free(bytes);
    schway__movie_release(&loaded);
}

/* The exact line for the example input, pinning the glyph order and the axis reorder. */
static void format_line_golden(void)
{
    schway__input_event event;
    memset(&event, 0, sizeof event);
    example_input(&event.input);
    event.frame = 2u;
    event.kind = SCHWAY__INPUT_EVENT_INPUT;
    char line[128];
    size_t length = schway__inputs_format_line(line, sizeof line, &event);
    const char *want = "2 p1=digital:Us:50,60,200,100 p2=.";
    CHECK_EQ_U64(length, strlen(want));
    CHECK(strcmp(line, want) == 0);

    /* A buffer one byte too small is refused with 0, so a caller can grow and retry. */
    char small[8];
    CHECK_EQ_U64(schway__inputs_format_line(small, sizeof small, &event), 0u);
}

/* An idle movie has nothing between the separator and the trailer. */
static void idle_movie(void)
{
    schway__movie movie;
    base_movie(&movie);
    movie.frames = 5u;
    movie.identity.bios_present = 0;
    size_t size = 0u;
    char *bytes = schway__movie_format(&movie, &size);
    CHECK(bytes != NULL);
    if (bytes != NULL) {
        CHECK(strstr(bytes, "---\nhash frame=") != NULL);
        free(bytes);
    }
}

int main(void)
{
    round_trip();
    format_line_golden();
    idle_movie();
    CHECK_DONE();
}
