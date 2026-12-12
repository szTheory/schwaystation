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
_Static_assert(offsetof(schway_state_options, size) == 0u, "API v12 options.size");
_Static_assert(offsetof(schway_state_options, flags) == 4u, "API v12 options.flags");
_Static_assert(offsetof(schway_state_options, reserved0) == 8u, "API v12 options.reserved0");
_Static_assert(offsetof(schway_state_options, reserved1) == 12u, "API v12 options.reserved1");
_Static_assert(sizeof(schway_state_options) == 16u, "API v12 options size");
_Static_assert(SCHWAY_STATE_INCLUDE_CARDS == 1u, "API v12 include cards flag");
_Static_assert(SCHWAY_STATE_LOAD_IGNORE_DISC == 2u, "API v12 ignore disc flag");

static size_t (*const state_size_with_fn)(const schway *, const schway_state_options *) =
    schway_state_size_with;
static schway_status (*const save_state_with_fn)(const schway *, const schway_state_options *,
                                                 void *, size_t) = schway_save_state_with;
static schway_status (*const load_state_with_fn)(schway *, const schway_state_options *,
                                                 const void *, size_t) = schway_load_state_with;
static schway_status (*const state_visit_with_fn)(const schway *, const schway_state_options *,
                                                  schway_state_visitor, void *) =
    schway_state_visit_with;

static void *test_alloc(void *user, size_t size)
{
    (void)user;
    return malloc(size);
}

static void test_free(void *user, void *ptr, size_t size)
{
    (void)user;
    (void)size;
    free(ptr);
}

static uint32_t visit_count;
static const char *visit_first_name;

static void counting_visitor(void *user, const char *name, const void *data,
                             uint32_t count, uint32_t width)
{
    (void)user;
    (void)data;
    (void)count;
    (void)width;
    if (visit_count == 0u) {
        visit_first_name = name;
    }
    visit_count++;
}

static schway_state_options options_with(uint32_t size, uint32_t flags)
{
    schway_state_options options;
    memset(&options, 0, sizeof options);
    options.size = size;
    options.flags = flags;
    return options;
}

int main(void)
{
    CHECK_EQ_U64(SCHWAY_API_VERSION, 12u);
    CHECK_EQ_U64(SCHWAY_STATUS_ERR_STATE_BEHAVIOUR, 15u);
    (void)state_size_with_fn;
    (void)save_state_with_fn;
    (void)load_state_with_fn;
    (void)state_visit_with_fn;

    const char *behaviour = schway_status_string(SCHWAY_STATUS_ERR_STATE_BEHAVIOUR);
    const char *unknown = schway_status_string((schway_status)0xFFFFu);
    CHECK(behaviour != NULL);
    CHECK(unknown != NULL);
    CHECK(behaviour != unknown);

    schway_config config;
    memset(&config, 0, sizeof config);
    config.size = (uint32_t)sizeof config;
    config.allocator.alloc = test_alloc;
    config.allocator.free = test_free;

    schway *inst = NULL;
    CHECK_EQ_U64(schway_create(&config, &inst), SCHWAY_STATUS_OK);
    if (inst == NULL) CHECK_DONE();

    /* Save, load and visit treat NULL as default flags; size returns 0 because
       its size_t result cannot carry a status. */
    CHECK_EQ_U64(schway_state_size_with(inst, NULL), 0u);

    /* A short size tag is refused before any flag or reserved word is read. */
    schway_state_options short_options = options_with(8u, 0u);
    size_t state_size = schway_state_size(inst);
    uint8_t *before = (uint8_t *)malloc(state_size);
    uint8_t *after = (uint8_t *)malloc(state_size);
    CHECK(before != NULL && after != NULL);
    if (before == NULL || after == NULL) {
        free(before);
        free(after);
        schway_destroy(inst);
        CHECK_DONE();
    }
    CHECK_EQ_U64(schway_state_size_with(inst, &short_options), 0u);
    CHECK_EQ_U64(schway_save_state_with(inst, &short_options, before, state_size),
                 SCHWAY_STATUS_ERR_STRUCT_SIZE);
    CHECK_EQ_U64(schway_load_state_with(inst, &short_options, before, state_size),
                 SCHWAY_STATUS_ERR_STRUCT_SIZE);
    CHECK_EQ_U64(schway_state_visit_with(inst, &short_options, counting_visitor, NULL),
                 SCHWAY_STATUS_ERR_STRUCT_SIZE);

    /* A nonzero reserved word is an argument, not a size, error. */
    schway_state_options bad_reserved = options_with(16u, 0u);
    bad_reserved.reserved0 = 1u;
    CHECK_EQ_U64(schway_state_size_with(inst, &bad_reserved), 0u);
    CHECK_EQ_U64(schway_save_state_with(inst, &bad_reserved, before, state_size),
                 SCHWAY_STATUS_ERR_ARGUMENT);
    bad_reserved = options_with(16u, 0u);
    bad_reserved.reserved1 = 1u;
    CHECK_EQ_U64(schway_save_state_with(inst, &bad_reserved, before, state_size),
                 SCHWAY_STATUS_ERR_ARGUMENT);

    /* An unknown flag, or a flag the call does not accept, is refused. */
    schway_state_options unknown_flag = options_with(16u, 4u);
    CHECK_EQ_U64(schway_state_size_with(inst, &unknown_flag), 0u);
    CHECK_EQ_U64(schway_save_state_with(inst, &unknown_flag, before, state_size),
                 SCHWAY_STATUS_ERR_ARGUMENT);
    CHECK_EQ_U64(schway_state_visit_with(inst, &unknown_flag, counting_visitor, NULL),
                 SCHWAY_STATUS_ERR_ARGUMENT);

    /* The disc override belongs to load alone. */
    schway_state_options ignore_disc = options_with(16u, SCHWAY_STATE_LOAD_IGNORE_DISC);
    CHECK_EQ_U64(schway_state_size_with(inst, &ignore_disc), 0u);
    CHECK_EQ_U64(schway_save_state_with(inst, &ignore_disc, before, state_size),
                 SCHWAY_STATUS_ERR_ARGUMENT);
    CHECK_EQ_U64(schway_state_visit_with(inst, &ignore_disc, counting_visitor, NULL),
                 SCHWAY_STATUS_ERR_ARGUMENT);

    /* A visitor is still required when options are valid. */
    schway_state_options defaults = options_with(16u, 0u);
    CHECK_EQ_U64(schway_state_visit_with(inst, &defaults, NULL, NULL),
                 SCHWAY_STATUS_ERR_ARGUMENT);

    /* Default options round-trip and match the released API byte for byte. */
    CHECK_EQ_U64(schway_state_size_with(inst, &defaults), state_size);
    CHECK_EQ_U64(schway_save_state_with(inst, &defaults, before, state_size), SCHWAY_STATUS_OK);
    CHECK_EQ_U64(schway_save_state(inst, after, state_size), SCHWAY_STATUS_OK);
    CHECK(memcmp(before, after, state_size) == 0);
    CHECK_EQ_U64(schway_load_state_with(inst, &defaults, before, state_size), SCHWAY_STATUS_OK);

    /* INCLUDE_CARDS selects the larger cards format and round-trips. */
    schway_state_options cards = options_with(16u, SCHWAY_STATE_INCLUDE_CARDS);
    size_t cards_size = schway_state_size_with(inst, &cards);
    CHECK_EQ_U64(cards_size, state_size + 262152u);
    uint8_t *cards_before = (uint8_t *)malloc(cards_size);
    uint8_t *cards_after = (uint8_t *)malloc(cards_size);
    CHECK(cards_before != NULL && cards_after != NULL);
    if (cards_before != NULL && cards_after != NULL) {
        CHECK_EQ_U64(schway_save_state_with(inst, &cards, cards_before, cards_size),
                     SCHWAY_STATUS_OK);
        CHECK_EQ_U64(schway_save_state_with(inst, &cards, cards_after, cards_size),
                     SCHWAY_STATUS_OK);
        CHECK(memcmp(cards_before, cards_after, cards_size) == 0);
        CHECK_EQ_U64(schway_load_state_with(inst, &cards, cards_before, cards_size),
                     SCHWAY_STATUS_OK);
    }
    free(cards_before);
    free(cards_after);

    /* NULL options are default flags and reproduce the released calls. */
    CHECK_EQ_U64(schway_save_state_with(inst, NULL, before, state_size), SCHWAY_STATUS_OK);
    CHECK_EQ_U64(schway_save_state_with(inst, NULL, after, state_size), SCHWAY_STATUS_OK);
    CHECK(memcmp(before, after, state_size) == 0);
    CHECK_EQ_U64(schway_load_state_with(inst, NULL, before, state_size), SCHWAY_STATUS_OK);

    visit_count = 0u;
    visit_first_name = NULL;
    CHECK_EQ_U64(schway_state_visit(inst, counting_visitor, NULL), SCHWAY_STATUS_OK);
    uint32_t plain_count = visit_count;
    const char *plain_first = visit_first_name;
    visit_count = 0u;
    visit_first_name = NULL;
    CHECK_EQ_U64(schway_state_visit_with(inst, NULL, counting_visitor, NULL), SCHWAY_STATUS_OK);
    CHECK_EQ_U64(visit_count, plain_count);
    CHECK(visit_first_name == plain_first);
    visit_count = 0u;
    visit_first_name = NULL;
    CHECK_EQ_U64(schway_state_visit_with(inst, &defaults, counting_visitor, NULL),
                 SCHWAY_STATUS_OK);
    CHECK_EQ_U64(visit_count, plain_count);

    free(before);
    free(after);
    schway_destroy(inst);
    CHECK_DONE();
}
