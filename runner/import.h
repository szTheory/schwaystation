/* Importing a foreign movie file as an ordinary input schedule. The importers are pure
   translation: they read one file and emit the same schway__input_movie the input-script loader
   fills, so the frame loop, lag accounting and recording are shared. They take no core instance, no
   disc image, no clock and no file handle beyond the one input file. The PJM layout is cited from
   TASVideos, "EmulatorResources/PSXjin/PJM"; the BK2 container and Input Log grammar from TASVideos,
   "BizHawk/BK2Format". docs/runner.md publishes the options. */
#ifndef SCHWAYSTATION_RUNNER_IMPORT_H
#define SCHWAYSTATION_RUNNER_IMPORT_H

#include <stddef.h>
#include <stdint.h>

#include "inputs.h"

/* The reader's cap, matching the input script and movie loaders. */
#define SCHWAY__IMPORT_MAX_ARCHIVE_BYTES (64u * 1024u * 1024u)
#define SCHWAY__IMPORT_MAX_FRAMES 1000000u
#define SCHWAY__IMPORT_ERROR_MAX 192u

typedef struct schway__import_error {
    uint32_t line; /* 0 for a whole-file refusal; else the source record number */
    char message[SCHWAY__IMPORT_ERROR_MAX];
} schway__import_error;

typedef enum schway__import_status {
    SCHWAY__IMPORT_OK,
    SCHWAY__IMPORT_IO,
    SCHWAY__IMPORT_INVALID,
    SCHWAY__IMPORT_MEMORY
} schway__import_status;

/* Reads and validates a PSXjin PJM movie and converts its one-record-per-frame schedule into our
   delta input schedule: source record i is the input for our frame i+1. On failure fills line and
   message; the caller maps INVALID to exit status 9 and IO or MEMORY to 1. */
schway__import_status schway__import_pjm(const char *path, schway__input_movie *out,
                                         schway__import_error *error);

/* Reads and validates a BizHawk BK2 movie (a zip of UTF-8 text entries) and converts its one-record-
   per-frame Input Log into our delta input schedule: source record i is the input for our frame
   i+1. The whole archive is bounded and decoded in memory; nothing is extracted to disk. On failure
   fills line and message; the caller maps INVALID to exit status 9 and IO or MEMORY to 1. */
schway__import_status schway__import_bk2(const char *path, schway__input_movie *out,
                                         schway__import_error *error);

#endif /* SCHWAYSTATION_RUNNER_IMPORT_H */
