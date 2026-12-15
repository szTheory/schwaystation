/* The version-1 movie text module: a round trip through the formatter and the strict reader, the
   shared body grammar's inverse, the strict refusals and the identity check. No core instance is
   created. */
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
    schway__movie_set_stop(movie, "frame");
    movie->identity.bios_present = 1;
    fill_digest(movie->identity.bios, 0x10u);
    movie->identity.content_present = 1;
    fill_digest(movie->identity.content, 0x20u);
    movie->identity.disc_count = 0u;
    movie->lag_total = 0u;
    fill_hex(movie->hash_frame, 'a');
    fill_hex(movie->hash_audio, 'b');
    fill_hex(movie->hash_state, 'c');
    movie->has_state_hash = 1;
}

/* Builds a movie with two input events, one lid event and two lag markers. */
static void events_movie(schway__movie *movie, schway__input_event events[3], uint32_t lags[2])
{
    base_movie(movie);
    memset(events, 0, 3u * sizeof *events);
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
    movie->events.events = events;
    movie->events.count = 3u;
    lags[0] = 3u;
    lags[1] = 9u;
    movie->lag_frames = lags;
    movie->lag_count = 2u;
    movie->lag_total = 2u;
}

/* Allocates and returns the formatted events movie. The caller frees it. */
static char *events_text(size_t *size)
{
    schway__movie movie;
    schway__input_event events[3];
    uint32_t lags[2];
    events_movie(&movie, events, lags);
    return schway__movie_format(&movie, size);
}

/* Allocates and returns the formatted idle movie, BIOS present and no discs. The caller frees it. */
static char *idle_text(size_t *size)
{
    schway__movie movie;
    base_movie(&movie);
    movie.frames = 10u;
    movie.identity.bios_present = 1;
    return schway__movie_format(&movie, size);
}

/* Allocates and returns a formatted disc movie: one disc, no state hash. The caller frees it. */
static char *disc_text(size_t *size)
{
    schway__movie movie;
    base_movie(&movie);
    movie.frames = 10u;
    movie.identity.disc_count = 1u;
    fill_digest(movie.identity.disc[0], 0x40u);
    movie.has_state_hash = 0;
    return schway__movie_format(&movie, size);
}

static schway__movie_status load_text(const char *text, schway__movie *movie,
                                      schway__movie_error *error)
{
    if (!write_file(text, strlen(text))) {
        return SCHWAY__MOVIE_IO;
    }
    return schway__movie_load(PATH, movie, error);
}

static void expect_invalid(const char *text, const char *want1, const char *want2)
{
    schway__movie movie;
    schway__movie_error error;
    schway__movie_status status = load_text(text, &movie, &error);
    CHECK_EQ_U64(status, SCHWAY__MOVIE_INVALID);
    if (status == SCHWAY__MOVIE_INVALID) {
        if (want1 != NULL && strstr(error.message, want1) == NULL) {
            fprintf(stderr, "refusal at line %u was: %s (wanted %s)\n", error.line, error.message,
                    want1);
        }
        if (want1 != NULL) {
            CHECK(strstr(error.message, want1) != NULL);
        }
        if (want2 != NULL) {
            CHECK(strstr(error.message, want2) != NULL);
        }
    }
}

/* --- small string-surgery helpers for tampering with a valid file ------------------------- */

static char *insert_at(const char *text, size_t position, const char *insert)
{
    size_t length = strlen(text);
    size_t add = strlen(insert);
    char *out = (char *)malloc(length + add + 1u);
    if (out == NULL) {
        return NULL;
    }
    memcpy(out, text, position);
    memcpy(out + position, insert, add);
    memcpy(out + position + add, text + position, length - position + 1u);
    return out;
}

static char *replace_first(const char *text, const char *needle, const char *replacement)
{
    const char *at = strstr(text, needle);
    if (at == NULL) {
        return NULL;
    }
    size_t before = (size_t)(at - text);
    size_t needle_length = strlen(needle);
    size_t replacement_length = strlen(replacement);
    size_t length = strlen(text);
    char *out = (char *)malloc(length - needle_length + replacement_length + 1u);
    if (out == NULL) {
        return NULL;
    }
    memcpy(out, text, before);
    memcpy(out + before, replacement, replacement_length);
    memcpy(out + before + replacement_length, at + needle_length,
           length - before - needle_length + 1u);
    return out;
}

/* Removes the whole line that contains needle, including its newline. */
static char *remove_line(const char *text, const char *needle)
{
    const char *at = strstr(text, needle);
    if (at == NULL) {
        return NULL;
    }
    const char *line_start = at;
    while (line_start > text && line_start[-1] != '\n') {
        line_start--;
    }
    const char *line_end = at;
    while (*line_end != '\0' && *line_end != '\n') {
        line_end++;
    }
    if (*line_end == '\n') {
        line_end++;
    }
    size_t before = (size_t)(line_start - text);
    size_t after = strlen(line_end);
    char *out = (char *)malloc(before + after + 1u);
    if (out == NULL) {
        return NULL;
    }
    memcpy(out, text, before);
    memcpy(out + before, line_end, after + 1u);
    return out;
}

/* Removes from needle through the end of its line, keeping the newline. */
static char *erase_to_line_end(const char *text, const char *needle)
{
    const char *at = strstr(text, needle);
    if (at == NULL) {
        return NULL;
    }
    const char *end = at;
    while (*end != '\0' && *end != '\n') {
        end++;
    }
    size_t before = (size_t)(at - text);
    size_t after = strlen(end);
    char *out = (char *)malloc(before + after + 1u);
    if (out == NULL) {
        return NULL;
    }
    memcpy(out, text, before);
    memcpy(out + before, end, after + 1u);
    return out;
}

/* Inserts text right after the first line that begins with the given prefix. */
static char *insert_after_line(const char *text, const char *prefix, const char *insert)
{
    const char *at = strstr(text, prefix);
    if (at == NULL) {
        return NULL;
    }
    const char *newline = strchr(at, '\n');
    if (newline == NULL) {
        return NULL;
    }
    return insert_at(text, (size_t)(newline - text) + 1u, insert);
}

static char *append_text(const char *text, const char *suffix)
{
    return insert_at(text, strlen(text), suffix);
}

/* --- emulated time and the input-display line, both without an instance --------------------- */

static void time_format(void)
{
    char out[13];
    /* Frame 1 is the start of the timeline: index zero is always midnight. */
    CHECK_EQ_U64(schway__movie_time(out, 0u, 53693175u, 897619u), 12u);
    CHECK(strcmp(out, "00:00:00.000") == 0);
    CHECK_EQ_U64(schway__movie_time(out, 0u, 53203425u, 1069484u), 12u);
    CHECK(strcmp(out, "00:00:00.000") == 0);
    /* Index one is one frame from the core's own rational, truncated, not a nominal rate. */
    CHECK_EQ_U64(schway__movie_time(out, 1u, 53693175u, 897619u), 12u);
    CHECK(strcmp(out, "00:00:00.016") == 0);
    CHECK_EQ_U64(schway__movie_time(out, 1u, 53203425u, 1069484u), 12u);
    CHECK(strcmp(out, "00:00:00.020") == 0);
    /* A missing rate is refused rather than dividing by zero. */
    CHECK_EQ_U64(schway__movie_time(out, 1u, 0u, 897619u), 0u);
}

static void input_line_format(void)
{
    schway_input snapshot;
    memset(&snapshot, 0, sizeof snapshot);
    snapshot.size = (uint32_t)sizeof snapshot;
    for (uint32_t index = 0u; index < 2u; index++) {
        for (size_t axis = 0u; axis < 4u; axis++) {
            snapshot.axes[index][axis] = 128u;
        }
    }
    char line[256];

    /* A released port is '.'. */
    CHECK_EQ_U64(schway__movie_input_line(line, sizeof line, &snapshot), strlen("p1=. p2=."));
    CHECK(strcmp(line, "p1=. p2=.") == 0);

    /* U then X keeps the documented order, and the struct's right-first axes print as script
       order left X, left Y, right X, right Y. */
    snapshot.device[0] = SCHWAY_INPUT_DEVICE_DIGITAL;
    snapshot.buttons[0] = (uint16_t)((1u << 4) | (1u << 14)); /* U and X */
    snapshot.axes[0][0] = 200u; /* right X */
    snapshot.axes[0][1] = 210u; /* right Y */
    snapshot.axes[0][2] = 100u; /* left X */
    snapshot.axes[0][3] = 110u; /* left Y */
    const char *want = "p1=digital:UX:100,110,200,210 p2=.";
    CHECK_EQ_U64(schway__movie_input_line(line, sizeof line, &snapshot), strlen(want));
    CHECK(strcmp(line, want) == 0);

    /* The DualShock analog-button marker is the final glyph. */
    snapshot.device[0] = SCHWAY_INPUT_DEVICE_DUALSHOCK;
    snapshot.analog_button[0] = 1u;
    CHECK(schway__movie_input_line(line, sizeof line, &snapshot) > 0u);
    CHECK(strstr(line, "p1=dualshock:UXM:") != NULL);

    /* A buffer that cannot hold the line is refused with zero. */
    char small[8];
    CHECK_EQ_U64(schway__movie_input_line(small, sizeof small, &snapshot), 0u);
}

/* --- positive round trip ------------------------------------------------------------------ */

/* The stop token is informational and lives in a fixed field: a longer token truncates to the
   field and stays terminated, so no caller can overrun it. */
static void stop_token_truncation(void)
{
    schway__movie movie;
    memset(&movie, 0, sizeof movie);
    schway__movie_set_stop(&movie, "frame");
    CHECK(strcmp(movie.stop, "frame") == 0);
    schway__movie_set_stop(&movie, "0123456789abcdefghij");
    CHECK_EQ_U64(strlen(movie.stop), SCHWAY__MOVIE_STOP_MAX - 1u);
    CHECK(strcmp(movie.stop, "0123456789abcde") == 0);
    schway__movie_set_stop(&movie, NULL);
    CHECK(strcmp(movie.stop, "") == 0);
}

static void round_trip(void)
{
    schway__movie movie;
    schway__input_event events[3];
    uint32_t lags[2];
    events_movie(&movie, events, lags);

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
    CHECK_EQ_U64(loaded.identity.content_present, 1u);
    CHECK(memcmp(loaded.identity.content, movie.identity.content, 32u) == 0);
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
    size_t size = 0u;
    char *bytes = idle_text(&size);
    CHECK(bytes != NULL);
    if (bytes != NULL) {
        CHECK(strstr(bytes, "---\nhash frame=") != NULL);
        free(bytes);
    }
}

/* The trailer accepts uppercase hex but stores the canonical lowercase form a replay compares. */
static void uppercase_trailer(void)
{
    size_t size = 0u;
    char *text = idle_text(&size);
    CHECK(text != NULL);
    if (text == NULL) {
        return;
    }
    char *trailer = strstr(text, "\nhash frame=");
    CHECK(trailer != NULL);
    if (trailer == NULL) {
        free(text);
        return;
    }
    int in_value = 0;
    for (char *p = trailer + 1; *p != '\0' && *p != '\n'; p++) {
        if (*p == '=') {
            in_value = 1;
        } else if (*p == ' ') {
            in_value = 0;
        } else if (in_value && *p >= 'a' && *p <= 'f') {
            *p = (char)(*p - 'a' + 'A');
        }
    }
    schway__movie movie;
    schway__movie_error error;
    schway__movie_status status = load_text(text, &movie, &error);
    free(text);
    CHECK_EQ_U64(status, SCHWAY__MOVIE_OK);
    if (status != SCHWAY__MOVIE_OK) {
        return;
    }
    char want[65];
    fill_hex(want, 'a');
    CHECK(strcmp(movie.hash_frame, want) == 0);
    fill_hex(want, 'b');
    CHECK(strcmp(movie.hash_audio, want) == 0);
    fill_hex(want, 'c');
    CHECK(strcmp(movie.hash_state, want) == 0);
    schway__movie_release(&movie);
}

/* --- strict reader refusals --------------------------------------------------------------- */

static void strict_refusals(void)
{
    size_t size = 0u;
    char *valid = events_text(&size);
    CHECK(valid != NULL);
    if (valid == NULL) {
        return;
    }

    /* A bad version: the number is expected against found. */
    char *variant = replace_first(valid, "schway-movie 1", "schway-movie 2");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "1", "2");
        free(variant);
    }

    /* A missing mandatory key names the key. */
    variant = remove_line(valid, "lag total=");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "lag", NULL);
        free(variant);
    }
    variant = remove_line(valid, "content sha256=");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "content", NULL);
        free(variant);
    }

    /* An unknown header key. */
    variant = insert_after_line(valid, "schway-movie 1", "bogus x=1\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "bogus", NULL);
        free(variant);
    }

    /* A duplicated header key. */
    variant = insert_after_line(valid, "schway-movie 1", "frames 20 stop=frame\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "frames", NULL);
        free(variant);
    }

    /* A frames value above the runner's own bound would make a replay loop past UINT32_MAX. */
    variant = replace_first(valid, "frames 20 stop=frame", "frames 1000001 stop=frame");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "frames expected 1..1000000", "1000001");
        free(variant);
    }
    variant = replace_first(valid, "frames 20 stop=frame", "frames 4294967295 stop=frame");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "frames expected 1..1000000", "4294967295");
        free(variant);
    }

    /* An unknown body keyword. */
    variant = insert_at(valid, (size_t)(strstr(valid, "---\n") - valid) + 4u, "frobnicate 5\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "frame", NULL);
        free(variant);
    }

    /* A record frame above the header's frames: expected against found. */
    variant = replace_first(valid, "\n2 p1=", "\n99 p1=");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "20", "99");
        free(variant);
    }

    /* A record frame that decreases. */
    variant = replace_first(valid, "\n6 p1=", "\n1 p1=");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "frame", NULL);
        free(variant);
    }

    /* Two conflicting input records at one frame. */
    variant = insert_after_line(
        valid, "2 p1=digital:Us:50,60,200,100 p2=.",
        "2 p1=digital:X:128,128,128,128 p2=.\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "input record", NULL);
        free(variant);
    }

    /* A duplicate lag marker and an out-of-range lag marker. */
    variant = replace_first(valid, "\nlag 9\n", "\nlag 3\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "lag frame", NULL);
        free(variant);
    }
    variant = replace_first(valid, "\nlag 9\n", "\nlag 99\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "20", "99");
        free(variant);
    }

    /* A non-ASCII byte and a CR without an LF. */
    /* A hex escape rather than (char)0x80: MSVC's char is signed, so the cast is C4310. */
    const char bad_byte[2] = "\x80";
    variant = insert_at(valid, (size_t)(strstr(valid, "---\n") - valid), bad_byte);
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "ASCII", NULL);
        free(variant);
    }
    const char bare_cr[2] = {'\r', '\0'};
    variant = insert_at(valid, (size_t)(strstr(valid, "---\n") - valid), bare_cr);
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "CR", NULL);
        free(variant);
    }

    /* A trailer that lacks state= when the movie has no disc. */
    variant = erase_to_line_end(valid, " state=");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "state", "none");
        free(variant);
    }

    /* A byte after the trailer. */
    variant = append_text(valid, "garbage\n");
    CHECK(variant != NULL);
    if (variant != NULL) {
        expect_invalid(variant, "end of file", NULL);
        free(variant);
    }

    free(valid);

    /* A disc movie's trailer must omit state=. */
    size_t disc_size = 0u;
    char *disc = disc_text(&disc_size);
    CHECK(disc != NULL);
    if (disc != NULL) {
        const char *trailer = strstr(disc, "\nhash frame=");
        CHECK(trailer != NULL);
        if (trailer != NULL) {
            char *state_line = (char *)malloc(disc_size + 80u);
            CHECK(state_line != NULL);
            if (state_line != NULL) {
                const char *newline = strchr(trailer + 1, '\n');
                size_t at = (size_t)(newline - disc);
                memcpy(state_line, disc, at);
                size_t used = at;
                memcpy(state_line + used, " state=", sizeof " state=" - 1u);
                used += sizeof " state=" - 1u;
                memset(state_line + used, 'd', 64u);
                used += 64u;
                memcpy(state_line + used, "\n", sizeof "\n"); /* includes the NUL */
                expect_invalid(state_line, "state", "none");
                free(state_line);
            }
        }
        free(disc);
    }
}

/* A lag marker past the declared frame count is refused. The header frames value is capped at the
   record cap, so at most 1,000,000 strictly increasing markers can ever reach the lag array; the
   record-cap guard in push_lag is therefore defence in depth and no file can exercise it. This
   control proves the range check that keeps the array bounded in practice. */
static void lag_marker_beyond_frames_refused(void)
{
    const uint32_t extra = 1000001u;
    size_t capacity = 4096u + (size_t)extra * 16u;
    char *text = (char *)malloc(capacity);
    CHECK(text != NULL);
    if (text == NULL) {
        return;
    }
    int n = snprintf(text, capacity,
                     "schway-movie 1\n"
                     "core behaviour=21 state-format=22\n"
                     "library 0.1.0\n"
                     "profile board=pu18 region=ntsc-u flags=0 disc-flags=0\n"
                     "frames 1000000 stop=frame\n"
                     "bios sha256=none\n"
                     "content sha256=none\n"
                     "disc count=0\n"
                     "lag total=1000001\n"
                     "multitap port1=0 port2=0\n"
                     "---\n");
    CHECK(n > 0);
    size_t used = (size_t)n;
    for (uint32_t frame = 1u; frame <= extra; frame++) {
        n = snprintf(text + used, capacity - used, "lag %lu\n", (unsigned long)frame);
        CHECK(n > 0);
        used += (size_t)n;
    }
    expect_invalid(text, "lag frame", "1000001");
    free(text);
}

/* --- identity check ----------------------------------------------------------------------- */

static void identity_checks(void)
{
    size_t size = 0u;
    char *text = idle_text(&size);
    CHECK(text != NULL);
    if (text == NULL) {
        return;
    }
    schway__movie movie;
    schway__movie_error error;
    schway__movie_status status = load_text(text, &movie, &error);
    free(text);
    CHECK_EQ_U64(status, SCHWAY__MOVIE_OK);
    if (status != SCHWAY__MOVIE_OK) {
        return;
    }

    schway__movie_identity actual = movie.identity;
    schway__movie_error check_error;
    CHECK_EQ_U64(schway__movie_check(&movie, &actual, 21u, 22u, &check_error), SCHWAY__MOVIE_OK);

    CHECK_EQ_U64(schway__movie_check(&movie, &actual, 20u, 22u, &check_error), SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "behaviour") != NULL);
    CHECK(strstr(check_error.message, "21") != NULL);
    CHECK(strstr(check_error.message, "20") != NULL);

    CHECK_EQ_U64(schway__movie_check(&movie, &actual, 21u, 21u, &check_error), SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "state format") != NULL);

    schway__movie_identity no_bios = actual;
    no_bios.bios_present = 0;
    CHECK_EQ_U64(schway__movie_check(&movie, &no_bios, 21u, 22u, &check_error),
                 SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "bios sha256") != NULL);
    CHECK(strstr(check_error.message, "none") != NULL);

    schway__movie_identity wrong_bios = actual;
    wrong_bios.bios[0] ^= 0xFFu;
    CHECK_EQ_U64(schway__movie_check(&movie, &wrong_bios, 21u, 22u, &check_error),
                 SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "bios sha256") != NULL);

    schway__movie_identity no_content = actual;
    no_content.content_present = 0;
    CHECK_EQ_U64(schway__movie_check(&movie, &no_content, 21u, 22u, &check_error),
                 SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "content sha256") != NULL);
    CHECK(strstr(check_error.message, "none") != NULL);

    schway__movie_identity wrong_content = actual;
    wrong_content.content[0] ^= 0xFFu;
    CHECK_EQ_U64(schway__movie_check(&movie, &wrong_content, 21u, 22u, &check_error),
                 SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "content sha256") != NULL);

    schway__movie_identity wrong_discs = actual;
    wrong_discs.disc_count = 1u;
    fill_digest(wrong_discs.disc[0], 0x70u);
    CHECK_EQ_U64(schway__movie_check(&movie, &wrong_discs, 21u, 22u, &check_error),
                 SCHWAY__MOVIE_INVALID);
    CHECK(strstr(check_error.message, "disc count") != NULL);

    /* A matched disc movie, then a per-member digest mismatch. */
    size_t disc_size = 0u;
    char *disc = disc_text(&disc_size);
    CHECK(disc != NULL);
    if (disc != NULL) {
        schway__movie disc_movie;
        status = load_text(disc, &disc_movie, &check_error);
        free(disc);
        CHECK_EQ_U64(status, SCHWAY__MOVIE_OK);
        if (status == SCHWAY__MOVIE_OK) {
            schway__movie_identity disc_actual = disc_movie.identity;
            CHECK_EQ_U64(schway__movie_check(&disc_movie, &disc_actual, 21u, 22u, &check_error),
                         SCHWAY__MOVIE_OK);
            disc_actual.disc[0][31] ^= 0xFFu;
            CHECK_EQ_U64(schway__movie_check(&disc_movie, &disc_actual, 21u, 22u, &check_error),
                         SCHWAY__MOVIE_INVALID);
            CHECK(strstr(check_error.message, "disc 0 sha256") != NULL);
            schway__movie_release(&disc_movie);
        }
    }

    schway__movie_release(&movie);
}

int main(void)
{
    time_format();
    input_line_format();
    stop_token_truncation();
    round_trip();
    format_line_golden();
    idle_movie();
    uppercase_trailer();
    strict_refusals();
    lag_marker_beyond_frames_refused();
    identity_checks();
    CHECK_DONE();
}
