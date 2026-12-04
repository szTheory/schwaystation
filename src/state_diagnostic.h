#ifndef SCHWAYSTATION_STATE_DIAGNOSTIC_H
#define SCHWAYSTATION_STATE_DIAGNOSTIC_H

#include <stddef.h>

#include "schwaystation.h"

/* Loads a state like schway_load_state and returns the first rejected field
   name or failed validation expression. */
schway_status schway__state_load_diagnostic(schway *inst, const void *buf, size_t size,
                                            const char **detail);

#endif /* SCHWAYSTATION_STATE_DIAGNOSTIC_H */
