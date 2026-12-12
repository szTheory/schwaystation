#ifndef SCHWAYSTATION_STATE_DIAGNOSTIC_H
#define SCHWAYSTATION_STATE_DIAGNOSTIC_H

#include <stddef.h>
#include <stdint.h>

#include "schwaystation.h"

struct schway__state_diagnostic {
    const char *detail;
    uint32_t has_frame_bounds;
    uint64_t ticks;
    uint64_t frame_end;
    uint64_t frame_max;
};

/* Loads a state like schway_load_state and returns the first rejected field
   name or failed validation expression; frame-bound failures also include
   the compared values. */
schway_status schway__state_load_diagnostic(schway *inst, const void *buf, size_t size,
                                            struct schway__state_diagnostic *diagnostic,
                                            uint32_t flags);

#endif /* SCHWAYSTATION_STATE_DIAGNOSTIC_H */
