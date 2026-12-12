/* API v12 freezes the append-only behaviour status and the state options
   entry points added after the released v11 header. */
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "schwaystation.h"

#include "../check.h"

_Static_assert(SCHWAY_API_VERSION == 12, "API v12 current version");
_Static_assert(SCHWAY_STATUS_ERR_STATE_BEHAVIOUR == 15u, "API v12 behaviour status");

int main(void)
{
    CHECK_EQ_U64(SCHWAY_API_VERSION, 12u);
    CHECK_EQ_U64(SCHWAY_STATUS_ERR_STATE_BEHAVIOUR, 15u);

    const char *behaviour = schway_status_string(SCHWAY_STATUS_ERR_STATE_BEHAVIOUR);
    const char *unknown = schway_status_string((schway_status)0xFFFFu);
    CHECK(behaviour != NULL);
    CHECK(unknown != NULL);
    CHECK(behaviour != unknown);

    CHECK_DONE();
}
