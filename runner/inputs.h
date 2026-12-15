#ifndef SCHWAYSTATION_RUNNER_INPUTS_H
#define SCHWAYSTATION_RUNNER_INPUTS_H

#include <stddef.h>
#include <stdint.h>

#include "schwaystation.h"

#define SCHWAY__INPUTS_MAX_FRAME 1000000u

typedef struct schway_disc_image schway_disc_image;

typedef enum schway__input_event_kind {
    SCHWAY__INPUT_EVENT_INPUT,
    SCHWAY__INPUT_EVENT_LID,
    SCHWAY__INPUT_EVENT_DISC
} schway__input_event_kind;

typedef struct schway__input_event {
    uint32_t frame;
    uint32_t line;
    uint32_t kind;
    uint32_t value;
    schway_input input;
} schway__input_event;

typedef struct schway__input_movie {
    schway__input_event *events;
    size_t count;
} schway__input_movie;

typedef enum schway__inputs_status {
    SCHWAY__INPUTS_OK,
    SCHWAY__INPUTS_IO,
    SCHWAY__INPUTS_INVALID,
    SCHWAY__INPUTS_MEMORY
} schway__inputs_status;

typedef struct schway__inputs_error {
    uint32_t line;
    const char *reason;
} schway__inputs_error;

schway__inputs_status schway__inputs_load(const char *path, schway__input_movie *movie,
                                          schway__inputs_error *error);
/* The shared record grammar: both the input script and the movie body call this one parser, so the
   two readers cannot drift. text is mutated in place; number is the line for diagnostics. */
int schway__inputs_parse_line(char *text, uint32_t number, schway__input_event *event, int *present,
                              const char **reason);
/* True when two snapshots would produce the same applied input, ignoring the fields the runner
   overlays every frame (multitap, controllers, guns). */
int schway__inputs_same(const schway_input *a, const schway_input *b);
/* The exact inverse of schway__inputs_parse_line: writes the record for event into out (capacity
   bytes) with a terminating NUL. Returns the length without the NUL, or 0 when capacity is too small
   to hold it, so a caller can grow and retry. */
size_t schway__inputs_format_line(char *out, size_t capacity, const schway__input_event *event);
schway__inputs_status schway__inputs_validate_disc_controls(const schway__input_movie *movie,
                                                              uint32_t disc_count,
                                                              schway__inputs_error *error);
schway_status schway__inputs_apply_frame(schway *inst, const schway__input_movie *movie,
                                         size_t *cursor, schway_input *snapshot, uint32_t frame,
                                         const schway_disc_image *disc_image);
void schway__inputs_release(schway__input_movie *movie);

#endif /* SCHWAYSTATION_RUNNER_INPUTS_H */
