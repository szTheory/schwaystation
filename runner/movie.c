/* The version-1 movie text format. A pure module: it reads plain data supplied by the caller and
   never touches a core instance, a disc image, a clock or the environment. The published contract is
   in docs/runner.md; the body grammar is the shared input-script parser in inputs.c, so the two
   readers cannot drift. */
#include "movie.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MOVIE_RECORDS_MAX 1000000u
/* The same frame bound the runner CLI accepts for --frames, so a replay cannot loop past it. */
#define MOVIE_FRAMES_MAX 1000000u

#define SEEN_CORE (1u << 0)
#define SEEN_LIBRARY (1u << 1)
#define SEEN_PROFILE (1u << 2)
#define SEEN_FRAMES (1u << 3)
#define SEEN_BIOS (1u << 4)
#define SEEN_DISC_COUNT (1u << 5)
#define SEEN_LAG_TOTAL (1u << 6)
#define SEEN_MULTITAP (1u << 7)
#define SEEN_CONTENT (1u << 8)
#define SEEN_ALL (SEEN_CORE | SEEN_LIBRARY | SEEN_PROFILE | SEEN_FRAMES | SEEN_BIOS | SEEN_DISC_COUNT | \
                  SEEN_LAG_TOTAL | SEEN_MULTITAP | SEEN_CONTENT)

static void set_error(schway__movie_error *error, uint32_t line, const char *format, ...)
{
    if (error == NULL) {
        return;
    }
    error->line = line;
    va_list args;
    va_start(args, format);
    vsnprintf(error->message, sizeof error->message, format, args);
    va_end(args);
}

/* --- numeric and hex helpers ---------------------------------------------------------------- */

static int parse_decimal(const char *text, uint32_t *out)
{
    uint32_t value = 0u;
    if (text == NULL || *text == '\0') {
        return 0;
    }
    for (const char *p = text; *p != '\0'; p++) {
        if (*p < '0' || *p > '9') {
            return 0;
        }
        uint32_t digit = (uint32_t)(*p - '0');
        if (value > (UINT32_MAX - digit) / 10u) {
            return 0;
        }
        value = value * 10u + digit;
    }
    *out = value;
    return 1;
}

static int hex_digit(char c, uint32_t *out)
{
    if (c >= '0' && c <= '9') {
        *out = (uint32_t)(c - '0');
    } else if (c >= 'a' && c <= 'f') {
        *out = (uint32_t)(c - 'a') + 10u;
    } else if (c >= 'A' && c <= 'F') {
        *out = (uint32_t)(c - 'A') + 10u;
    } else {
        return 0;
    }
    return 1;
}

static int parse_hex_u32(const char *text, uint32_t *out)
{
    if (text == NULL || *text == '\0') {
        return 0;
    }
    uint32_t value = 0u;
    for (const char *p = text; *p != '\0'; p++) {
        uint32_t digit = 0u;
        if (!hex_digit(*p, &digit) || value > (UINT32_MAX - digit) / 16u) {
            return 0;
        }
        value = value * 16u + digit;
    }
    *out = value;
    return 1;
}

static int parse_hex32(const char *text, uint8_t out[32])
{
    if (text == NULL || strlen(text) != 64u) {
        return 0;
    }
    for (size_t i = 0u; i < 32u; i++) {
        uint32_t high = 0u;
        uint32_t low = 0u;
        if (!hex_digit(text[i * 2u], &high) || !hex_digit(text[i * 2u + 1u], &low)) {
            return 0;
        }
        out[i] = (uint8_t)((high << 4u) | low);
    }
    return 1;
}

static void hex32(const uint8_t in[32], char out[65])
{
    static const char DIGITS[] = "0123456789abcdef";
    for (size_t i = 0u; i < 32u; i++) {
        out[i * 2u] = DIGITS[in[i] >> 4u];
        out[i * 2u + 1u] = DIGITS[in[i] & 0x0Fu];
    }
    out[64] = '\0';
}

/* A token split from a mutable line on spaces and tabs. */
static char *field(char **cursor)
{
    char *p = *cursor;
    while (*p == ' ' || *p == '\t') {
        p++;
    }
    if (*p == '\0') {
        *cursor = p;
        return NULL;
    }
    char *start = p;
    while (*p != '\0' && *p != ' ' && *p != '\t') {
        p++;
    }
    if (*p != '\0') {
        *p++ = '\0';
    }
    *cursor = p;
    return start;
}

static const char *skip_spaces(const char *p)
{
    while (*p == ' ' || *p == '\t') {
        p++;
    }
    return p;
}

static int is_ignorable(const char *line)
{
    const char *p = skip_spaces(line);
    return *p == '\0' || *p == '#';
}

static int is_keyword(const char *line, const char *keyword)
{
    const char *p = skip_spaces(line);
    size_t length = strlen(keyword);
    return strncmp(p, keyword, length) == 0 &&
           (p[length] == '\0' || p[length] == ' ' || p[length] == '\t');
}

/* --- names and vocabulary ------------------------------------------------------------------- */

static const char *board_name(uint32_t board)
{
    switch (board) {
    case 0u:
    case 4u: /* SCHWAY_BOARD_PU18, the create default */
        return "pu18";
    case 1u:
        return "pu7";
    case 2u:
        return "pu8-early";
    case 3u:
        return "pu8-late";
    case 5u:
        return "pu20";
    case 6u:
        return "pu22";
    case 7u:
        return "pu23";
    case 8u:
        return "pm41";
    case 9u:
        return "pm41-2";
    default:
        return NULL;
    }
}

static int board_from_name(const char *name, uint32_t *out)
{
    static const char *const NAMES[] = {NULL, "pu7", "pu8-early", "pu8-late", "pu18",
                                        "pu20", "pu22", "pu23", "pm41", "pm41-2"};
    for (uint32_t i = 1u; i < sizeof NAMES / sizeof NAMES[0]; i++) {
        if (strcmp(name, NAMES[i]) == 0) {
            *out = i;
            return 1;
        }
    }
    return 0;
}

static const char *region_name(uint32_t region)
{
    switch (region) {
    case 1u:
        return "ntsc-j";
    case 2u:
        return "ntsc-u";
    case 3u:
        return "pal";
    default:
        return NULL;
    }
}

static int region_from_name(const char *name, uint32_t *out)
{
    if (strcmp(name, "ntsc-j") == 0) {
        *out = 1u;
    } else if (strcmp(name, "ntsc-u") == 0) {
        *out = 2u;
    } else if (strcmp(name, "pal") == 0) {
        *out = 3u;
    } else {
        return 0;
    }
    return 1;
}

static int stop_valid(const char *stop)
{
    static const char *const STOPS[] = {"frame", "signal", "mailbox", "hook", "fault", "hang", "budget"};
    for (size_t i = 0u; i < sizeof STOPS / sizeof STOPS[0]; i++) {
        if (strcmp(stop, STOPS[i]) == 0) {
            return 1;
        }
    }
    return 0;
}

/* --- strict header and body parsing --------------------------------------------------------- */

/* Parses an unsigned decimal into out after the "key=" prefix. Returns 1 on success. */
static int key_value_u32(const char *text, const char *key, uint32_t *out)
{
    size_t length = strlen(key);
    if (strncmp(text, key, length) != 0) {
        return 0;
    }
    return parse_decimal(text + length, out);
}

/* Parses one header key line. Returns 1 on success, 0 on a refused line with error filled. */
static int header_line(schway__movie *movie, uint32_t *seen, uint32_t *disc_lines, char *line,
                       uint32_t number, schway__movie_error *error)
{
    char *cursor = line;
    char *key = field(&cursor);
    if (key == NULL) {
        return 1;
    }
    if (strcmp(key, "core") == 0) {
        uint32_t behaviour = 0u;
        uint32_t state_format = 0u;
        char *a = field(&cursor);
        char *b = field(&cursor);
        char *extra = field(&cursor);
        if (extra != NULL || a == NULL || b == NULL ||
            !key_value_u32(a, "behaviour=", &behaviour) ||
            !key_value_u32(b, "state-format=", &state_format)) {
            set_error(error, number,
                      "core line expected 'core behaviour=<n> state-format=<n>' found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_CORE) != 0u) {
            set_error(error, number, "duplicate header key 'core'");
            return 0;
        }
        movie->behaviour_revision = behaviour;
        movie->state_format = state_format;
        *seen |= SEEN_CORE;
        return 1;
    }
    if (strcmp(key, "library") == 0) {
        char *value = field(&cursor);
        char *extra = field(&cursor);
        uint32_t major = 0u, minor = 0u, patch = 0u;
        char *dot1 = value != NULL ? strchr(value, '.') : NULL;
        char *dot2 = dot1 != NULL ? strchr(dot1 + 1, '.') : NULL;
        if (extra != NULL || value == NULL || dot1 == NULL || dot2 == NULL) {
            set_error(error, number, "library line expected 'library <major>.<minor>.<patch>' found '%s'",
                      line);
            return 0;
        }
        *dot1 = '\0';
        *dot2 = '\0';
        if (!parse_decimal(value, &major) || !parse_decimal(dot1 + 1, &minor) ||
            !parse_decimal(dot2 + 1, &patch)) {
            set_error(error, number, "library version expected three decimal numbers found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_LIBRARY) != 0u) {
            set_error(error, number, "duplicate header key 'library'");
            return 0;
        }
        movie->library_major = major;
        movie->library_minor = minor;
        movie->library_patch = patch;
        *seen |= SEEN_LIBRARY;
        return 1;
    }
    if (strcmp(key, "profile") == 0) {
        char *board = field(&cursor);
        char *region = field(&cursor);
        char *flags = field(&cursor);
        char *disc_flags = field(&cursor);
        char *extra = field(&cursor);
        uint32_t board_value = 0u, region_value = 0u, flag_value = 0u, disc_flag_value = 0u;
        int ok = extra == NULL && board != NULL && region != NULL && flags != NULL &&
                 disc_flags != NULL &&
                 strncmp(board, "board=", 6) == 0 && board_from_name(board + 6, &board_value) &&
                 strncmp(region, "region=", 7) == 0 && region_from_name(region + 7, &region_value) &&
                 strncmp(flags, "flags=", 6) == 0 && parse_hex_u32(flags + 6, &flag_value) &&
                 strncmp(disc_flags, "disc-flags=", 11) == 0 &&
                 parse_hex_u32(disc_flags + 11, &disc_flag_value);
        if (!ok) {
            set_error(error, number,
                      "profile line expected 'profile board=<name> region=<name> flags=<hex> "
                      "disc-flags=<hex>' found '%s'",
                      line);
            return 0;
        }
        if ((*seen & SEEN_PROFILE) != 0u) {
            set_error(error, number, "duplicate header key 'profile'");
            return 0;
        }
        movie->profile.board = board_value;
        movie->profile.region = region_value;
        movie->profile.flags = flag_value;
        movie->profile.disc_flags = disc_flag_value;
        *seen |= SEEN_PROFILE;
        return 1;
    }
    if (strcmp(key, "frames") == 0) {
        char *frames = field(&cursor);
        char *stop = field(&cursor);
        char *extra = field(&cursor);
        uint32_t frames_value = 0u;
        if (extra != NULL || frames == NULL || stop == NULL || !parse_decimal(frames, &frames_value) ||
            strncmp(stop, "stop=", 5) != 0 || stop_valid(stop + 5) == 0) {
            set_error(error, number, "frames line expected 'frames <n> stop=<reason>' found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_FRAMES) != 0u) {
            set_error(error, number, "duplicate header key 'frames'");
            return 0;
        }
        if (frames_value == 0u || frames_value > MOVIE_FRAMES_MAX) {
            set_error(error, number, "frames expected 1..%u found %lu", MOVIE_FRAMES_MAX,
                      (unsigned long)frames_value);
            return 0;
        }
        movie->frames = frames_value;
        schway__movie_set_stop(movie, stop + 5);
        *seen |= SEEN_FRAMES;
        return 1;
    }
    if (strcmp(key, "bios") == 0) {
        char *value = field(&cursor);
        char *extra = field(&cursor);
        if (extra != NULL || value == NULL || strncmp(value, "sha256=", 7) != 0) {
            set_error(error, number, "bios line expected 'bios sha256=<hex>|none' found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_BIOS) != 0u) {
            set_error(error, number, "duplicate header key 'bios'");
            return 0;
        }
        if (strcmp(value + 7, "none") == 0) {
            movie->identity.bios_present = 0;
        } else if (!parse_hex32(value + 7, movie->identity.bios)) {
            set_error(error, number, "bios sha256 expected 64 hex digits found '%s'", value + 7);
            return 0;
        } else {
            movie->identity.bios_present = 1;
        }
        *seen |= SEEN_BIOS;
        return 1;
    }
    if (strcmp(key, "content") == 0) {
        char *value = field(&cursor);
        char *extra = field(&cursor);
        if (extra != NULL || value == NULL || strncmp(value, "sha256=", 7) != 0) {
            set_error(error, number, "content line expected 'content sha256=<hex>|none' found '%s'",
                      line);
            return 0;
        }
        if ((*seen & SEEN_CONTENT) != 0u) {
            set_error(error, number, "duplicate header key 'content'");
            return 0;
        }
        if (strcmp(value + 7, "none") == 0) {
            movie->identity.content_present = 0;
        } else if (!parse_hex32(value + 7, movie->identity.content)) {
            set_error(error, number, "content sha256 expected 64 hex digits found '%s'", value + 7);
            return 0;
        } else {
            movie->identity.content_present = 1;
        }
        *seen |= SEEN_CONTENT;
        return 1;
    }
    if (strcmp(key, "disc") == 0) {
        char *second = field(&cursor);
        if (second != NULL && strncmp(second, "count=", 6) == 0) {
            char *extra = field(&cursor);
            uint32_t count = 0u;
            if (extra != NULL || !parse_decimal(second + 6, &count) || count > SCHWAY__MOVIE_MAX_DISCS) {
                set_error(error, number, "disc count expected 0..32 found '%s'", second + 6);
                return 0;
            }
            if ((*seen & SEEN_DISC_COUNT) != 0u) {
                set_error(error, number, "duplicate header key 'disc count'");
                return 0;
            }
            movie->identity.disc_count = count;
            *seen |= SEEN_DISC_COUNT;
            return 1;
        }
        char *third = field(&cursor);
        char *extra = field(&cursor);
        uint32_t index = 0u;
        if ((*seen & SEEN_DISC_COUNT) == 0u) {
            set_error(error, number, "disc member expected after 'disc count=<n>' found '%s'", line);
            return 0;
        }
        if (extra != NULL || second == NULL || third == NULL || !parse_decimal(second, &index) ||
            strncmp(third, "sha256=", 7) != 0) {
            set_error(error, number, "disc member expected 'disc <index> sha256=<hex>' found '%s'", line);
            return 0;
        }
        if (index >= movie->identity.disc_count) {
            set_error(error, number, "disc index expected 0..%lu found %lu",
                      (unsigned long)(movie->identity.disc_count - 1u), (unsigned long)index);
            return 0;
        }
        if (index != *disc_lines) {
            set_error(error, number, "disc index expected %lu found %lu", (unsigned long)*disc_lines,
                      (unsigned long)index);
            return 0;
        }
        if (!parse_hex32(third + 7, movie->identity.disc[index])) {
            set_error(error, number, "disc sha256 expected 64 hex digits found '%s'", third + 7);
            return 0;
        }
        (*disc_lines)++;
        return 1;
    }
    if (strcmp(key, "lag") == 0) {
        char *total = field(&cursor);
        char *extra = field(&cursor);
        uint32_t value = 0u;
        if (extra != NULL || total == NULL || !key_value_u32(total, "total=", &value)) {
            set_error(error, number, "lag line expected 'lag total=<n>' found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_LAG_TOTAL) != 0u) {
            set_error(error, number, "duplicate header key 'lag total'");
            return 0;
        }
        movie->lag_total = value;
        *seen |= SEEN_LAG_TOTAL;
        return 1;
    }
    if (strcmp(key, "multitap") == 0) {
        char *port1 = field(&cursor);
        char *port2 = field(&cursor);
        char *extra = field(&cursor);
        uint32_t first = 0u, second = 0u;
        if (extra != NULL || port1 == NULL || port2 == NULL ||
            !key_value_u32(port1, "port1=", &first) || !key_value_u32(port2, "port2=", &second) ||
            first > 1u || second > 1u) {
            set_error(error, number,
                      "multitap line expected 'multitap port1=<0|1> port2=<0|1>' found '%s'", line);
            return 0;
        }
        if ((*seen & SEEN_MULTITAP) != 0u) {
            set_error(error, number, "duplicate header key 'multitap'");
            return 0;
        }
        movie->profile.multitap[0] = first;
        movie->profile.multitap[1] = second;
        *seen |= SEEN_MULTITAP;
        return 1;
    }
    set_error(error, number, "unknown header key '%s'", key);
    return 0;
}

/* --- file reading --------------------------------------------------------------------------- */

static int ascii_scan(const char *text, size_t size, uint32_t *bad_line, schway__movie_error *error)
{
    uint32_t line = 1u;
    for (size_t i = 0u; i < size; i++) {
        unsigned char byte = (unsigned char)text[i];
        if (byte == (unsigned char)'\n') {
            line++;
        } else if (byte == (unsigned char)'\r') {
            if (i + 1u >= size || text[i + 1u] != '\n') {
                *bad_line = line;
                set_error(error, line, "line ending expected LF after CR found a bare CR");
                return 0;
            }
        } else if (byte > 0x7Eu || (byte < 0x20u && byte != (unsigned char)'\t')) {
            *bad_line = line;
            set_error(error, line, "byte expected printable ASCII found 0x%02x", (unsigned)byte);
            return 0;
        }
    }
    return 1;
}

/* Grows the body event array. Returns 1 on success, 0 on memory or record-cap failure. */
static int push_event(schway__movie *movie, const schway__input_event *event,
                      schway__movie_error *error, uint32_t number)
{
    if (movie->events.count == MOVIE_RECORDS_MAX) {
        set_error(error, number, "movie body expected at most %u records found more", MOVIE_RECORDS_MAX);
        return 0;
    }
    if (movie->events.count == movie->events_capacity) {
        size_t next = movie->events_capacity == 0u ? 16u : movie->events_capacity * 2u;
        if (next > MOVIE_RECORDS_MAX) {
            next = MOVIE_RECORDS_MAX;
        }
        if (next > SIZE_MAX / sizeof *movie->events.events) {
            set_error(error, number, "movie body is too large");
            return 0;
        }
        schway__input_event *grown =
            (schway__input_event *)realloc(movie->events.events, next * sizeof *movie->events.events);
        if (grown == NULL) {
            set_error(error, number, "out of memory");
            return 0;
        }
        movie->events.events = grown;
        movie->events_capacity = next;
    }
    movie->events.events[movie->events.count++] = *event;
    return 1;
}

/* Grows the lag-marker array. Returns 1 on success, 0 on memory or record-cap failure. */
static int push_lag(schway__movie *movie, uint32_t frame, schway__movie_error *error, uint32_t number)
{
    if (movie->lag_count == MOVIE_RECORDS_MAX) {
        set_error(error, number, "movie body expected at most %u lag markers found more",
                  MOVIE_RECORDS_MAX);
        return 0;
    }
    if (movie->lag_count == movie->lag_capacity) {
        size_t next = movie->lag_capacity == 0u ? 16u : movie->lag_capacity * 2u;
        if (next > MOVIE_RECORDS_MAX) {
            next = MOVIE_RECORDS_MAX;
        }
        if (next > SIZE_MAX / sizeof *movie->lag_frames) {
            set_error(error, number, "lag marker list is too large");
            return 0;
        }
        uint32_t *grown = (uint32_t *)realloc(movie->lag_frames, next * sizeof *movie->lag_frames);
        if (grown == NULL) {
            set_error(error, number, "out of memory");
            return 0;
        }
        movie->lag_frames = grown;
        movie->lag_capacity = next;
    }
    movie->lag_frames[movie->lag_count++] = frame;
    return 1;
}

/* Parses "lag <frame>" in the body. Returns 1 on success. */
static int body_lag(schway__movie *movie, char *line, uint32_t number, uint32_t prior,
                    schway__movie_error *error)
{
    char *cursor = line;
    char *keyword = field(&cursor);
    char *value = field(&cursor);
    char *extra = field(&cursor);
    uint32_t frame = 0u;
    if (keyword == NULL || value == NULL || extra != NULL || !parse_decimal(value, &frame)) {
        set_error(error, number, "lag marker expected 'lag <frame>' found '%s'", line);
        return 0;
    }
    if (frame == 0u || frame > movie->frames) {
        set_error(error, number, "lag frame expected 1..%lu found %lu",
                  (unsigned long)movie->frames, (unsigned long)frame);
        return 0;
    }
    if (movie->lag_count != 0u && frame <= prior) {
        set_error(error, number, "lag frame expected greater than %lu found %lu", (unsigned long)prior,
                  (unsigned long)frame);
        return 0;
    }
    if (!push_lag(movie, frame, error, number)) {
        return 0;
    }
    return 1;
}

/* Parses the "hash ..." trailer. Returns 1 on success. */
static int body_trailer(schway__movie *movie, char *line, uint32_t number, schway__movie_error *error)
{
    char *cursor = line;
    char *keyword = field(&cursor);
    char *frame = field(&cursor);
    char *audio = field(&cursor);
    char *state = field(&cursor);
    char *extra = field(&cursor);
    if (keyword == NULL || frame == NULL || audio == NULL || extra != NULL) {
        set_error(error, number, "hash trailer expected 'hash frame=<hex> audio=<hex>[ state=<hex>]' "
                                 "found '%s'",
                  line);
        return 0;
    }
    uint8_t frame_digest[32];
    uint8_t audio_digest[32];
    if (strncmp(frame, "frame=", 6) != 0 || !parse_hex32(frame + 6, frame_digest) ||
        strncmp(audio, "audio=", 6) != 0 || !parse_hex32(audio + 6, audio_digest)) {
        set_error(error, number, "hash trailer expected two digests found '%s'", line);
        return 0;
    }
    /* Store the canonical lowercase form: a replay compares these strings with the lowercase
       output of the hash functions, so accepting uppercase input must not change the identity. */
    hex32(frame_digest, movie->hash_frame);
    hex32(audio_digest, movie->hash_audio);
    if (movie->identity.disc_count == 0u) {
        uint8_t state_digest[32];
        if (state == NULL || strncmp(state, "state=", 6) != 0 ||
            !parse_hex32(state + 6, state_digest)) {
            set_error(error, number, "hash state expected 64 hex digits found none");
            return 0;
        }
        hex32(state_digest, movie->hash_state);
        movie->has_state_hash = 1;
    } else {
        if (state != NULL) {
            set_error(error, number, "hash state expected none for a disc movie found '%s'", state);
            return 0;
        }
        movie->has_state_hash = 0;
    }
    if (movie->lag_total != (uint32_t)movie->lag_count) {
        set_error(error, number, "lag total expected %lu found %lu", (unsigned long)movie->lag_count,
                  (unsigned long)movie->lag_total);
        return 0;
    }
    return 1;
}

schway__movie_status schway__movie_load(const char *path, schway__movie *out,
                                        schway__movie_error *error)
{
    if (path == NULL || out == NULL) {
        set_error(error, 0u, "invalid movie argument");
        return SCHWAY__MOVIE_INVALID;
    }
    memset(out, 0, sizeof *out);
    FILE *file = fopen(path, "rb");
    if (file == NULL) {
        set_error(error, 0u, "cannot open movie file");
        return SCHWAY__MOVIE_IO;
    }
    schway__movie_status status = SCHWAY__MOVIE_OK;
    if (fseek(file, 0L, SEEK_END) != 0) {
        status = SCHWAY__MOVIE_IO;
        set_error(error, 0u, "cannot size movie file");
    }
    long length = status == SCHWAY__MOVIE_OK ? ftell(file) : -1L;
    if (status == SCHWAY__MOVIE_OK && length < 0L) {
        status = SCHWAY__MOVIE_IO;
        set_error(error, 0u, "cannot size movie file");
    }
    if (status == SCHWAY__MOVIE_OK && (uint64_t)length > SCHWAY__MOVIE_MAX_BYTES) {
        status = SCHWAY__MOVIE_INVALID;
        set_error(error, 0u, "movie file expected at most 64 MiB found %lu bytes", (unsigned long)length);
    }
    if (status == SCHWAY__MOVIE_OK && fseek(file, 0L, SEEK_SET) != 0) {
        status = SCHWAY__MOVIE_IO;
        set_error(error, 0u, "cannot read movie file");
    }
    size_t size = status == SCHWAY__MOVIE_OK ? (size_t)length : 0u;
    char *text = NULL;
    if (status == SCHWAY__MOVIE_OK) {
        text = (char *)malloc(size + 1u);
        if (text == NULL) {
            status = SCHWAY__MOVIE_MEMORY;
            set_error(error, 0u, "out of memory");
        }
    }
    if (status == SCHWAY__MOVIE_OK) {
        size_t read_size = fread(text, 1u, size, file);
        int extra = fgetc(file);
        if (read_size != size || ferror(file)) {
            status = SCHWAY__MOVIE_IO;
            set_error(error, 0u, "cannot read movie file");
        } else if (extra != EOF) {
            status = SCHWAY__MOVIE_INVALID;
            set_error(error, 0u, "movie file expected to stay the same while read found more bytes");
        }
    }
    if (fclose(file) != 0 && status == SCHWAY__MOVIE_OK) {
        status = SCHWAY__MOVIE_IO;
        set_error(error, 0u, "cannot finish reading movie file");
    }
    if (status != SCHWAY__MOVIE_OK) {
        free(text);
        return status;
    }
    text[size] = '\0';
    uint32_t bad_line = 1u;
    if (!ascii_scan(text, size, &bad_line, error)) {
        free(text);
        return SCHWAY__MOVIE_INVALID;
    }

    enum { HEADER, BODY, DONE } state = HEADER;
    int version_seen = 0;
    int lag_started = 0;
    uint32_t seen = 0u;
    uint32_t disc_lines = 0u;
    int have_input = 0;
    uint32_t input_frame = 0u;
    schway_input input_snapshot;
    uint32_t last_frame = 0u;
    uint32_t last_lag = 0u;
    uint32_t line_number = 1u;
    size_t offset = 0u;
    schway__movie_status result = SCHWAY__MOVIE_OK;
    while (offset < size) {
        size_t end = offset;
        while (end < size && text[end] != '\n') {
            end++;
        }
        size_t content_end = end;
        if (content_end > offset && text[content_end - 1u] == '\r') {
            content_end--;
        }
        text[content_end] = '\0';
        char *line = text + offset;

        if (state == HEADER) {
            if (!version_seen) {
                if (is_ignorable(line)) {
                    /* a leading blank or comment line */
                } else {
                    char *cursor = line;
                    char *name = field(&cursor);
                    char *version = field(&cursor);
                    char *extra = field(&cursor);
                    if (name == NULL || strcmp(name, "schway-movie") != 0) {
                        set_error(error, line_number,
                                  "movie version expected 'schway-movie 1' found '%s'", line);
                        result = SCHWAY__MOVIE_INVALID;
                        break;
                    }
                    if (version == NULL || strcmp(version, "1") != 0 || extra != NULL) {
                        set_error(error, line_number, "movie version expected 1 found '%s'",
                                  version == NULL ? "" : version);
                        result = SCHWAY__MOVIE_INVALID;
                        break;
                    }
                    version_seen = 1;
                }
            } else if (is_ignorable(line)) {
                /* a blank or comment line */
            } else if (is_keyword(line, "---")) {
                char *cursor = line;
                char *marker = field(&cursor);
                if (marker == NULL || strcmp(marker, "---") != 0 || field(&cursor) != NULL) {
                    set_error(error, line_number, "separator expected '---' found '%s'", line);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                if (seen != SEEN_ALL) {
                    set_error(error, line_number, "header expected every mandatory key found %s",
                              (seen & SEEN_CORE) == 0u     ? "no core key"
                              : (seen & SEEN_LIBRARY) == 0u ? "no library key"
                              : (seen & SEEN_PROFILE) == 0u ? "no profile key"
                              : (seen & SEEN_FRAMES) == 0u  ? "no frames key"
                              : (seen & SEEN_BIOS) == 0u    ? "no bios key"
                              : (seen & SEEN_CONTENT) == 0u ? "no content key"
                              : (seen & SEEN_DISC_COUNT) == 0u ? "no disc count key"
                              : (seen & SEEN_LAG_TOTAL) == 0u  ? "no lag total key"
                                                               : "no multitap key");
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                if (disc_lines != out->identity.disc_count) {
                    set_error(error, line_number, "disc member expected %lu found %lu",
                              (unsigned long)out->identity.disc_count, (unsigned long)disc_lines);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                state = BODY;
            } else if (!header_line(out, &seen, &disc_lines, line, line_number, error)) {
                result = SCHWAY__MOVIE_INVALID;
                break;
            }
        } else if (state == BODY) {
            const char *first = skip_spaces(line);
            if (*first == '\0' || *first == '#') {
                /* a blank or comment line */
            } else if (is_keyword(line, "lag")) {
                if (!body_lag(out, line, line_number, last_lag, error)) {
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                last_lag = out->lag_frames[out->lag_count - 1u];
                lag_started = 1;
            } else if (is_keyword(line, "hash")) {
                if (!body_trailer(out, line, line_number, error)) {
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                state = DONE;
            } else {
                if (lag_started) {
                    set_error(error, line_number, "body record expected before lag markers found '%s'",
                              line);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                schway__input_event event;
                int present = 0;
                const char *reason = NULL;
                if (!schway__inputs_parse_line(line, line_number, &event, &present, &reason)) {
                    set_error(error, line_number, "%s", reason != NULL ? reason : "invalid record");
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                }
                if (present == 0) {
                    /* handled above, but stay defensive */
                } else if (event.frame > out->frames) {
                    set_error(error, line_number, "record frame expected 1..%lu found %lu",
                              (unsigned long)out->frames, (unsigned long)event.frame);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                } else if (event.frame < last_frame) {
                    set_error(error, line_number, "record frame expected at least %lu found %lu",
                              (unsigned long)last_frame, (unsigned long)event.frame);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                } else if (event.kind == SCHWAY__INPUT_EVENT_INPUT && have_input &&
                           input_frame == event.frame &&
                           !schway__inputs_same(&input_snapshot, &event.input)) {
                    set_error(error, line_number,
                              "input record expected the same snapshot as an earlier frame %lu found a "
                              "different one",
                              (unsigned long)event.frame);
                    result = SCHWAY__MOVIE_INVALID;
                    break;
                } else {
                    last_frame = event.frame;
                    if (event.kind == SCHWAY__INPUT_EVENT_INPUT) {
                        input_snapshot = event.input;
                        input_frame = event.frame;
                        have_input = 1;
                    }
                    if (!push_event(out, &event, error, line_number)) {
                        result = error != NULL && strstr(error->message, "out of memory") != NULL
                                     ? SCHWAY__MOVIE_MEMORY
                                     : SCHWAY__MOVIE_INVALID;
                        break;
                    }
                }
            }
        } else { /* DONE */
            if (!is_ignorable(line)) {
                set_error(error, line_number, "end of file expected after the trailer found '%s'", line);
                result = SCHWAY__MOVIE_INVALID;
                break;
            }
        }

        if (end == size) {
            break;
        }
        offset = end + 1u;
        line_number++;
    }
    if (result == SCHWAY__MOVIE_OK) {
        if (!version_seen) {
            set_error(error, 1u, "movie version expected 'schway-movie 1' found an empty file");
            result = SCHWAY__MOVIE_INVALID;
        } else if (state == HEADER) {
            set_error(error, line_number, "separator expected '---' found end of file");
            result = SCHWAY__MOVIE_INVALID;
        } else if (state == BODY) {
            set_error(error, line_number, "hash trailer expected 'hash ...' found end of file");
            result = SCHWAY__MOVIE_INVALID;
        }
    }
    free(text);
    if (result != SCHWAY__MOVIE_OK) {
        schway__movie_release(out);
        return result;
    }
    set_error(error, 0u, "");
    error->message[0] = '\0';
    return SCHWAY__MOVIE_OK;
}

/* --- identity check ------------------------------------------------------------------------- */

static void describe_bios(int present, const uint8_t digest[32], char out[65])
{
    if (present != 0) {
        hex32(digest, out);
    } else {
        memcpy(out, "none", sizeof "none"); /* includes the NUL */
    }
}

schway__movie_status schway__movie_check(const schway__movie *movie,
                                         const schway__movie_identity *actual,
                                         uint32_t behaviour_revision, uint32_t state_format,
                                         schway__movie_error *error)
{
    if (movie == NULL || actual == NULL) {
        set_error(error, 0u, "invalid identity argument");
        return SCHWAY__MOVIE_INVALID;
    }
    if (movie->behaviour_revision != behaviour_revision) {
        set_error(error, 0u, "core behaviour expected %lu found %lu",
                  (unsigned long)movie->behaviour_revision, (unsigned long)behaviour_revision);
        return SCHWAY__MOVIE_INVALID;
    }
    if (movie->state_format != state_format) {
        set_error(error, 0u, "state format expected %lu found %lu", (unsigned long)movie->state_format,
                  (unsigned long)state_format);
        return SCHWAY__MOVIE_INVALID;
    }
    if (movie->identity.bios_present != actual->bios_present ||
        (movie->identity.bios_present != 0 &&
         memcmp(movie->identity.bios, actual->bios, 32u) != 0)) {
        char expected[65];
        char found[65];
        describe_bios(movie->identity.bios_present, movie->identity.bios, expected);
        describe_bios(actual->bios_present, actual->bios, found);
        set_error(error, 0u, "bios sha256 expected %s found %s", expected, found);
        return SCHWAY__MOVIE_INVALID;
    }
    if (movie->identity.content_present != actual->content_present ||
        (movie->identity.content_present != 0 &&
         memcmp(movie->identity.content, actual->content, 32u) != 0)) {
        char expected[65];
        char found[65];
        describe_bios(movie->identity.content_present, movie->identity.content, expected);
        describe_bios(actual->content_present, actual->content, found);
        set_error(error, 0u, "content sha256 expected %s found %s", expected, found);
        return SCHWAY__MOVIE_INVALID;
    }
    if (movie->identity.disc_count != actual->disc_count) {
        set_error(error, 0u, "disc count expected %lu found %lu",
                  (unsigned long)movie->identity.disc_count, (unsigned long)actual->disc_count);
        return SCHWAY__MOVIE_INVALID;
    }
    for (uint32_t i = 0u; i < movie->identity.disc_count; i++) {
        if (memcmp(movie->identity.disc[i], actual->disc[i], 32u) != 0) {
            char expected[65];
            char found[65];
            hex32(movie->identity.disc[i], expected);
            hex32(actual->disc[i], found);
            set_error(error, 0u, "disc %lu sha256 expected %s found %s", (unsigned long)i, expected,
                      found);
            return SCHWAY__MOVIE_INVALID;
        }
    }
    return SCHWAY__MOVIE_OK;
}

void schway__movie_set_stop(schway__movie *movie, const char *stop)
{
    if (movie == NULL) {
        return;
    }
    size_t length = 0u;
    if (stop != NULL) {
        while (stop[length] != '\0' && length + 1u < SCHWAY__MOVIE_STOP_MAX) {
            length++;
        }
        memcpy(movie->stop, stop, length);
    }
    movie->stop[length] = '\0';
}

void schway__movie_release(schway__movie *movie)
{
    if (movie == NULL) {
        return;
    }
    free(movie->events.events);
    free(movie->lag_frames);
    memset(movie, 0, sizeof *movie);
}

/* --- formatting ----------------------------------------------------------------------------- */

typedef struct buffer {
    char *data;
    size_t length;
    size_t capacity;
    int failed;
} buffer;

static void buffer_append(buffer *b, const char *text, size_t length)
{
    if (b->failed) {
        return;
    }
    if (length > SCHWAY__MOVIE_MAX_BYTES - b->length) {
        b->failed = 1;
        return;
    }
    size_t need = b->length + length + 1u;
    if (need > b->capacity) {
        size_t next = b->capacity == 0u ? 4096u : b->capacity;
        while (next < need) {
            if (next > SIZE_MAX / 2u) {
                next = need;
                break;
            }
            next *= 2u;
        }
        char *grown = (char *)realloc(b->data, next);
        if (grown == NULL) {
            b->failed = 1;
            return;
        }
        b->data = grown;
        b->capacity = next;
    }
    memcpy(b->data + b->length, text, length);
    b->length += length;
    b->data[b->length] = '\0';
}

static void buffer_printf(buffer *b, const char *format, ...)
{
    char temp[256];
    va_list args;
    va_start(args, format);
    int n = vsnprintf(temp, sizeof temp, format, args);
    va_end(args);
    if (n < 0 || (size_t)n >= sizeof temp) {
        b->failed = 1;
        return;
    }
    buffer_append(b, temp, (size_t)n);
}

char *schway__movie_format(const schway__movie *movie, size_t *size)
{
    if (movie == NULL || size == NULL) {
        return NULL;
    }
    const char *board = board_name(movie->profile.board);
    const char *region = region_name(movie->profile.region);
    if (board == NULL || region == NULL) {
        return NULL;
    }
    buffer b = {NULL, 0u, 0u, 0};
    char digest[65];
    buffer_printf(&b, "schway-movie 1\n");
    buffer_printf(&b, "core behaviour=%lu state-format=%lu\n",
                  (unsigned long)movie->behaviour_revision, (unsigned long)movie->state_format);
    buffer_printf(&b, "library %lu.%lu.%lu\n", (unsigned long)movie->library_major,
                  (unsigned long)movie->library_minor, (unsigned long)movie->library_patch);
    buffer_printf(&b, "profile board=%s region=%s flags=%lx disc-flags=%lx\n", board, region,
                  (unsigned long)movie->profile.flags, (unsigned long)movie->profile.disc_flags);
    buffer_printf(&b, "frames %lu stop=%s\n", (unsigned long)movie->frames, movie->stop);
    if (movie->identity.bios_present != 0) {
        hex32(movie->identity.bios, digest);
        buffer_printf(&b, "bios sha256=%s\n", digest);
    } else {
        buffer_printf(&b, "bios sha256=none\n");
    }
    if (movie->identity.content_present != 0) {
        hex32(movie->identity.content, digest);
        buffer_printf(&b, "content sha256=%s\n", digest);
    } else {
        buffer_printf(&b, "content sha256=none\n");
    }
    buffer_printf(&b, "disc count=%lu\n", (unsigned long)movie->identity.disc_count);
    for (uint32_t i = 0u; i < movie->identity.disc_count; i++) {
        hex32(movie->identity.disc[i], digest);
        buffer_printf(&b, "disc %lu sha256=%s\n", (unsigned long)i, digest);
    }
    buffer_printf(&b, "lag total=%lu\n", (unsigned long)movie->lag_total);
    buffer_printf(&b, "multitap port1=%lu port2=%lu\n", (unsigned long)movie->profile.multitap[0],
                  (unsigned long)movie->profile.multitap[1]);
    buffer_printf(&b, "---\n");
    for (size_t i = 0u; i < movie->events.count; i++) {
        char line[128];
        size_t length = schway__inputs_format_line(line, sizeof line, &movie->events.events[i]);
        if (length == 0u) {
            b.failed = 1;
            break;
        }
        buffer_append(&b, line, length);
        buffer_append(&b, "\n", 1u);
    }
    for (size_t i = 0u; !b.failed && i < movie->lag_count; i++) {
        buffer_printf(&b, "lag %lu\n", (unsigned long)movie->lag_frames[i]);
    }
    if (movie->has_state_hash != 0) {
        buffer_printf(&b, "hash frame=%s audio=%s state=%s\n", movie->hash_frame, movie->hash_audio,
                      movie->hash_state);
    } else {
        buffer_printf(&b, "hash frame=%s audio=%s\n", movie->hash_frame, movie->hash_audio);
    }
    if (b.failed) {
        free(b.data);
        return NULL;
    }
    *size = b.length;
    return b.data;
}

/* Emulated time is derived from the core's own frame-rate rational, never a nominal broadcast
   rate: us = frame_index * fps_den * 1000000 / fps_num, truncated once before the split. */
size_t schway__movie_time(char out[13], uint64_t frame_index, uint32_t fps_num, uint32_t fps_den)
{
    if (out == NULL || fps_num == 0u || fps_den == 0u) {
        return 0u;
    }
    uint64_t microseconds = frame_index * (uint64_t)fps_den * 1000000u / (uint64_t)fps_num;
    uint64_t milliseconds = microseconds / 1000u;
    uint64_t hours = milliseconds / 3600000u;
    uint64_t minutes = (milliseconds / 60000u) % 60u;
    uint64_t seconds = (milliseconds / 1000u) % 60u;
    uint64_t millis = milliseconds % 1000u;
    int n = snprintf(out, 13u, "%02llu:%02llu:%02llu.%03llu", (unsigned long long)hours,
                     (unsigned long long)minutes, (unsigned long long)seconds,
                     (unsigned long long)millis);
    if (n < 0 || n >= 13) {
        return 0u;
    }
    return (size_t)n;
}

/* The documented glyph order, mapped to the active-high bits the input parser accepts. Source:
   docs/runner.md, "Input scripts". The list ends with the DualShock analog-button marker. */
static const struct {
    char glyph;
    uint16_t bit;
} MOVIE_GLYPHS[] = {
    {'U', 1u << 4},  {'D', 1u << 6},  {'L', 1u << 7},  {'R', 1u << 5},
    {'S', 1u << 3},  {'s', 1u << 0},  {'T', 1u << 12}, {'O', 1u << 13},
    {'X', 1u << 14}, {'Q', 1u << 15}, {'1', 1u << 10}, {'2', 1u << 11},
    {'3', 1u << 8},  {'4', 1u << 9},  {'<', 1u << 1},  {'>', 1u << 2},
};

static size_t movie_format_port(char *out, size_t capacity, const schway_input *snapshot,
                                uint32_t index)
{
    if (capacity == 0u) {
        return 0u;
    }
    if (snapshot->device[index] == SCHWAY_INPUT_DEVICE_NONE) {
        int n = snprintf(out, capacity, ".");
        return n < 0 || (size_t)n >= capacity ? 0u : (size_t)n;
    }
    const char *device =
        snapshot->device[index] == SCHWAY_INPUT_DEVICE_DUALSHOCK ? "dualshock" : "digital";
    int n = snprintf(out, capacity, "%s:", device);
    if (n < 0 || (size_t)n >= capacity) {
        return 0u;
    }
    size_t used = (size_t)n;
    size_t glyphs = 0u;
    for (size_t i = 0u; i < sizeof MOVIE_GLYPHS / sizeof MOVIE_GLYPHS[0]; i++) {
        if ((snapshot->buttons[index] & MOVIE_GLYPHS[i].bit) != 0u) {
            if (used + 1u >= capacity) {
                return 0u;
            }
            out[used++] = MOVIE_GLYPHS[i].glyph;
            glyphs++;
        }
    }
    if (snapshot->analog_button[index] != 0u) {
        if (used + 1u >= capacity) {
            return 0u;
        }
        out[used++] = 'M';
        glyphs++;
    }
    if (glyphs == 0u) {
        if (used + 1u >= capacity) {
            return 0u;
        }
        out[used++] = '.';
    }
    if (used + 1u >= capacity) {
        return 0u;
    }
    out[used++] = ':';
    /* The struct stores right X, right Y, left X, left Y; the script order is lx,ly,rx,ry. */
    n = snprintf(out + used, capacity - used, "%u,%u,%u,%u", (unsigned)snapshot->axes[index][2],
                 (unsigned)snapshot->axes[index][3], (unsigned)snapshot->axes[index][0],
                 (unsigned)snapshot->axes[index][1]);
    if (n < 0 || (size_t)n >= capacity - used) {
        return 0u;
    }
    return used + (size_t)n;
}

size_t schway__movie_input_line(char *out, size_t capacity, const schway_input *snapshot)
{
    if (out == NULL || snapshot == NULL || capacity == 0u) {
        return 0u;
    }
    int n = snprintf(out, capacity, "p1=");
    if (n < 0 || (size_t)n >= capacity) {
        return 0u;
    }
    size_t used = (size_t)n;
    size_t length = movie_format_port(out + used, capacity - used, snapshot, 0u);
    if (length == 0u) {
        return 0u;
    }
    used += length;
    n = snprintf(out + used, capacity - used, " p2=");
    if (n < 0 || (size_t)n >= capacity - used) {
        return 0u;
    }
    used += (size_t)n;
    length = movie_format_port(out + used, capacity - used, snapshot, 1u);
    if (length == 0u) {
        return 0u;
    }
    return used + length;
}
