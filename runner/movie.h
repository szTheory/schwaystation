/* The version-1 movie text format: a pure module that formats, parses and identity-checks the
   published file contract. It takes no core instance and no disc image; every value it reads or
   writes is plain data supplied by the caller. docs/runner.md publishes the format. */
#ifndef SCHWAYSTATION_RUNNER_MOVIE_H
#define SCHWAYSTATION_RUNNER_MOVIE_H

#include <stddef.h>
#include <stdint.h>

#include "inputs.h"

/* The reader's cap, matching the input script loader. */
#define SCHWAY__MOVIE_MAX_BYTES (64u * 1024u * 1024u)
/* The disc playlist limit. */
#define SCHWAY__MOVIE_MAX_DISCS 32u
#define SCHWAY__MOVIE_DIGEST_BYTES 32u
#define SCHWAY__MOVIE_HEX_BYTES 65u
#define SCHWAY__MOVIE_STOP_MAX 16u
#define SCHWAY__MOVIE_ERROR_MAX 192u

/* Everything that can change the frame stream, as the run actually saw it. */
typedef struct schway__movie_identity {
    int bios_present;
    uint8_t bios[SCHWAY__MOVIE_DIGEST_BYTES];
    int content_present; /* a standalone --exe was loaded */
    uint8_t content[SCHWAY__MOVIE_DIGEST_BYTES];
    uint32_t disc_count;
    uint8_t disc[SCHWAY__MOVIE_MAX_DISCS][SCHWAY__MOVIE_DIGEST_BYTES];
} schway__movie_identity;

/* The resolved profile after auto-region and fast boot, not the CLI defaults. */
typedef struct schway__movie_profile {
    uint32_t board; /* SCHWAY_BOARD_*; 4 is the PU18 default */
    uint32_t region;
    uint32_t flags;
    uint32_t disc_flags;
    uint32_t multitap[2];
} schway__movie_profile;

typedef struct schway__movie_error {
    uint32_t line; /* 0 for a whole-file identity mismatch */
    char message[SCHWAY__MOVIE_ERROR_MAX];
} schway__movie_error;

typedef struct schway__movie {
    uint32_t behaviour_revision;
    uint32_t state_format;
    uint32_t library_major;
    uint32_t library_minor;
    uint32_t library_patch;
    schway__movie_profile profile;
    uint32_t frames;
    char stop[SCHWAY__MOVIE_STOP_MAX];
    schway__movie_identity identity;
    uint32_t lag_total;
    uint32_t *lag_frames; /* strictly increasing, each in 1..frames */
    size_t lag_count;
    size_t lag_capacity; /* internal growth bookkeeping */
    schway__input_movie events; /* reusable by schway__inputs_apply_frame */
    size_t events_capacity;     /* internal growth bookkeeping */
    char hash_frame[SCHWAY__MOVIE_HEX_BYTES];
    char hash_audio[SCHWAY__MOVIE_HEX_BYTES];
    char hash_state[SCHWAY__MOVIE_HEX_BYTES];
    int has_state_hash; /* 0 for a disc movie */
} schway__movie;

typedef enum schway__movie_status {
    SCHWAY__MOVIE_OK,
    SCHWAY__MOVIE_IO,
    SCHWAY__MOVIE_INVALID,
    SCHWAY__MOVIE_MEMORY
} schway__movie_status;

/* Reads and strictly validates a movie file. On failure fills line and message; the caller maps
   INVALID to exit status 9 and IO or MEMORY to 1. */
schway__movie_status schway__movie_load(const char *path, schway__movie *out,
                                        schway__movie_error *error);
/* Compares the movie's behaviour revision, state format, BIOS identity, standalone executable
   digest and disc identities with the actual run. A mismatch fills line (0) and a message naming
   expected against found. */
schway__movie_status schway__movie_check(const schway__movie *movie,
                                         const schway__movie_identity *actual,
                                         uint32_t behaviour_revision, uint32_t state_format,
                                         schway__movie_error *error);
/* Copies a stop token into the movie's fixed field, truncating to it and always terminating. The
   token is informational: the strict reader accepts any value the frame count permits. */
void schway__movie_set_stop(schway__movie *movie, const char *stop);
/* Frees the body events and the lag array exactly once and leaves the struct zeroed. */
void schway__movie_release(schway__movie *movie);
/* Formats the whole file as an allocated byte buffer plus its length, or NULL on overflow. The
   caller frees the buffer. */
char *schway__movie_format(const schway__movie *movie, size_t *size);

/* Formats emulated time for a zero-based frame index as HH:MM:SS.mmm into out, using the core's
   own frame-rate rational. Integer-only: the microseconds truncate once before the split. Returns
   the length, or 0 when fps_num is zero or the value overflows the fixed width. */
size_t schway__movie_time(char out[13], uint64_t frame_index, uint32_t fps_num, uint32_t fps_den);
/* Formats "p1=<port> p2=<port>" in the input-script shape (glyph order, axes reordered) into a
   caller-supplied buffer of capacity bytes. Returns the length without the NUL, or 0 when capacity
   is too small. The capacity is a parameter, so the parameter is declared as a pointer: an array
   bound here would tell the compiler the callee writes that many bytes whatever the caller passes. */
size_t schway__movie_input_line(char *out, size_t capacity, const schway_input *snapshot);

#endif /* SCHWAYSTATION_RUNNER_MOVIE_H */
