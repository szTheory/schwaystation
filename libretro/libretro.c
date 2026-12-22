/* The libretro adapter: the 25 entry points of libretro.h, written as a thin
 * client of schwaystation.h. "Lnnn" is a line of the vendored libretro.h
 * (libretro-common, pinned in PROVENANCE.md).
 *
 * Fullpath PS-EXEs are copied through the bounded reader into the core; the
 * emulator core never opens a file. With no selected content,
 * retro_load_game(NULL) keeps the built-in test-card path unless the frontend
 * explicitly selects a BIOS relative to its system directory. Audio is the
 * core's own silent pairs, exactly as many per frame as its clock gives, so
 * a frontend that paces on audio runs at the core's rate. The adapter converts
 * a few derived values to double for the frontend — av_info, the timing
 * contract line and the throttle log — and the core itself is integer only. */
#include <limits.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "libretro.h"
#include "schwaystation.h"
#include "cards.h"
#include "disc_image.h"
#include "../host/cheats.h"
#include "../host/disc_probe.h"
#include "../runner/sha256.h"
#include "../runner/region.h"
#include "xrgb8888.h"
#include "../src/state_diagnostic.h"
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
#include "../src/internal.h"
#endif

#ifndef SCHWAYSTATION_CHD
#define SCHWAYSTATION_CHD 0
#endif

/* The largest display the GPU scans out: 640 dots by 480 lines NTSC or 576
   PAL, interlaced (.planning/preparation/HOSTS-AND-INTEGRATION.md section 1,
   AV fields). */
#define LR_MAX_W 640u
#define LR_MAX_H_NTSC 480u
#define LR_MAX_H_PAL 576u
#define LR_EXE_HEADER 0x800u
#define LR_EXE_MAX_BYTES (LR_EXE_HEADER + 2u * 1024u * 1024u)
#define LR_CARD_PATH_CAP 4096u
#define LR_CARD_ENDPOINT_COUNT 8u
#define LR_DISC_PATH_CAP 4096u
#define LR_DISC_LIMIT SCHWAY_DISC_IMAGE_PLAYLIST_LIMIT
#define LR_MEMORY_DESCRIPTOR_COUNT 6u
#define LR_PLAYER_LIMIT 8u
#define LR_BIOS_KEY "schwaystation_bios"
#define LR_BOOT_KEY "schwaystation_boot"
#define LR_ANALOG_MODE_KEY "schwaystation_analog_mode"
#define LR_ANALOG_TOGGLE_KEY "schwaystation_analog_toggle"
#define LR_MULTITAP_PORT1_KEY "schwaystation_multitap_port1"
#define LR_MULTITAP_PORT2_KEY "schwaystation_multitap_port2"
#define LR_DEVICE_FLIGHT RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_ANALOG, 1)
#define LR_DEVICE_NEGCON RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_ANALOG, 2)
#define LR_DEVICE_JOGCON RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_ANALOG, 3)
#define LR_DEVICE_JUSTIFIER RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_LIGHTGUN, 2)
#define LR_GUN_SOURCE_UNKNOWN 0u
#define LR_GUN_SOURCE_LIGHTGUN 1u
#define LR_GUN_SOURCE_POINTER 2u
#define LR_GUN_SOURCE_UNSUPPORTED 3u
#define LR_ANALOG_TOGGLE_FRAMES 60u
/* Advisory only: RetroArch logs the level and does not enforce it. The value
   says this core asks for a mid-range host budget (L837). */
#define LR_PERFORMANCE_LEVEL 8u
#define LR_STATE_HEADER_SIZE 32u
#define LR_STATE_VERSION 1u
#define LR_STATE_CHECKSUM_OFFSET 20u
#define LR_DISC_IDENTITY_SECTORS 16u
#define LR_DISC_USER_DATA_BYTES 2048u
#define LR_ANALOG_TOGGLE_BUTTONS                                                            \
    ((1u << RETRO_DEVICE_ID_JOYPAD_SELECT) | (1u << RETRO_DEVICE_ID_JOYPAD_START) |        \
     (1u << RETRO_DEVICE_ID_JOYPAD_L) | (1u << RETRO_DEVICE_ID_JOYPAD_L2) |               \
     (1u << RETRO_DEVICE_ID_JOYPAD_R) | (1u << RETRO_DEVICE_ID_JOYPAD_R2))

/* All adapter state. A frontend may keep the module loaded between sessions,
   so retro_deinit returns every one of these to its initial value (L8866). */
static retro_environment_t env_cb;
static retro_video_refresh_t video_cb;
static retro_audio_sample_t audio_cb;
static retro_audio_sample_batch_t audio_batch_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;
static schway *inst;
static schway__host_cheats lr_cheats;
static schway_info info;
static uint32_t *pixels;
static int16_t *samples;
static unsigned geometry_width, geometry_height;
static char lr_card_paths[LR_CARD_ENDPOINT_COUNT][LR_CARD_PATH_CAP];
static uint64_t lr_card_saved_generations[LR_CARD_ENDPOINT_COUNT];
static schway_disc_image *lr_discs[LR_DISC_LIMIT];
static unsigned lr_disc_count;
static unsigned lr_disc_index = LR_DISC_LIMIT;
static unsigned lr_disc_initial_index;
static char lr_disc_initial_path[LR_DISC_PATH_CAP];
static int lr_disc_initial_valid;
static int lr_disc_ejected;
static struct retro_memory_descriptor lr_memory_descriptors[LR_MEMORY_DESCRIPTOR_COUNT];
static struct retro_memory_map lr_memory_map;
static int lr_memory_map_registered;
static struct retro_rumble_interface lr_rumble;
static unsigned lr_controller_devices[LR_PLAYER_LIMIT] = {
    RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG,
    RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG, RETRO_DEVICE_ANALOG,
};
static uint8_t lr_analog_mode = 1u;
static uint8_t lr_analog_toggle_enabled = 1u;
static uint8_t lr_mode_pulse_pending[LR_PLAYER_LIMIT];
static uint8_t lr_toggle_latched[LR_PLAYER_LIMIT];
static uint8_t lr_toggle_frames[LR_PLAYER_LIMIT];
static uint8_t lr_multitap_enabled[2];
static uint8_t lr_lightgun_support_state;
static unsigned lr_active_player_count = 2u;
enum {
    LR_DIAGNOSTIC_EXECUTION_ERROR = 1u,
    LR_DIAGNOSTIC_EXECUTION_STOP = 2u,
    LR_DIAGNOSTIC_VIDEO_RETRIEVE = 3u,
    LR_DIAGNOSTIC_VIDEO_VALIDATE = 4u,
    LR_DIAGNOSTIC_VIDEO_CONVERT = 5u,
    LR_DIAGNOSTIC_DISPLAY_DISABLED = 6u,
    LR_DIAGNOSTIC_VIDEO_DELIVERED = 7u,
    LR_DIAGNOSTIC_VIDEO_CALLBACK_MISSING = 8u
};
static uint32_t lr_frame_diagnostic_state;
static uint32_t lr_frame_diagnostic_detail;
/* The last frontend throttle mode seen, or UINT_MAX before the first
   observation so the first poll always logs. */
static unsigned lr_throttle_mode = UINT_MAX;
/* Per-interval live timing: guest frames and ticks advanced, distinct scanout
   frames and queued audio pairs. The frontend's FPS overlay gives the presented
   cadence; this line gives the guest's actual progress over the same calls, so a
   slow guest can be told apart from a slow handoff or a distorted audio clock. */
enum { LR_TIMING_INTERVAL = 60 };
static uint32_t lr_timing_calls;
static uint32_t lr_timing_distinct;
static uint32_t lr_timing_audio_pairs;
static uint32_t lr_timing_prev_hash;
static int lr_timing_have_hash;
static uint64_t lr_timing_prev_frame;
static uint64_t lr_timing_prev_ticks;

static void lr_reset_frame_diagnostic(void)
{
    lr_frame_diagnostic_state = 0u;
    lr_frame_diagnostic_detail = 0u;
    lr_timing_calls = 0u;
    lr_timing_distinct = 0u;
    lr_timing_audio_pairs = 0u;
    lr_timing_have_hash = 0;
    lr_timing_prev_frame = 0u;
    lr_timing_prev_ticks = 0u;
}

static uint32_t lr_disc_read_sector(void *user, uint32_t lba, uint8_t raw[2352],
                                   uint8_t subcode[96]);
static uint32_t lr_disc_read_toc(void *user, schway_toc *out);
static uint32_t lr_disc_read_empty_toc(void *user, schway_toc *out);
static uint32_t lr_disc_read_bad_q(void *user, uint32_t lba);
static bool RETRO_CALLCONV lr_disk_set_eject_state(bool ejected);
static bool RETRO_CALLCONV lr_disk_get_eject_state(void);
static unsigned RETRO_CALLCONV lr_disk_get_image_index(void);
static bool RETRO_CALLCONV lr_disk_set_image_index(unsigned index);
static unsigned RETRO_CALLCONV lr_disk_get_num_images(void);
static bool RETRO_CALLCONV lr_disk_replace_image_index(
    unsigned index, const struct retro_game_info *game);
static bool RETRO_CALLCONV lr_disk_add_image_index(void);
static bool RETRO_CALLCONV lr_disk_set_initial_image(unsigned index, const char *path);
static bool RETRO_CALLCONV lr_disk_get_image_path(unsigned index, char *path, size_t length);
static bool RETRO_CALLCONV lr_disk_get_image_label(unsigned index, char *label, size_t length);
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
#if defined(_WIN32)
#define SCHWAYSTATION_TEST_EXPORT __declspec(dllexport)
#else
#define SCHWAYSTATION_TEST_EXPORT __attribute__((visibility("default")))
#endif
enum {
    LR_TEST_DIAGNOSTICS_NORMAL = 0u,
    LR_TEST_DIAGNOSTICS_RUN_ERROR = 1u,
    LR_TEST_DIAGNOSTICS_RUN_STOP = 2u,
    LR_TEST_DIAGNOSTICS_DISPLAY_OFF = 3u,
    LR_TEST_DIAGNOSTICS_VIDEO_GET_ERROR = 4u,
    LR_TEST_DIAGNOSTICS_VIDEO_INVALID = 5u,
    LR_TEST_DIAGNOSTICS_VIDEO_CONVERSION_ERROR = 6u,
    LR_TEST_DIAGNOSTICS_DISPLAY_ON = 7u
};
static unsigned lr_test_diagnostics_mode;
/* Test-only counters around the module allocator, so a host can prove a load
   allocates nothing; they are compiled out of every release build. */
static uint32_t lr_test_alloc_count;
static uint32_t lr_test_free_count;
static int lr_test_write(uint32_t address, uint32_t width, uint32_t value);
SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV schway__libretro_test_alloc_reset(void);
SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV
schway__libretro_test_alloc_counts(uint32_t *allocs, uint32_t *frees);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_diagnostics_mode(unsigned mode);
SCHWAYSTATION_TEST_EXPORT const uint8_t *RETRO_CALLCONV
schway__libretro_test_card2_data(size_t *size);
SCHWAYSTATION_TEST_EXPORT const char *RETRO_CALLCONV schway__libretro_test_card2_path(void);
SCHWAYSTATION_TEST_EXPORT const uint8_t *RETRO_CALLCONV
schway__libretro_test_card_socket(unsigned port, unsigned socket, size_t *size,
                                  uint64_t *generation, uint64_t *saved_generation,
                                  const char **path);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_write_card_socket(unsigned port, unsigned socket, uint8_t value);
SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV schway__libretro_test_flush_cards(void);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_lifecycle(unsigned endpoint, const char **path,
                                     uint64_t *saved_generation);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_read_begin(unsigned port);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_read_byte(unsigned port, uint8_t sent, int ack,
                                     uint8_t *received);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_poll_endpoint(unsigned port, unsigned socket, uint16_t *buttons);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_poll_bytes(unsigned port, unsigned socket, uint8_t *reply,
                                 size_t capacity, size_t *written);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_gun_input(unsigned port, schway_gun_input *out);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_gun_sensor(unsigned port, unsigned *armed, unsigned *consumed);
SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_fill_gun_frame(void);
#endif

static struct retro_disk_control_ext_callback lr_disk_control = {
    lr_disk_set_eject_state,
    lr_disk_get_eject_state,
    lr_disk_get_image_index,
    lr_disk_set_image_index,
    lr_disk_get_num_images,
    lr_disk_replace_image_index,
    lr_disk_add_image_index,
    lr_disk_set_initial_image,
    lr_disk_get_image_path,
    lr_disk_get_image_label,
};

static void lr_disc_close_all(void)
{
    for (unsigned i = 0u; i < lr_disc_count; i++) {
        schway_disc_image_close(lr_discs[i]);
        lr_discs[i] = NULL;
    }
    lr_disc_count = 0u;
    lr_disc_index = LR_DISC_LIMIT;
    lr_disc_ejected = 0;
}

static void lr_disc_close_set(schway_disc_image **images, unsigned count)
{
    if (images == NULL) {
        return;
    }
    for (unsigned i = 0u; i < count; i++) {
        schway_disc_image_close(images[i]);
        images[i] = NULL;
    }
}

static const schway_disc *lr_disc_selected(void)
{
    if (lr_disc_index >= lr_disc_count || lr_discs[lr_disc_index] == NULL) {
        return NULL;
    }
    return schway_disc_image_disc(lr_discs[lr_disc_index]);
}

static uint32_t lr_disc_read_sector(void *user, uint32_t lba, uint8_t raw[2352],
                                   uint8_t subcode[96])
{
    const schway_disc *disc = lr_disc_selected();
    (void)user;
    return disc != NULL && disc->read_sector != NULL
               ? disc->read_sector(disc->user, lba, raw, subcode)
               : 0u;
}

static uint32_t lr_disc_read_toc(void *user, schway_toc *out)
{
    const schway_disc *disc = lr_disc_selected();
    (void)user;
    return disc != NULL && disc->toc != NULL ? disc->toc(disc->user, out) : 0u;
}

static uint32_t lr_disc_read_empty_toc(void *user, schway_toc *out)
{
    (void)user;
    if (out == NULL) {
        return 0u;
    }
    memset(out, 0, sizeof *out);
    out->size = (uint32_t)sizeof *out;
    return 1u;
}

static uint32_t lr_disc_read_bad_q(void *user, uint32_t lba)
{
    const schway_disc *disc = lr_disc_selected();
    (void)user;
    return disc != NULL && disc->bad_q != NULL ? disc->bad_q(disc->user, lba) : 0u;
}

static int lr_disc_make_identity(const schway_disc *source, const char *path,
                                 uint8_t identity[32])
{
    schway_host_disc_probe probe;
    schway_toc toc;
    const schway_disc_track *data_track = NULL;
    const char *boot_name_end;
    schway__sha256 hash;
    uint8_t sector[2352];
    uint8_t subcode[96];
    size_t boot_name_size;
    size_t data_offset;
    int ok = 0;

    if (source == NULL || source->toc == NULL || source->read_sector == NULL ||
        path == NULL || identity == NULL) {
        return 0;
    }
    memset(&probe, 0, sizeof probe);
    if (schway__disc_probe_region(path, &probe) != SCHWAY_HOST_DISC_PROBE_OK) {
        schway__disc_probe_dispose(&probe);
        return 0;
    }
    boot_name_end = (const char *)memchr(probe.boot_name, '\0', sizeof probe.boot_name);
    if (boot_name_end == NULL || boot_name_end == probe.boot_name) {
        goto cleanup;
    }
    /* PSX.EXE is the probe's fallback when SYSTEM.CNF is absent. It does not
       identify a disc, so leave save states unavailable in that case. */
    if (probe.serial[0] == '\0') {
        goto cleanup;
    }
    boot_name_size = (size_t)(boot_name_end - probe.boot_name);

    memset(&toc, 0, sizeof toc);
    toc.size = (uint32_t)sizeof toc;
    if (source->toc(source->user, &toc) == 0u || toc.track_count > SCHWAY_DISC_MAX_TRACKS) {
        goto cleanup;
    }
    for (uint32_t i = 0u; i < toc.track_count; i++) {
        const schway_disc_track *track = &toc.tracks[i];
        if (track->type == SCHWAY_DISC_TRACK_MODE1 ||
            track->type == SCHWAY_DISC_TRACK_MODE2) {
            data_track = track;
            break;
        }
    }
    if (data_track == NULL || data_track->leadout < data_track->index1 ||
        data_track->leadout - data_track->index1 < LR_DISC_IDENTITY_SECTORS) {
        goto cleanup;
    }
    data_offset = data_track->type == SCHWAY_DISC_TRACK_MODE1 ? 16u : 24u;

    schway__sha256_init(&hash);
    for (uint32_t i = 0u; i < LR_DISC_IDENTITY_SECTORS; i++) {
        const uint32_t lba = data_track->index1 + i;
        memset(sector, 0, sizeof sector);
        memset(subcode, 0, sizeof subcode);
        if (source->read_sector(source->user, lba, sector, subcode) == 0u) {
            goto cleanup;
        }
        schway__sha256_update(&hash, sector + data_offset, LR_DISC_USER_DATA_BYTES);
    }
    schway__sha256_update(&hash, probe.boot_name, boot_name_size);
    schway__sha256_final(&hash, identity);
    ok = 1;

cleanup:
    schway__disc_probe_dispose(&probe);
    return ok;
}

static int lr_disc_make_descriptor(unsigned index, schway_disc *out)
{
    const schway_disc *source;
    if (out == NULL || index >= lr_disc_count || lr_discs[index] == NULL) {
        return 0;
    }
    source = schway_disc_image_disc(lr_discs[index]);
    if (source == NULL) {
        return 0;
    }
    memset(out, 0, sizeof *out);
    out->size = (uint32_t)sizeof *out;
    out->user = NULL;
    out->read_sector = lr_disc_read_sector;
    out->toc = lr_disc_read_toc;
    out->bad_q = source->bad_q != NULL ? lr_disc_read_bad_q : NULL;
    out->identity_size = source->identity_size;
    if (source->identity_size == sizeof out->identity_sha256) {
        memcpy(out->identity_sha256, source->identity_sha256, sizeof out->identity_sha256);
    } else if (source->identity_size == 0u &&
               lr_disc_make_identity(source, schway_disc_image_path(lr_discs[index], 0u),
                                     out->identity_sha256)) {
        out->identity_size = (uint32_t)sizeof out->identity_sha256;
    }
    return 1;
}

static int lr_disc_remove_selected(void)
{
    schway_disc empty;
    if (inst == NULL) {
        return 0;
    }
    memset(&empty, 0, sizeof empty);
    empty.size = (uint32_t)sizeof empty;
    empty.read_sector = lr_disc_read_sector;
    empty.toc = lr_disc_read_empty_toc;
    return schway_swap_disc(inst, &empty) == SCHWAY_STATUS_OK;
}

static int lr_disc_path_supported(const char *path)
{
    const char *extension = path != NULL ? strrchr(path, '.') : NULL;
    if (extension == NULL) {
        return 0;
    }
    size_t length = strlen(extension);
    return (length == 4u && (extension[1] == 'c' || extension[1] == 'C') &&
            (extension[2] == 'u' || extension[2] == 'U') &&
            (extension[3] == 'e' || extension[3] == 'E')) ||
           (length == 4u && (extension[1] == 'i' || extension[1] == 'I') &&
            (extension[2] == 's' || extension[2] == 'S') &&
            (extension[3] == 'o' || extension[3] == 'O')) ||
           (length == 4u && (extension[1] == 'm' || extension[1] == 'M') &&
            (extension[2] == '3') && (extension[3] == 'u' || extension[3] == 'U'))
           || (length == 4u && (extension[1] == 'p' || extension[1] == 'P') &&
               (extension[2] == 'b' || extension[2] == 'B') &&
               (extension[3] == 'p' || extension[3] == 'P'))
           || (length == 4u && (extension[1] == 'e' || extension[1] == 'E') &&
               (extension[2] == 'c' || extension[2] == 'C') &&
               (extension[3] == 'm' || extension[3] == 'M'))
           || (length == 4u && (extension[1] == 'c' || extension[1] == 'C') &&
               (extension[2] == 'c' || extension[2] == 'C') &&
               (extension[3] == 'd' || extension[3] == 'D'))
#if SCHWAYSTATION_CHD
           || (length == 4u && (extension[1] == 'c' || extension[1] == 'C') &&
               (extension[2] == 'h' || extension[2] == 'H') &&
               (extension[3] == 'd' || extension[3] == 'D'))
#endif
           ;
}

/* A refused content load reaches the frontend with the reader's own reason, so
   an unsupported layout can be told apart from a malformed file. The message
   is a fixed reason from the reader, never a path or content byte. */
static void lr_log_load_failure(const char *reason)
{
    struct retro_log_callback callback;
    if (env_cb == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (!env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) || callback.log == NULL) {
        return;
    }
    callback.log(RETRO_LOG_ERROR, "schwaystation: content load failed: %s\n",
                 reason != NULL && reason[0] != '\0' ? reason : "unknown reason");
}

static schway_disc_image *lr_disc_open_one(const char *path)
{
    schway_disc_image *image = NULL;
    schway_disc_image_error error;
    memset(&error, 0, sizeof error);
    error.size = (uint32_t)sizeof error;
    if (path == NULL || schway_disc_image_open(path, &image, &error) != SCHWAY_DISC_IMAGE_OK ||
        image == NULL || schway_disc_image_count(image) != 1u) {
        lr_log_load_failure(error.message);
        schway_disc_image_close(image);
        return NULL;
    }
    return image;
}

static int lr_disc_open_set(const char *path, schway_disc_image **images, unsigned *count)
{
    schway_disc_image *root = NULL;
    schway_disc_image_error error;
    unsigned opened = 0u;
    int ok = 0;

    if (path == NULL || images == NULL || count == NULL) {
        return 0;
    }
    memset(images, 0, LR_DISC_LIMIT * sizeof images[0]);
    *count = 0u;
    memset(&error, 0, sizeof error);
    error.size = (uint32_t)sizeof error;
    if (schway_disc_image_open(path, &root, &error) != SCHWAY_DISC_IMAGE_OK || root == NULL) {
        lr_log_load_failure(error.message);
        goto done;
    }
    unsigned image_count = schway_disc_image_count(root);
    if (image_count == 0u || image_count > LR_DISC_LIMIT) {
        goto done;
    }
    for (unsigned i = 0u; i < image_count; i++) {
        const char *image_path = schway_disc_image_path(root, i);
        if (image_path == NULL || (images[i] = lr_disc_open_one(image_path)) == NULL) {
            goto done;
        }
        opened++;
    }
    *count = image_count;
    ok = 1;

done:
    schway_disc_image_close(root);
    if (!ok) {
        lr_disc_close_set(images, opened);
        *count = 0u;
    }
    return ok;
}

static int lr_disc_copy_text(const char *source, char *destination, size_t length)
{
    if (source == NULL || destination == NULL || length == 0u) {
        return 0;
    }
    size_t source_length = strlen(source);
    size_t copied = source_length < length - 1u ? source_length : length - 1u;
    if (copied != 0u) {
        memcpy(destination, source, copied);
    }
    destination[copied] = '\0';
    return 1;
}

static bool RETRO_CALLCONV lr_disk_set_eject_state(bool ejected)
{
    if (inst == NULL) {
        return false;
    }
    if (lr_disc_ejected == (ejected ? 1 : 0)) {
        return true;
    }
    if (ejected) {
        if (schway_set_lid(inst, 1u) != SCHWAY_STATUS_OK) {
            return false;
        }
        lr_disc_ejected = 1;
        return true;
    }
    if (schway_set_lid(inst, 0u) != SCHWAY_STATUS_OK) {
        return false;
    }
    lr_disc_ejected = 0;
    return true;
}

static bool RETRO_CALLCONV lr_disk_get_eject_state(void)
{
    return lr_disc_ejected != 0;
}

static unsigned RETRO_CALLCONV lr_disk_get_image_index(void)
{
    return lr_disc_index < lr_disc_count ? lr_disc_index : lr_disc_count;
}

static bool RETRO_CALLCONV lr_disk_set_image_index(unsigned index)
{
    if (inst == NULL || lr_disc_ejected == 0) {
        return false;
    }
    if (index >= lr_disc_count) {
        if (!lr_disc_remove_selected()) {
            return false;
        }
        lr_disc_index = LR_DISC_LIMIT;
        return true;
    }
    if (lr_discs[index] == NULL) {
        return false;
    }
    if (index == lr_disc_index) {
        return true;
    }
    unsigned previous = lr_disc_index;
    schway_disc disc;
    lr_disc_index = index;
    int prepared = lr_disc_make_descriptor(index, &disc);
    if (!prepared || schway_swap_disc(inst, &disc) != SCHWAY_STATUS_OK) {
        lr_disc_index = previous;
        return false;
    }
    return true;
}

static unsigned RETRO_CALLCONV lr_disk_get_num_images(void)
{
    return lr_disc_count;
}

static bool RETRO_CALLCONV lr_disk_replace_image_index(
    unsigned index, const struct retro_game_info *game)
{
    schway_disc_image *replacement;
    schway_disc_image *previous;
    schway_disc disc;
    if (inst == NULL || lr_disc_ejected == 0 || index >= lr_disc_count) {
        return false;
    }
    if (game == NULL) {
        if (lr_disc_index == index) {
            if (!lr_disc_remove_selected()) {
                return false;
            }
            lr_disc_index = LR_DISC_LIMIT;
        } else if (lr_disc_index < lr_disc_count && lr_disc_index > index) {
            lr_disc_index--;
        }
        schway_disc_image_close(lr_discs[index]);
        for (unsigned i = index; i + 1u < lr_disc_count; i++) {
            lr_discs[i] = lr_discs[i + 1u];
        }
        lr_disc_count--;
        lr_discs[lr_disc_count] = NULL;
        return true;
    }
    if (game->path == NULL || !lr_disc_path_supported(game->path)) {
        return false;
    }
    replacement = lr_disc_open_one(game->path);
    if (replacement == NULL) {
        return false;
    }
    previous = lr_discs[index];
    lr_discs[index] = replacement;
    if (lr_disc_index == index &&
        (!lr_disc_make_descriptor(index, &disc) || schway_swap_disc(inst, &disc) != SCHWAY_STATUS_OK)) {
        lr_discs[index] = previous;
        schway_disc_image_close(replacement);
        return false;
    }
    schway_disc_image_close(previous);
    return true;
}

static bool RETRO_CALLCONV lr_disk_add_image_index(void)
{
    if (inst == NULL || lr_disc_ejected == 0 || lr_disc_count >= LR_DISC_LIMIT) {
        return false;
    }
    lr_discs[lr_disc_count++] = NULL;
    return true;
}

static bool RETRO_CALLCONV lr_disk_set_initial_image(unsigned index, const char *path)
{
    if (path == NULL || path[0] == '\0' || index >= LR_DISC_LIMIT ||
        strlen(path) >= sizeof lr_disc_initial_path) {
        return false;
    }
    memcpy(lr_disc_initial_path, path, strlen(path) + 1u);
    lr_disc_initial_index = index;
    lr_disc_initial_valid = 1;
    return true;
}

static bool RETRO_CALLCONV lr_disk_get_image_path(unsigned index, char *path, size_t length)
{
    if (index >= lr_disc_count || lr_discs[index] == NULL) {
        return false;
    }
    return lr_disc_copy_text(schway_disc_image_path(lr_discs[index], 0u), path, length) != 0;
}

static bool RETRO_CALLCONV lr_disk_get_image_label(unsigned index, char *label, size_t length)
{
    if (index >= lr_disc_count || lr_discs[index] == NULL) {
        return false;
    }
    return lr_disc_copy_text(schway_disc_image_label(lr_discs[index], 0u), label, length) != 0;
}

/* The region option (HOSTS-AND-INTEGRATION section 1, Core options): the
   machine profile's region, selected at content load. A running instance
   keeps its profile and memory spans until unload. The default comes first. */
#define LR_REGION_KEY "schwaystation_region"
#define LR_MACHINE_KEY "schwaystation_machine"
static struct retro_core_option_v2_definition lr_option_defs[] = {
    {LR_MACHINE_KEY,
     "Machine (reload content)",
     NULL,
     "Console board revision. Reload content to apply a change.",
     NULL,
     NULL,
     {{"pu18", "PU-18"},
      {"pu7", "PU-7"},
      {"pu8-early", "PU-8 early"},
      {"pu8-late", "PU-8 late"},
      {"pu20", "PU-20"},
      {"pu22", "PU-22"},
      {"pu23", "PU-23"},
      {"pm41", "PM-41"},
      {"pm41-2", "PM-41(2)"},
      {NULL, NULL}},
     "pu18"},
    {LR_REGION_KEY,
     "Region (reload content)",
     NULL,
     "Auto uses disc serial, licence and executable hints; otherwise choose a region. Reload content to apply a change.",
     NULL,
     NULL,
     {{"auto", "Auto"},
      {"ntsc-u", "NTSC-U/C"},
      {"ntsc-j", "NTSC-J"},
      {"pal", "PAL"},
      {NULL, NULL}},
     "auto"},
    {LR_BIOS_KEY,
     "BIOS for discs and no-content runs",
     NULL,
     "Optional file relative to system/. Discs default to openbios-fast.bin. Missing or invalid files refuse this load. PS-EXE content uses the stub.",
     NULL,
     NULL,
     {{"none", "Built-in test card"},
      {"openbios.bin", "OpenBIOS"},
      {"scph5500.bin", "SCPH-5500"},
      {"scph5501.bin", "SCPH-5501"},
      {"scph5502.bin", "SCPH-5502"},
      {NULL, NULL}},
     "none"},
    {LR_BOOT_KEY,
     "Boot (reload content)",
     NULL,
     "Full follows the BIOS shell. Fast skips the shell only for a BIOS-backed disc with a valid SYSTEM.CNF boot executable. Reload content to apply a change.",
     NULL,
     NULL,
     {{"full", "Full"}, {"fast", "Fast"}, {NULL, NULL}},
     "full"},
    {LR_ANALOG_MODE_KEY,
     "DualShock mode",
     NULL,
     "The mode used when a DualShock controller is connected.",
     NULL,
     NULL,
     {{"analog", "Analog"}, {"digital", "Digital"}, {NULL, NULL}},
     "analog"},
    {LR_ANALOG_TOGGLE_KEY,
     "DualShock mode toggle",
     NULL,
     "Allow holding Select, Start, L1, L2, R1 and R2 for one second to toggle mode.",
     NULL,
     NULL,
     {{"enabled", "Enabled"}, {"disabled", "Disabled"}, {NULL, NULL}},
     "enabled"},
    {LR_MULTITAP_PORT1_KEY,
     "Multitap on controller port 1 (reload content)",
     NULL,
     "Expose four controller sockets on physical controller port 1. Reload content to apply.",
     NULL,
     NULL,
     {{"disabled", "Disabled"}, {"enabled", "Enabled"}, {NULL, NULL}},
     "disabled"},
    {LR_MULTITAP_PORT2_KEY,
     "Multitap on controller port 2 (reload content)",
     NULL,
     "Expose four controller sockets on physical controller port 2. Reload content to apply.",
     NULL,
     NULL,
     {{"disabled", "Disabled"}, {"enabled", "Enabled"}, {NULL, NULL}},
     "disabled"},
    {NULL, NULL, NULL, NULL, NULL, NULL, {{NULL, NULL}}, NULL},
};
static struct retro_core_option_v2_category lr_option_cats[] = {{NULL, NULL, NULL}};
static struct retro_core_options_v2 lr_options = {lr_option_cats, lr_option_defs};
/* The same option for a frontend without core options version 2 (L1021). */
static struct retro_variable lr_variables[] = {
    {LR_MACHINE_KEY,
     "Machine (reload content); pu18|pu7|pu8-early|pu8-late|pu20|pu22|pu23|pm41|pm41-2"},
    {LR_REGION_KEY, "Region (reload content); auto|ntsc-u|ntsc-j|pal"},
    {LR_BIOS_KEY, "BIOS for discs and no-content runs; none|openbios.bin|scph5500.bin|scph5501.bin|scph5502.bin"},
    {LR_BOOT_KEY, "Boot (reload content); full|fast"},
    {LR_ANALOG_MODE_KEY, "DualShock mode; analog|digital"},
    {LR_ANALOG_TOGGLE_KEY, "DualShock mode toggle; enabled|disabled"},
    {LR_MULTITAP_PORT1_KEY,
     "Multitap on controller port 1 (reload content); disabled|enabled"},
    {LR_MULTITAP_PORT2_KEY,
     "Multitap on controller port 2 (reload content); disabled|enabled"},
    {NULL, NULL},
};

static const struct retro_controller_description lr_base_controller_types[] = {
    {"DualShock", RETRO_DEVICE_ANALOG},
    {"PlayStation Controller", RETRO_DEVICE_JOYPAD},
    {"None", RETRO_DEVICE_NONE},
    {"Dual Analog Flight Stick", LR_DEVICE_FLIGHT},
    {"neGcon", LR_DEVICE_NEGCON},
    {"Jogcon", LR_DEVICE_JOGCON},
    {"Mouse", RETRO_DEVICE_MOUSE},
};
static const struct retro_controller_description lr_gun_controller_types[] = {
    {"GunCon", RETRO_DEVICE_LIGHTGUN},
    {"Justifier", LR_DEVICE_JUSTIFIER},
};
enum {
    LR_CONTROLLER_TYPE_CAP = sizeof lr_base_controller_types /
                                 sizeof lr_base_controller_types[0] +
                             sizeof lr_gun_controller_types /
                                 sizeof lr_gun_controller_types[0],
};
static struct retro_controller_description
    lr_controller_types[LR_PLAYER_LIMIT][LR_CONTROLLER_TYPE_CAP];
static struct retro_controller_info lr_controller_info[LR_PLAYER_LIMIT + 1u];

#define LR_PAD_DESCRIPTORS(port_)                                                             \
    {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_B, "Cross"},                     \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_A, "Circle"},                \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_Y, "Square"},                \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_X, "Triangle"},              \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_L, "L1"},                    \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_R, "R1"},                    \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_L2, "L2"},                   \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_R2, "R2"},                   \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_L3, "L3"},                   \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_R3, "R3"},                   \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_SELECT, "Select"},           \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_START, "Start"},             \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_UP, "Up"},                   \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_RIGHT, "Right"},             \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_DOWN, "Down"},               \
        {port_, RETRO_DEVICE_JOYPAD, 0u, RETRO_DEVICE_ID_JOYPAD_LEFT, "Left"},               \
        {port_, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_X, \
         "Left Stick X"},                                                                    \
        {port_, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_LEFT, RETRO_DEVICE_ID_ANALOG_Y, \
         "Left Stick Y"},                                                                    \
        {port_, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_X, \
         "Right Stick X"},                                                                   \
        {port_, RETRO_DEVICE_ANALOG, RETRO_DEVICE_INDEX_ANALOG_RIGHT, RETRO_DEVICE_ID_ANALOG_Y, \
         "Right Stick Y"}

static const struct retro_input_descriptor lr_pad_descriptor_template[] = {
    LR_PAD_DESCRIPTORS(0u),
};
static const struct retro_input_descriptor lr_gun_descriptor_template[] = {
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_SCREEN_X, "Screen X"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_SCREEN_Y, "Screen Y"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_TRIGGER, "Trigger"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_IS_OFFSCREEN, "Offscreen"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_RELOAD, "Reload"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_AUX_A, "GunCon A"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_AUX_B, "GunCon B"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_START, "Justifier Start"},
    {0u, RETRO_DEVICE_LIGHTGUN, 0u, RETRO_DEVICE_ID_LIGHTGUN_SELECT, "Justifier Back"},
};
static struct retro_input_descriptor
    lr_input_descriptors[LR_PLAYER_LIMIT *
                             (sizeof lr_pad_descriptor_template / sizeof lr_pad_descriptor_template[0] +
                              9u) +
                         1u];
#undef LR_PAD_DESCRIPTORS

static void lr_publish_input_topology(void)
{
    const unsigned per_player =
        (unsigned)(sizeof lr_pad_descriptor_template / sizeof lr_pad_descriptor_template[0]);
    const unsigned gun_controls =
        (unsigned)(sizeof lr_gun_descriptor_template / sizeof lr_gun_descriptor_template[0]);
    const unsigned base_types =
        (unsigned)(sizeof lr_base_controller_types / sizeof lr_base_controller_types[0]);
    const unsigned gun_types =
        (unsigned)(sizeof lr_gun_controller_types / sizeof lr_gun_controller_types[0]);
    unsigned p0_players = lr_multitap_enabled[0] != 0u ? 4u : 1u;
    unsigned descriptor_count = 0u;
    lr_active_player_count = p0_players + (lr_multitap_enabled[1] != 0u ? 4u : 1u);

    for (unsigned player = 0u; player < LR_PLAYER_LIMIT; player++) {
        if (player < lr_active_player_count) {
            unsigned physical_port = player < p0_players ? 0u : 1u;
            unsigned socket = player < p0_players ? player : player - p0_players;
            int direct_gun = socket == 0u && lr_multitap_enabled[physical_port] == 0u;
            if (!direct_gun &&
                (lr_controller_devices[player] == RETRO_DEVICE_LIGHTGUN ||
                 lr_controller_devices[player] == LR_DEVICE_JUSTIFIER)) {
                lr_controller_devices[player] = RETRO_DEVICE_ANALOG;
            }
            memcpy(lr_controller_types[player], lr_base_controller_types,
                   sizeof lr_base_controller_types);
            lr_controller_info[player].types = lr_controller_types[player];
            lr_controller_info[player].num_types = base_types;
            if (direct_gun) {
                memcpy(lr_controller_types[player] + base_types, lr_gun_controller_types,
                       sizeof lr_gun_controller_types);
                lr_controller_info[player].num_types += gun_types;
            }

            for (unsigned item = 0u; item < per_player; item++) {
                lr_input_descriptors[descriptor_count] = lr_pad_descriptor_template[item];
                lr_input_descriptors[descriptor_count++].port = player;
            }
            if (direct_gun) {
                for (unsigned item = 0u; item < gun_controls; item++) {
                    lr_input_descriptors[descriptor_count] = lr_gun_descriptor_template[item];
                    lr_input_descriptors[descriptor_count++].port = player;
                }
            }
        } else {
            if (lr_controller_devices[player] == RETRO_DEVICE_LIGHTGUN ||
                lr_controller_devices[player] == LR_DEVICE_JUSTIFIER) {
                lr_controller_devices[player] = RETRO_DEVICE_ANALOG;
            }
            lr_controller_info[player].types = NULL;
            lr_controller_info[player].num_types = 0u;
        }
    }
    lr_controller_info[lr_active_player_count].types = NULL;
    lr_controller_info[lr_active_player_count].num_types = 0u;
    memset(&lr_input_descriptors[descriptor_count], 0, sizeof lr_input_descriptors[0]);

    if (env_cb != NULL) {
        (void)env_cb(RETRO_ENVIRONMENT_SET_CONTROLLER_INFO, lr_controller_info);
        (void)env_cb(RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS, lr_input_descriptors);
    }
}

static int lr_player_endpoint(unsigned player, unsigned *physical_port, unsigned *socket)
{
    unsigned port0_players = lr_multitap_enabled[0] != 0u ? 4u : 1u;
    if (physical_port == NULL || socket == NULL || player >= lr_active_player_count) {
        return 0;
    }
    if (player < port0_players) {
        *physical_port = 0u;
        *socket = player;
        return 1;
    }
    player -= port0_players;
    if (player >= (lr_multitap_enabled[1] != 0u ? 4u : 1u)) {
        return 0;
    }
    *physical_port = 1u;
    *socket = player;
    return 1;
}

static int lr_is_gun_device(unsigned device)
{
    return device == RETRO_DEVICE_LIGHTGUN || device == LR_DEVICE_JUSTIFIER;
}

static int lr_has_selected_gun(void)
{
    for (unsigned player = 0u; player < lr_active_player_count; player++) {
        if (lr_is_gun_device(lr_controller_devices[player])) {
            return 1;
        }
    }
    return 0;
}

static void lr_log_gun_support(unsigned source)
{
    uint8_t state = (uint8_t)source;
    if (lr_lightgun_support_state == state) {
        return;
    }
    if (source == LR_GUN_SOURCE_UNSUPPORTED || source == LR_GUN_SOURCE_POINTER ||
        (source == LR_GUN_SOURCE_LIGHTGUN &&
         (lr_lightgun_support_state == LR_GUN_SOURCE_UNSUPPORTED ||
          lr_lightgun_support_state == LR_GUN_SOURCE_POINTER))) {
        struct retro_log_callback callback;
        if (env_cb != NULL) {
            memset(&callback, 0, sizeof callback);
            if (env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) &&
                callback.log != NULL) {
                if (source == LR_GUN_SOURCE_LIGHTGUN) {
                    callback.log(RETRO_LOG_INFO,
                                 "schwaystation: LIGHTGUN input is available again\n");
                } else if (source == LR_GUN_SOURCE_POINTER) {
                    callback.log(RETRO_LOG_INFO,
                                 "schwaystation: using POINTER input fallback for lightguns\n");
                } else {
                    callback.log(RETRO_LOG_WARN,
                                 "schwaystation: LIGHTGUN input unsupported: frontend callback or LIGHTGUN/POINTER device capability unavailable\n");
                }
            }
        }
    }
    lr_lightgun_support_state = state;
}

/* Called from retro_run once before the frame's input snapshot is queued. */
static unsigned lr_gun_host_source(void)
{
    uint64_t capabilities = 0u;
    unsigned source = LR_GUN_SOURCE_UNSUPPORTED;
    if (!lr_has_selected_gun()) {
        lr_lightgun_support_state = LR_GUN_SOURCE_UNKNOWN;
        return LR_GUN_SOURCE_UNKNOWN;
    }
    if (input_state_cb != NULL && env_cb != NULL &&
        env_cb(RETRO_ENVIRONMENT_GET_INPUT_DEVICE_CAPABILITIES, &capabilities)) {
        if ((capabilities & (UINT64_C(1) << RETRO_DEVICE_LIGHTGUN)) != 0u) {
            source = LR_GUN_SOURCE_LIGHTGUN;
        } else if ((capabilities & (UINT64_C(1) << RETRO_DEVICE_POINTER)) != 0u) {
            source = LR_GUN_SOURCE_POINTER;
        }
    }
    lr_log_gun_support(source);
    return source;
}

static int lr_lightgun_pixel(int16_t coordinate, unsigned extent, int32_t *pixel)
{
    int64_t normalized, mapped;
    if (pixel == NULL || extent == 0u) {
        return 0;
    }
    normalized = (int32_t)coordinate - (int32_t)INT16_MIN;
    mapped = (normalized * (int64_t)(extent - 1u) + (int64_t)UINT16_MAX / 2) /
             (int64_t)UINT16_MAX;
    *pixel = (int32_t)mapped;
    return 1;
}

/* The allocator the adapter hands the core: the C library's malloc and free. */
static void *lr_alloc(void *user, size_t size)
{
    (void)user;
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    lr_test_alloc_count++;
#endif
    return malloc(size);
}

static void lr_free(void *user, void *ptr, size_t size)
{
    (void)user;
    (void)size;
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    lr_test_free_count++;
#endif
    free(ptr);
}

static void lr_set_rumble(unsigned port, enum retro_rumble_effect effect, uint16_t strength)
{
    if (lr_rumble.set_rumble_state != NULL) {
        (void)lr_rumble.set_rumble_state(port, effect, strength);
    }
}

static void lr_clear_rumble(void)
{
    for (unsigned port = 0u; port < 2u; port++) {
        lr_set_rumble(port, RETRO_RUMBLE_STRONG, 0u);
        lr_set_rumble(port, RETRO_RUMBLE_WEAK, 0u);
    }
}

static void lr_acquire_rumble(void)
{
    struct retro_rumble_interface interface;
    if (env_cb == NULL) {
        return;
    }
    memset(&interface, 0, sizeof interface);
    if (env_cb(RETRO_ENVIRONMENT_GET_RUMBLE_INTERFACE, &interface) &&
        interface.set_rumble_state != NULL) {
        lr_rumble = interface;
    }
}

static void lr_cards_flush(void)
{
    if (inst == NULL) return;
    for (unsigned endpoint = 1u; endpoint < LR_CARD_ENDPOINT_COUNT; endpoint++) {
        uint32_t port = endpoint / 4u + 1u;
        uint32_t socket = endpoint % 4u + 1u;
        schway_span card;
        uint64_t generation;
        if (lr_card_paths[endpoint][0] == '\0' ||
            schway_memcard_socket_generation(inst, port, socket, &generation) !=
                SCHWAY_STATUS_OK ||
            generation == lr_card_saved_generations[endpoint] ||
            schway_get_memcard(inst, port, socket, &card) != SCHWAY_STATUS_OK ||
            card.size != SCHWAY_MEMCARD_SIZE) {
            continue;
        }
        if (schway_host_card_save_atomic(lr_card_paths[endpoint], card.data, card.size) ==
            SCHWAY_HOST_CARD_OK) {
            lr_card_saved_generations[endpoint] = generation;
        } else {
            fprintf(stderr, "schwaystation: memory card port %u socket %c save failed\n",
                    (unsigned)port, (int)('A' + socket - 1u));
        }
    }
}

static void lr_memory_map_clear(void)
{
    if (lr_memory_map_registered && env_cb != NULL) {
        struct retro_memory_map empty = {NULL, 0u};
        (void)env_cb(RETRO_ENVIRONMENT_SET_MEMORY_MAPS, &empty);
    }
    memset(lr_memory_descriptors, 0, sizeof lr_memory_descriptors);
    memset(&lr_memory_map, 0, sizeof lr_memory_map);
    lr_memory_map_registered = 0;
}

static void lr_memory_descriptor_set(unsigned index, uint64_t flags, void *ptr, size_t start,
                                     size_t select, size_t disconnect, size_t length)
{
    struct retro_memory_descriptor *descriptor = &lr_memory_descriptors[index];
    descriptor->flags = flags;
    descriptor->ptr = ptr;
    descriptor->offset = 0u;
    descriptor->start = start;
    descriptor->select = select;
    descriptor->disconnect = disconnect;
    descriptor->len = length;
    descriptor->addrspace = "PSX";
}

/* The instance owns mutable bytes; the public span is read-only but libretro
   exposes the same live storage through its writable memory API. */
static void *lr_memory_mutable_pointer(const void *data)
{
    return (void *)(uintptr_t)data;
}

static void lr_memory_map_register(void)
{
    static const size_t ram_starts[3] = {0u, (size_t)0x80000000u, (size_t)0xA0000000u};
    static const size_t scratch_starts[2] = {(size_t)0x1F800000u, (size_t)0x9F800000u};
    schway_span ram, scratchpad;
    if (inst == NULL ||
        schway_get_memory(inst, SCHWAY_MEMORY_RAM, &ram) != SCHWAY_STATUS_OK ||
        schway_get_memory(inst, SCHWAY_MEMORY_SCRATCHPAD, &scratchpad) != SCHWAY_STATUS_OK ||
        ram.size != 0x200000u || scratchpad.size != 0x400u) {
        return;
    }
    for (unsigned i = 0u; i < 3u; i++) {
        lr_memory_descriptor_set(i, RETRO_MEMDESC_SYSTEM_RAM,
                                 lr_memory_mutable_pointer(ram.data), ram_starts[i],
                                 ~(size_t)0x007FFFFFu, 0x00600000u, ram.size);
    }
    for (unsigned i = 0u; i < 2u; i++) {
        lr_memory_descriptor_set(3u + i, 0u, lr_memory_mutable_pointer(scratchpad.data),
                                 scratch_starts[i],
                                 ~(size_t)0x3FFu, 0u, scratchpad.size);
    }
    lr_memory_descriptor_set(5u, 0u, NULL, 0u, (size_t)0xFFFFFFFFu, 0u, 0u);
    lr_memory_map.descriptors = lr_memory_descriptors;
    lr_memory_map.num_descriptors = LR_MEMORY_DESCRIPTOR_COUNT;
    if (env_cb != NULL) {
        lr_memory_map_registered =
            env_cb(RETRO_ENVIRONMENT_SET_MEMORY_MAPS, &lr_memory_map) ? 1 : 0;
    }
}

static int lr_card_paths_for_game(
    const struct retro_game_info *game,
    char paths[LR_CARD_ENDPOINT_COUNT][LR_CARD_PATH_CAP])
{
    const char *save_directory = NULL;
    const char *basename;
    const char *extension;
    char content_name[64];
    size_t name_size;
    memset(paths, 0, (size_t)LR_CARD_ENDPOINT_COUNT * LR_CARD_PATH_CAP);
    if (game == NULL || game->path == NULL || env_cb == NULL ||
        !env_cb(RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY, &save_directory) ||
        save_directory == NULL || save_directory[0] == '\0') {
        return 0;
    }
    basename = game->path;
    for (const char *scan = game->path; *scan != '\0'; scan++) {
        if (*scan == '/' || *scan == '\\') {
            basename = scan + 1;
        }
    }
    extension = strrchr(basename, '.');
    if (extension == NULL || extension == basename) {
        return 0;
    }
    name_size = (size_t)(extension - basename);
    if (name_size == 0u || name_size >= sizeof content_name) {
        return 0;
    }
    memcpy(content_name, basename, name_size);
    content_name[name_size] = '\0';
    for (unsigned endpoint = 1u; endpoint < LR_CARD_ENDPOINT_COUNT; endpoint++) {
        uint32_t port = endpoint / 4u + 1u;
        uint32_t socket = endpoint % 4u + 1u;
        if (schway__host_card_path_for_socket(save_directory, content_name, port, socket,
                                               paths[endpoint], LR_CARD_PATH_CAP) !=
            SCHWAY_HOST_CARD_OK) {
            memset(paths, 0, (size_t)LR_CARD_ENDPOINT_COUNT * LR_CARD_PATH_CAP);
            return 0;
        }
    }
    return 1;
}

static void lr_card_socket_load(unsigned endpoint, uint32_t port, uint32_t socket,
                                const char *path)
{
    uint8_t *bytes;
    schway_host_card_status import_status;
    uint64_t generation;
    size_t path_size;
    if (inst == NULL || path == NULL || path[0] == '\0') {
        return;
    }
    bytes = (uint8_t *)malloc(SCHWAY_MEMCARD_SIZE);
    if (bytes == NULL) {
        return;
    }
    import_status = schway_host_card_import_file(path, bytes, SCHWAY_MEMCARD_SIZE, NULL);
    if (import_status == SCHWAY_HOST_CARD_OK) {
        if (schway_load_memcard_socket(inst, port, socket, bytes, SCHWAY_MEMCARD_SIZE) !=
            SCHWAY_STATUS_OK) {
            free(bytes);
            return;
        }
    } else if (import_status != SCHWAY_HOST_CARD_ERR_NOT_FOUND) {
        free(bytes);
        return;
    }
    free(bytes);
    path_size = strlen(path);
    if (path_size >= sizeof lr_card_paths[endpoint] ||
        schway_memcard_socket_generation(inst, port, socket, &generation) != SCHWAY_STATUS_OK) {
        return;
    }
    memcpy(lr_card_paths[endpoint], path, path_size + 1u);
    lr_card_saved_generations[endpoint] = generation;
}

static void lr_card_sockets_load(const char *const paths[LR_CARD_ENDPOINT_COUNT])
{
    for (unsigned endpoint = 1u; endpoint < LR_CARD_ENDPOINT_COUNT; endpoint++) {
        if (paths[endpoint][0] != '\0') {
            lr_card_socket_load(endpoint, endpoint / 4u + 1u, endpoint % 4u + 1u,
                                paths[endpoint]);
        }
    }
}

/* Destroys the instance and frees the frame buffer. */
static void lr_unload(void)
{
    lr_reset_frame_diagnostic();
    lr_throttle_mode = UINT_MAX;
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    lr_test_diagnostics_mode = LR_TEST_DIAGNOSTICS_NORMAL;
#endif
    schway__host_cheats_reset(&lr_cheats);
    lr_cards_flush();
    lr_memory_map_clear();
    if (inst != NULL) {
        lr_clear_rumble();
    }
    for (unsigned player = 0u; player < LR_PLAYER_LIMIT; player++) {
        lr_mode_pulse_pending[player] =
            lr_controller_devices[player] == RETRO_DEVICE_ANALOG &&
                    lr_analog_mode == 0u
                ? 1u
                : 0u;
        lr_toggle_frames[player] = 0u;
        lr_toggle_latched[player] = 0u;
    }
    schway_destroy(inst);
    inst = NULL;
    lr_disc_close_all();
    free(pixels);
    pixels = NULL;
    free(samples);
    samples = NULL;
    geometry_width = 0u;
    geometry_height = 0u;
    memset(lr_card_paths, 0, sizeof lr_card_paths);
    memset(lr_card_saved_generations, 0, sizeof lr_card_saved_generations);
    memset(&info, 0, sizeof info);
}

/* Creates the one instance with the given region; 0 on failure, with
   nothing held. */
static int lr_create(uint32_t region, uint32_t board, uint32_t disc_flags, int fast_boot)
{
    schway_config cfg;
    schway_profile profile;

    lr_unload();
    memset(&cfg, 0, sizeof cfg);
    cfg.size = (uint32_t)sizeof cfg;
    cfg.allocator.alloc = lr_alloc;
    cfg.allocator.free = lr_free;
    memset(&profile, 0, sizeof profile);
    profile.size = (uint32_t)sizeof profile;
    profile.region = region;
    if (board == SCHWAY_BOARD_PU7 || board == SCHWAY_BOARD_PU8_EARLY) {
        profile.flags |= SCHWAY_PROFILE_GPU_V0;
    }
    if (fast_boot != 0) {
        profile.flags |= SCHWAY_PROFILE_FAST_BOOT;
    }
    profile.disc_flags = disc_flags;
    profile.board = board;
    info.size = (uint32_t)sizeof info;
    if (schway_create(&cfg, &inst) != SCHWAY_STATUS_OK) {
        inst = NULL;
        return 0;
    }
    if (schway_set_profile(inst, &profile) != SCHWAY_STATUS_OK ||
        schway_get_info(inst, &info) != SCHWAY_STATUS_OK || info.fps_den == 0u ||
        info.sample_rate_den == 0u) {
        lr_unload();
        return 0;
    }
    pixels = (uint32_t *)malloc((size_t)LR_MAX_W * LR_MAX_H_PAL * sizeof *pixels);
    samples = (int16_t *)malloc((size_t)info.max_audio_frames * 2u * sizeof *samples);
    if (pixels == NULL || samples == NULL) {
        lr_unload();
        return 0;
    }
    geometry_width = info.width;
    geometry_height = info.height;
    return 1;
}

/* Content selection is a host file operation. Read at most the largest image
   schway_probe_exe can accept, plus one byte to distinguish oversized input. */
static FILE *lr_open_readonly(const char *path)
{
#if defined(_MSC_VER)
    FILE *file = NULL;
    if (fopen_s(&file, path, "rb") != 0) {
        return NULL;
    }
    return file;
#else
    return fopen(path, "rb");
#endif
}

static uint8_t *lr_read_exe(const char *path, size_t *size)
{
    FILE *file;
    uint8_t *bytes;
    size_t length;
    int failed;

    if (path == NULL || size == NULL) {
        return NULL;
    }
    *size = 0u;
    file = lr_open_readonly(path);
    if (file == NULL) {
        return NULL;
    }
    bytes = (uint8_t *)malloc((size_t)LR_EXE_MAX_BYTES + 1u);
    if (bytes == NULL) {
        (void)fclose(file);
        return NULL;
    }
    length = fread(bytes, 1u, (size_t)LR_EXE_MAX_BYTES + 1u, file);
    failed = ferror(file);
    if (fclose(file) != 0) {
        failed = 1;
    }
    if (failed != 0 || length > (size_t)LR_EXE_MAX_BYTES) {
        free(bytes);
        return NULL;
    }
    *size = length;
    return bytes;
}

static int lr_is_exe_path(const char *path)
{
    const char *extension;
    size_t length;
    if (path == NULL) {
        return 0;
    }
    extension = strrchr(path, '.');
    if (extension == NULL) {
        return 0;
    }
    length = strlen(extension);
    if (length == 4u && (extension[1] == 'e' || extension[1] == 'E') &&
        (extension[2] == 'x' || extension[2] == 'X') &&
        (extension[3] == 'e' || extension[3] == 'E')) {
        return 1;
    }
    return length == 6u && (extension[1] == 'p' || extension[1] == 'P') &&
           (extension[2] == 's' || extension[2] == 'S') &&
           (extension[3] == 'e' || extension[3] == 'E') &&
           (extension[4] == 'x' || extension[4] == 'X') &&
           (extension[5] == 'e' || extension[5] == 'E');
}

static uint8_t lr_axis_to_byte(int16_t axis)
{
    int32_t value = axis;
    return value < 0 ? (uint8_t)(((value + 32768) * 128) / 32768)
                     : (uint8_t)(128 + (value * 127) / 32767);
}

static uint8_t lr_pressure_from_axis(int16_t axis, int inverted)
{
    int32_t value = axis;
    if (inverted != 0) {
        value = -value;
    }
    if (value <= 0) {
        return 0u;
    }
    if (value > 32767) {
        return UINT8_MAX;
    }
    return (uint8_t)((value * 255) / 32767);
}

/* RetroPad positions map to the active-low serial word used by the PSX pad. */
static void lr_queue_input(unsigned gun_source)
{
    struct lr_button_mapping {
        unsigned id;
        uint16_t mask;
    };
    static const struct lr_button_mapping pad_mapping[] = {
        {RETRO_DEVICE_ID_JOYPAD_SELECT, 0x0001u}, {RETRO_DEVICE_ID_JOYPAD_L3, 0x0002u},
        {RETRO_DEVICE_ID_JOYPAD_R3, 0x0004u},     {RETRO_DEVICE_ID_JOYPAD_START, 0x0008u},
        {RETRO_DEVICE_ID_JOYPAD_UP, 0x0010u},     {RETRO_DEVICE_ID_JOYPAD_RIGHT, 0x0020u},
        {RETRO_DEVICE_ID_JOYPAD_DOWN, 0x0040u},   {RETRO_DEVICE_ID_JOYPAD_LEFT, 0x0080u},
        {RETRO_DEVICE_ID_JOYPAD_L2, 0x0100u},     {RETRO_DEVICE_ID_JOYPAD_R2, 0x0200u},
        {RETRO_DEVICE_ID_JOYPAD_L, 0x0400u},      {RETRO_DEVICE_ID_JOYPAD_R, 0x0800u},
        {RETRO_DEVICE_ID_JOYPAD_X, 0x1000u},      {RETRO_DEVICE_ID_JOYPAD_A, 0x2000u},
        {RETRO_DEVICE_ID_JOYPAD_B, 0x4000u},      {RETRO_DEVICE_ID_JOYPAD_Y, 0x8000u},
    };
    static const struct lr_button_mapping special_mapping[] = {
        {RETRO_DEVICE_ID_JOYPAD_START, 0x0008u}, {RETRO_DEVICE_ID_JOYPAD_UP, 0x0010u},
        {RETRO_DEVICE_ID_JOYPAD_RIGHT, 0x0020u}, {RETRO_DEVICE_ID_JOYPAD_DOWN, 0x0040u},
        {RETRO_DEVICE_ID_JOYPAD_LEFT, 0x0080u}, {RETRO_DEVICE_ID_JOYPAD_R, 0x0800u},
        {RETRO_DEVICE_ID_JOYPAD_B, 0x4000u}, {RETRO_DEVICE_ID_JOYPAD_A, 0x2000u},
    };
    schway_input snapshot;

    memset(&snapshot, 0, sizeof snapshot);
    snapshot.size = (uint32_t)sizeof snapshot;
    for (unsigned port = 0u; port < 2u; port++) {
        for (unsigned axis = 0u; axis < 4u; axis++) {
            snapshot.axes[port][axis] = 128u;
        }
        snapshot.multitap[port] = lr_multitap_enabled[port];
    }
    for (unsigned player = 0u; player < lr_active_player_count; player++) {
        unsigned port, socket;
        if (!lr_player_endpoint(player, &port, &socket)) {
            continue;
        }
        schway_controller_input *controller = &snapshot.controllers[port][socket];
        unsigned device = lr_controller_devices[player];
        uint32_t toggle_buttons = 0u;
        uint8_t toggle_pulse = 0u;

        for (unsigned axis = 0u; axis < 4u; axis++) {
            controller->axes[axis] = 128u;
        }
        if (device == RETRO_DEVICE_ANALOG) {
            controller->device = SCHWAY_INPUT_DEVICE_DUALSHOCK;
        } else if (device == RETRO_DEVICE_JOYPAD) {
            controller->device = SCHWAY_INPUT_DEVICE_DIGITAL;
        } else if (device == RETRO_DEVICE_MOUSE) {
            controller->device = SCHWAY_INPUT_DEVICE_MOUSE;
        } else if (device == LR_DEVICE_FLIGHT) {
            controller->device = SCHWAY_INPUT_DEVICE_DUAL_ANALOG_FLIGHT;
        } else if (device == LR_DEVICE_NEGCON) {
            controller->device = SCHWAY_INPUT_DEVICE_NEGCON;
        } else if (device == LR_DEVICE_JOGCON) {
            controller->device = SCHWAY_INPUT_DEVICE_JOGCON;
        } else if (device == RETRO_DEVICE_LIGHTGUN) {
            controller->device = SCHWAY_INPUT_DEVICE_GUNCON;
        } else if (device == LR_DEVICE_JUSTIFIER) {
            controller->device = SCHWAY_INPUT_DEVICE_JUSTIFIER;
        } else {
            controller->device = SCHWAY_INPUT_DEVICE_NONE;
        }

        if (lr_is_gun_device(device)) {
            if (gun_source != LR_GUN_SOURCE_UNKNOWN &&
                gun_source != LR_GUN_SOURCE_UNSUPPORTED && input_state_cb != NULL) {
                unsigned input_device = gun_source == LR_GUN_SOURCE_POINTER
                                            ? RETRO_DEVICE_POINTER
                                            : RETRO_DEVICE_LIGHTGUN;
                unsigned x_id = gun_source == LR_GUN_SOURCE_POINTER
                                    ? RETRO_DEVICE_ID_POINTER_X
                                    : RETRO_DEVICE_ID_LIGHTGUN_SCREEN_X;
                unsigned y_id = gun_source == LR_GUN_SOURCE_POINTER
                                    ? RETRO_DEVICE_ID_POINTER_Y
                                    : RETRO_DEVICE_ID_LIGHTGUN_SCREEN_Y;
                unsigned trigger_id = gun_source == LR_GUN_SOURCE_POINTER
                                          ? RETRO_DEVICE_ID_POINTER_PRESSED
                                          : RETRO_DEVICE_ID_LIGHTGUN_TRIGGER;
                unsigned offscreen_id = gun_source == LR_GUN_SOURCE_POINTER
                                            ? RETRO_DEVICE_ID_POINTER_IS_OFFSCREEN
                                            : RETRO_DEVICE_ID_LIGHTGUN_IS_OFFSCREEN;
                int16_t screen_x = input_state_cb(player, input_device, 0u, x_id);
                int16_t screen_y = input_state_cb(player, input_device, 0u, y_id);
                int trigger = input_state_cb(player, input_device, 0u, trigger_id) != 0;
                int offscreen = input_state_cb(player, input_device, 0u, offscreen_id) != 0;
                int reload = gun_source == LR_GUN_SOURCE_LIGHTGUN &&
                             input_state_cb(player, RETRO_DEVICE_LIGHTGUN, 0u,
                                            RETRO_DEVICE_ID_LIGHTGUN_RELOAD) != 0;
                int32_t pixel_x = 0, pixel_y = 0;
                unsigned width = geometry_width != 0u ? geometry_width : info.width;
                unsigned height = geometry_height != 0u ? geometry_height : info.height;
                uint32_t flags = 0u;
                if (lr_lightgun_pixel(screen_x, width, &pixel_x) &&
                    lr_lightgun_pixel(screen_y, height, &pixel_y)) {
                    snapshot.guns[port].x = pixel_x;
                    snapshot.guns[port].y = pixel_y;
                    if (!offscreen && !reload) {
                        flags |= SCHWAY_GUN_INPUT_VALID;
                    }
                }
                if (trigger) {
                    flags |= SCHWAY_GUN_INPUT_TRIGGER;
                }
                if (offscreen) {
                    flags |= SCHWAY_GUN_INPUT_OFFSCREEN;
                }
                if (reload) {
                    flags |= SCHWAY_GUN_INPUT_RELOAD;
                }
                snapshot.guns[port].flags = flags;
                if (gun_source == LR_GUN_SOURCE_LIGHTGUN && device == RETRO_DEVICE_LIGHTGUN) {
                    if (input_state_cb(player, RETRO_DEVICE_LIGHTGUN, 0u,
                                       RETRO_DEVICE_ID_LIGHTGUN_AUX_A) != 0) {
                        controller->buttons |= 0x0008u;
                    }
                    if (input_state_cb(player, RETRO_DEVICE_LIGHTGUN, 0u,
                                       RETRO_DEVICE_ID_LIGHTGUN_AUX_B) != 0) {
                        controller->buttons |= 0x4000u;
                    }
                } else if (gun_source == LR_GUN_SOURCE_LIGHTGUN) {
                    if (input_state_cb(player, RETRO_DEVICE_LIGHTGUN, 0u,
                                       RETRO_DEVICE_ID_LIGHTGUN_START) != 0) {
                        controller->buttons |= 0x0008u;
                    }
                    if (input_state_cb(player, RETRO_DEVICE_LIGHTGUN, 0u,
                                       RETRO_DEVICE_ID_LIGHTGUN_SELECT) != 0) {
                        controller->buttons |= 0x4000u;
                    }
                }
            }
        } else if (controller->device == SCHWAY_INPUT_DEVICE_MOUSE) {
            if (input_state_cb != NULL) {
                controller->mouse_dx = input_state_cb(player, RETRO_DEVICE_MOUSE, 0u,
                                                       RETRO_DEVICE_ID_MOUSE_X);
                controller->mouse_dy = input_state_cb(player, RETRO_DEVICE_MOUSE, 0u,
                                                       RETRO_DEVICE_ID_MOUSE_Y);
                if (input_state_cb(player, RETRO_DEVICE_MOUSE, 0u,
                                   RETRO_DEVICE_ID_MOUSE_LEFT) != 0) {
                    controller->buttons |= 0x0800u;
                }
                if (input_state_cb(player, RETRO_DEVICE_MOUSE, 0u,
                                   RETRO_DEVICE_ID_MOUSE_RIGHT) != 0) {
                    controller->buttons |= 0x0400u;
                }
            }
        } else if (controller->device != SCHWAY_INPUT_DEVICE_NONE) {
            const struct lr_button_mapping *mapping = pad_mapping;
            size_t mapping_count = sizeof pad_mapping / sizeof pad_mapping[0];
            if (controller->device == SCHWAY_INPUT_DEVICE_NEGCON ||
                controller->device == SCHWAY_INPUT_DEVICE_JOGCON) {
                mapping = special_mapping;
                mapping_count = sizeof special_mapping / sizeof special_mapping[0];
            }
            for (size_t i = 0u; i < mapping_count; i++) {
                if (input_state_cb != NULL &&
                    input_state_cb(player, RETRO_DEVICE_JOYPAD, 0u, mapping[i].id) != 0) {
                    controller->buttons |= mapping[i].mask;
                    if (mapping[i].id < 32u) {
                        toggle_buttons |= 1u << mapping[i].id;
                    }
                }
            }
            if ((controller->device == SCHWAY_INPUT_DEVICE_DUALSHOCK ||
                 controller->device == SCHWAY_INPUT_DEVICE_DUAL_ANALOG_FLIGHT) &&
                input_state_cb != NULL) {
                int16_t left_x = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                RETRO_DEVICE_INDEX_ANALOG_LEFT,
                                                RETRO_DEVICE_ID_ANALOG_X);
                int16_t left_y = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                RETRO_DEVICE_INDEX_ANALOG_LEFT,
                                                RETRO_DEVICE_ID_ANALOG_Y);
                int16_t right_x = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                 RETRO_DEVICE_INDEX_ANALOG_RIGHT,
                                                 RETRO_DEVICE_ID_ANALOG_X);
                int16_t right_y = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                 RETRO_DEVICE_INDEX_ANALOG_RIGHT,
                                                 RETRO_DEVICE_ID_ANALOG_Y);
                int16_t axes[4] = {right_x, right_y, left_x, left_y};
                for (unsigned axis = 0u; axis < 4u; axis++) {
                    controller->axes[axis] = lr_axis_to_byte(axes[axis]);
                }
            } else if (controller->device == SCHWAY_INPUT_DEVICE_NEGCON &&
                       input_state_cb != NULL) {
                int16_t twist = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                               RETRO_DEVICE_INDEX_ANALOG_LEFT,
                                               RETRO_DEVICE_ID_ANALOG_X);
                int16_t pressure_i = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                    RETRO_DEVICE_INDEX_ANALOG_RIGHT,
                                                    RETRO_DEVICE_ID_ANALOG_Y);
                int16_t pressure_ii = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                     RETRO_DEVICE_INDEX_ANALOG_RIGHT,
                                                     RETRO_DEVICE_ID_ANALOG_X);
                controller->negcon_twist = lr_axis_to_byte(twist);
                controller->negcon_i = lr_pressure_from_axis(pressure_i, 1);
                controller->negcon_ii = lr_pressure_from_axis(pressure_ii, 0);
                controller->negcon_l = input_state_cb(player, RETRO_DEVICE_JOYPAD, 0u,
                                                       RETRO_DEVICE_ID_JOYPAD_L2) != 0
                                           ? UINT8_MAX
                                           : 0u;
            } else if (controller->device == SCHWAY_INPUT_DEVICE_JOGCON &&
                       input_state_cb != NULL) {
                int16_t dial_value = input_state_cb(player, RETRO_DEVICE_ANALOG,
                                                    RETRO_DEVICE_INDEX_ANALOG_LEFT,
                                                    RETRO_DEVICE_ID_ANALOG_X);
                controller->jogcon_dial = (uint16_t)((uint16_t)dial_value & UINT16_C(0xFFFE));
                controller->jogcon_flags = dial_value < 0 ? 1u : (dial_value > 0 ? 2u : 0u);
            }
        }

        if (controller->device == SCHWAY_INPUT_DEVICE_DUALSHOCK) {
            if (lr_mode_pulse_pending[player] != 0u) {
                toggle_pulse = 1u;
                lr_mode_pulse_pending[player] = 0u;
            }
            if (lr_analog_toggle_enabled != 0u &&
                (toggle_buttons & LR_ANALOG_TOGGLE_BUTTONS) == LR_ANALOG_TOGGLE_BUTTONS) {
                if (lr_toggle_frames[player] < LR_ANALOG_TOGGLE_FRAMES) {
                    lr_toggle_frames[player]++;
                }
                if (lr_toggle_frames[player] == LR_ANALOG_TOGGLE_FRAMES &&
                    lr_toggle_latched[player] == 0u) {
                    toggle_pulse = 1u;
                    lr_toggle_latched[player] = 1u;
                }
            } else {
                lr_toggle_frames[player] = 0u;
                lr_toggle_latched[player] = 0u;
            }
            controller->analog_button = toggle_pulse;
        } else {
            lr_toggle_frames[player] = 0u;
            lr_toggle_latched[player] = 0u;
        }
        if (lr_multitap_enabled[port] == 0u) {
            snapshot.device[port] = controller->device;
            snapshot.buttons[port] = controller->buttons;
            memcpy(snapshot.axes[port], controller->axes, sizeof snapshot.axes[port]);
            snapshot.analog_button[port] = controller->analog_button;
        }
    }
    (void)schway_set_input(inst, &snapshot);
}

/* The region the frontend's option names; ntsc-u when it names none. */
static uint32_t lr_option_region(uint32_t automatic_region, int *overridden)
{
    struct retro_variable var = {LR_REGION_KEY, NULL};
    if (overridden != NULL) {
        *overridden = 0;
    }
    if (env_cb == NULL || !env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) || var.value == NULL) {
        return automatic_region;
    }
    if (strcmp(var.value, "auto") == 0) {
        return automatic_region;
    }
    if (strcmp(var.value, "ntsc-j") == 0) {
        if (overridden != NULL) *overridden = 1;
        return SCHWAY_REGION_NTSC_J;
    }
    if (strcmp(var.value, "pal") == 0) {
        if (overridden != NULL) *overridden = 1;
        return SCHWAY_REGION_PAL;
    }
    if (strcmp(var.value, "ntsc-u") == 0) {
        if (overridden != NULL) *overridden = 1;
        return SCHWAY_REGION_NTSC_U;
    }
    return automatic_region;
}

static uint32_t lr_option_board(void)
{
    struct retro_variable var = {LR_MACHINE_KEY, NULL};
    if (env_cb == NULL || !env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) || var.value == NULL) {
        return SCHWAY_BOARD_PU18;
    }
    if (strcmp(var.value, "pu7") == 0) return SCHWAY_BOARD_PU7;
    if (strcmp(var.value, "pu8-early") == 0) return SCHWAY_BOARD_PU8_EARLY;
    if (strcmp(var.value, "pu8-late") == 0) return SCHWAY_BOARD_PU8_LATE;
    if (strcmp(var.value, "pu18") == 0) return SCHWAY_BOARD_PU18;
    if (strcmp(var.value, "pu20") == 0) return SCHWAY_BOARD_PU20;
    if (strcmp(var.value, "pu22") == 0) return SCHWAY_BOARD_PU22;
    if (strcmp(var.value, "pu23") == 0) return SCHWAY_BOARD_PU23;
    if (strcmp(var.value, "pm41") == 0) return SCHWAY_BOARD_PM41;
    if (strcmp(var.value, "pm41-2") == 0) return SCHWAY_BOARD_PM41_2;
    return SCHWAY_BOARD_PU18;
}

static const char *lr_region_name(uint32_t region)
{
    switch (region) {
    case SCHWAY_REGION_NTSC_J: return "ntsc-j";
    case SCHWAY_REGION_PAL: return "pal";
    case SCHWAY_REGION_NTSC_U: return "ntsc-u";
    default: return "unknown";
    }
}

static const char *lr_board_name(uint32_t board)
{
    switch (board) {
    case SCHWAY_BOARD_PU7: return "pu7";
    case SCHWAY_BOARD_PU8_EARLY: return "pu8-early";
    case SCHWAY_BOARD_PU8_LATE: return "pu8-late";
    case SCHWAY_BOARD_PU18: return "pu18";
    case SCHWAY_BOARD_PU20: return "pu20";
    case SCHWAY_BOARD_PU22: return "pu22";
    case SCHWAY_BOARD_PU23: return "pu23";
    case SCHWAY_BOARD_PM41: return "pm41";
    case SCHWAY_BOARD_PM41_2: return "pm41-2";
    default: return "unknown";
    }
}

static const char *lr_region_source(const schway__region_resolution *resolution,
                                    int overridden)
{
    if (overridden != 0) return "override";
    if (resolution->serial_region != 0u) return "serial";
    if (resolution->disc_region != 0u) return "licence";
    if (resolution->exe_region != 0u) return "exe";
    return "fallback";
}

static const char *lr_stop_name(uint32_t stop)
{
    switch (stop) {
    case SCHWAY_STOP_FRAME: return "frame";
    case SCHWAY_STOP_BUDGET: return "budget";
    case SCHWAY_STOP_HOOK: return "hook";
    case SCHWAY_STOP_FAULT: return "fault";
    default: return "unknown";
    }
}

static void lr_log_content_profile(uint32_t region, const char *source,
                                   const char *probe, uint32_t board)
{
    struct retro_log_callback callback;
    if (env_cb == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (!env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) || callback.log == NULL) {
        return;
    }
    callback.log(RETRO_LOG_INFO,
                 "schwaystation: content profile region=%s source=%s probe=%s board=%s "
                 "fps=%.3f sample_rate=%.0f performance_level=%u\n",
                 lr_region_name(region), source, probe, lr_board_name(board),
                 (double)info.fps_num / (double)info.fps_den,
                 (double)info.sample_rate_num / (double)info.sample_rate_den,
                 (unsigned)LR_PERFORMANCE_LEVEL);
}

static void lr_log_frame_diagnostic(uint32_t state, uint32_t detail)
{
    struct retro_log_callback callback;
    if ((lr_frame_diagnostic_state == state && lr_frame_diagnostic_detail == detail) ||
        env_cb == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (!env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) || callback.log == NULL) {
        return;
    }
    switch (state) {
    case LR_DIAGNOSTIC_EXECUTION_ERROR:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=execution-error status=%s\n",
                     schway_status_string((schway_status)detail));
        break;
    case LR_DIAGNOSTIC_EXECUTION_STOP:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=execution-stop reason=%s\n",
                     lr_stop_name(detail));
        break;
    case LR_DIAGNOSTIC_VIDEO_RETRIEVE:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=video-error stage=retrieve status=%s\n",
                     schway_status_string((schway_status)detail));
        break;
    case LR_DIAGNOSTIC_VIDEO_VALIDATE:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=video-error stage=validate\n");
        break;
    case LR_DIAGNOSTIC_VIDEO_CONVERT:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=video-error stage=convert\n");
        break;
    case LR_DIAGNOSTIC_DISPLAY_DISABLED:
        callback.log(RETRO_LOG_INFO,
                     "schwaystation: runtime state=display-disabled output=black-frame\n");
        break;
    case LR_DIAGNOSTIC_VIDEO_DELIVERED:
        callback.log(RETRO_LOG_INFO,
                     "schwaystation: runtime state=video-delivered\n");
        break;
    case LR_DIAGNOSTIC_VIDEO_CALLBACK_MISSING:
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: runtime state=video-callback-missing\n");
        break;
    default:
        return;
    }
    lr_frame_diagnostic_state = state;
    lr_frame_diagnostic_detail = detail;
}

/* FNV-1a over the converted XRGB frame, used only to count distinct scanout
   frames. It never enters the emulated state. */
static uint32_t lr_pixels_hash(const uint32_t *p, size_t n)
{
    uint32_t h = 2166136261u;
    for (size_t i = 0u; i < n; i++) {
        h = (h ^ p[i]) * 16777619u;
    }
    return h;
}

/* One live-timing sample per interval: the guest frames and ticks the calls
   advanced, the distinct scanout frames they delivered, and the audio pairs
   they queued. The frontend's FPS overlay gives the presented cadence, so a
   slow guest, a duplicate-frame handoff and an audio-clock fault separate. */
static void lr_log_timing(const schway_run_result *result, const schway_video *video)
{
    struct retro_log_callback callback;
    uint32_t h = 0u;

    if (video_cb != NULL && video->width != 0u && video->height != 0u) {
        h = lr_pixels_hash(pixels, (size_t)video->width * (size_t)video->height);
        if (lr_timing_have_hash == 0 || h != lr_timing_prev_hash) {
            lr_timing_distinct++;
            lr_timing_prev_hash = h;
            lr_timing_have_hash = 1;
        }
    }
    lr_timing_calls++;
    if (lr_timing_calls < LR_TIMING_INTERVAL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (env_cb != NULL && env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) &&
        callback.log != NULL) {
        callback.log(RETRO_LOG_INFO,
                     "schwaystation: timing calls=%u guest_frames=%llu guest_ticks=%llu "
                     "distinct_frames=%u audio_pairs=%u\n",
                     (unsigned)lr_timing_calls,
                     (unsigned long long)(result->frame - lr_timing_prev_frame),
                     (unsigned long long)(result->ticks - lr_timing_prev_ticks),
                     (unsigned)lr_timing_distinct, (unsigned)lr_timing_audio_pairs);
    }
    lr_timing_prev_frame = result->frame;
    lr_timing_prev_ticks = result->ticks;
    lr_timing_calls = 0u;
    lr_timing_distinct = 0u;
    lr_timing_audio_pairs = 0u;
}

static const char *lr_throttle_name(unsigned mode)
{
    switch (mode) {
    case RETRO_THROTTLE_NONE: return "none";
    case RETRO_THROTTLE_FRAME_STEPPING: return "frame-stepping";
    case RETRO_THROTTLE_FAST_FORWARD: return "fast-forward";
    case RETRO_THROTTLE_SLOW_MOTION: return "slow-motion";
    case RETRO_THROTTLE_REWINDING: return "rewinding";
    case RETRO_THROTTLE_VSYNC: return "vsync";
    case RETRO_THROTTLE_UNBLOCKED: return "unblocked";
    default: return "unknown";
    }
}

/* Queries the frontend's throttle mode once per delivered frame and logs one
   line when it changes. A frontend that does not answer the experimental
   query gets no line at all. The line carries only a fixed token and the
   rate, never a frontend string (T-24-03). */
static void lr_poll_throttle(void)
{
    struct retro_log_callback callback;
    struct retro_throttle_state state;
    if (env_cb == NULL) {
        return;
    }
    memset(&state, 0, sizeof state);
    if (!env_cb(RETRO_ENVIRONMENT_GET_THROTTLE_STATE, &state)) {
        return;
    }
    if (state.mode == lr_throttle_mode) {
        return;
    }
    lr_throttle_mode = state.mode;
    memset(&callback, 0, sizeof callback);
    if (!env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) || callback.log == NULL) {
        return;
    }
    callback.log(RETRO_LOG_INFO, "schwaystation: throttle mode=%s rate=%.3f\n",
                 lr_throttle_name(state.mode), (double)state.rate);
}

static void lr_log_region_disagreement(const schway__region_resolution *resolution,
                                       uint32_t selected_region)
{
    struct retro_log_callback callback;
    if (resolution == NULL || resolution->disagreements == 0u || env_cb == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) && callback.log != NULL) {
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: region hint disagreement: serial=%s disc=%s exe=%s; selected=%s\n",
                     lr_region_name(resolution->serial_region),
                     lr_region_name(resolution->disc_region),
                     lr_region_name(resolution->exe_region),
                     lr_region_name(selected_region));
    }
}

static const char *lr_option_bios(void)
{
    struct retro_variable var = {LR_BIOS_KEY, NULL};
    if (env_cb == NULL || !env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) || var.value == NULL) {
        return "none";
    }
    return var.value;
}

/* The fast path is opt-in and is applied only when content is reloaded. */
static int lr_option_fast_boot(void)
{
    struct retro_variable var = {LR_BOOT_KEY, NULL};
    return env_cb != NULL && env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) &&
           var.value != NULL && strcmp(var.value, "fast") == 0;
}

static void lr_refresh_input_options(void)
{
    struct retro_variable var = {LR_ANALOG_MODE_KEY, NULL};
    if (env_cb != NULL && env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) && var.value != NULL) {
        uint8_t mode;
        if (strcmp(var.value, "digital") == 0) {
            mode = 0u;
        } else if (strcmp(var.value, "analog") == 0) {
            mode = 1u;
        } else {
            mode = lr_analog_mode;
        }
        if (mode != lr_analog_mode) {
            lr_analog_mode = mode;
            for (unsigned player = 0u; player < LR_PLAYER_LIMIT; player++) {
                lr_mode_pulse_pending[player] = 1u;
            }
        }
    }
    var.key = LR_ANALOG_TOGGLE_KEY;
    var.value = NULL;
    if (env_cb != NULL && env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) && var.value != NULL) {
        if (strcmp(var.value, "enabled") == 0) {
            lr_analog_toggle_enabled = 1u;
        } else if (strcmp(var.value, "disabled") == 0) {
            lr_analog_toggle_enabled = 0u;
            memset(lr_toggle_frames, 0, sizeof lr_toggle_frames);
            memset(lr_toggle_latched, 0, sizeof lr_toggle_latched);
        }
    }
}

/* Multitap topology is intentionally sampled only while content is loading;
   a running game keeps stable frontend-player to hardware-endpoint identities. */
static uint8_t lr_read_multitap_option(const char *key)
{
    struct retro_variable var = {key, NULL};
    if (env_cb == NULL || !env_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &var) || var.value == NULL) {
        return 0u;
    }
    return strcmp(var.value, "enabled") == 0 ? 1u : 0u;
}

static void lr_apply_multitap_options(void)
{
    lr_multitap_enabled[0] = lr_read_multitap_option(LR_MULTITAP_PORT1_KEY);
    lr_multitap_enabled[1] = lr_read_multitap_option(LR_MULTITAP_PORT2_KEY);
    lr_publish_input_topology();
}

/* BIOS values are relative to the frontend's system directory. Reject
   absolute paths and dot segments so the selection cannot escape that directory. */
static int lr_bios_path_is_relative(const char *name)
{
    const char *part;
    if (name == NULL || name[0] == '\0' || name[0] == '/' || name[0] == '\\' ||
        (name[0] != '\0' && name[1] == ':')) {
        return 0;
    }
    part = name;
    for (const char *p = name;; p++) {
        if (*p == '\\' || *p == ':') {
            return 0;
        }
        if (*p == '/' || *p == '\0') {
            size_t length = (size_t)(p - part);
            if (length == 0u || (length == 1u && part[0] == '.') ||
                (length == 2u && part[0] == '.' && part[1] == '.')) {
                return 0;
            }
            if (*p == '\0') {
                return 1;
            }
            part = p + 1;
        }
    }
}

/* Reads only an exact-size user BIOS from the frontend's system directory. */
static uint8_t *lr_read_bios(const char *name, size_t *size)
{
    const char *system_dir = NULL;
    char *path;
    FILE *file;
    uint8_t *bytes;
    size_t dir_len, name_len, separator, path_len, length;
    int failed;

    if (size == NULL || !lr_bios_path_is_relative(name) || env_cb == NULL ||
        !env_cb(RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY, &system_dir) || system_dir == NULL ||
        system_dir[0] == '\0') {
        return NULL;
    }
    *size = 0u;
    dir_len = strlen(system_dir);
    name_len = strlen(name);
    if (dir_len > 4096u || name_len > 1024u) {
        return NULL;
    }
    separator = dir_len != 0u && system_dir[dir_len - 1u] != '/' &&
                        system_dir[dir_len - 1u] != '\\'
                    ? 1u
                    : 0u;
    if (dir_len > SIZE_MAX - name_len || dir_len + name_len > SIZE_MAX - separator - 1u) {
        return NULL;
    }
    path_len = dir_len + name_len + separator;
    path = (char *)malloc(path_len + 1u);
    if (path == NULL) {
        return NULL;
    }
    memcpy(path, system_dir, dir_len);
    if (separator != 0u) {
        path[dir_len] = '/';
    }
    memcpy(path + dir_len + separator, name, name_len);
    path[path_len] = '\0';
    file = lr_open_readonly(path);
    free(path);
    if (file == NULL) {
        return NULL;
    }
    bytes = (uint8_t *)malloc((size_t)SCHWAY_BIOS_SIZE + 1u);
    if (bytes == NULL) {
        (void)fclose(file);
        return NULL;
    }
    length = fread(bytes, 1u, (size_t)SCHWAY_BIOS_SIZE + 1u, file);
    failed = ferror(file);
    if (fclose(file) != 0) {
        failed = 1;
    }
    if (failed != 0 || length != (size_t)SCHWAY_BIOS_SIZE) {
        free(bytes);
        return NULL;
    }
    *size = length;
    return bytes;
}

/* L8770, called before retro_init (L8766). Declaring no-game support (L1056)
   makes the frontend call retro_load_game(NULL). The options go through
   SET_CORE_OPTIONS_V2 (L2362) when the frontend reports version 2 or more
   (L1871), else through SET_VARIABLES (L1021). */
void retro_set_environment(retro_environment_t cb)
{
    bool no_game = true;
    unsigned version = 0u;
    env_cb = cb;
    if (cb == NULL) {
        return;
    }
    (void)cb(RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME, &no_game);
    if (cb(RETRO_ENVIRONMENT_GET_CORE_OPTIONS_VERSION, &version) && version >= 2u) {
        (void)cb(RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2, &lr_options);
    } else {
        (void)cb(RETRO_ENVIRONMENT_SET_VARIABLES, lr_variables);
    }
    lr_publish_input_topology();
}

void retro_set_video_refresh(retro_video_refresh_t cb)
{
    video_cb = cb;
}

void retro_set_audio_sample(retro_audio_sample_t cb)
{
    audio_cb = cb;
}

void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb)
{
    audio_batch_cb = cb;
}

void retro_set_input_poll(retro_input_poll_t cb)
{
    input_poll_cb = cb;
}

void retro_set_input_state(retro_input_state_t cb)
{
    input_state_cb = cb;
}

/* L8841: the instance is created in retro_load_game, not here. */
void retro_init(void)
{
    lr_acquire_rumble();
    if (env_cb != NULL) {
        (void)env_cb(RETRO_ENVIRONMENT_SET_DISK_CONTROL_EXT_INTERFACE, &lr_disk_control);
    }
}

/* L8866: release everything and reset every static; the module may be
   initialised again. */
void retro_deinit(void)
{
    if (env_cb != NULL) {
        (void)env_cb(RETRO_ENVIRONMENT_SET_DISK_CONTROL_EXT_INTERFACE, NULL);
    }
    lr_unload();
    memset(&lr_rumble, 0, sizeof lr_rumble);
    for (unsigned player = 0u; player < LR_PLAYER_LIMIT; player++) {
        lr_controller_devices[player] = RETRO_DEVICE_ANALOG;
    }
    lr_analog_mode = 1u;
    lr_analog_toggle_enabled = 1u;
    memset(lr_multitap_enabled, 0, sizeof lr_multitap_enabled);
    lr_active_player_count = 2u;
    lr_lightgun_support_state = 0u;
    memset(lr_mode_pulse_pending, 0, sizeof lr_mode_pulse_pending);
    memset(lr_toggle_latched, 0, sizeof lr_toggle_latched);
    memset(lr_toggle_frames, 0, sizeof lr_toggle_frames);
    lr_disc_initial_valid = 0;
    lr_disc_initial_index = 0u;
    lr_disc_initial_path[0] = '\0';
    env_cb = NULL;
    lr_publish_input_topology();
    video_cb = NULL;
    audio_cb = NULL;
    audio_batch_cb = NULL;
    input_poll_cb = NULL;
    input_state_cb = NULL;
}

unsigned retro_api_version(void)
{
    return RETRO_API_VERSION;
}

/* L8886: PS-EXEs use a bounded fullpath host read. Disc images use the shared
   CUE/ISO/M3U/PBP provider; archives are not extracted. */
void retro_get_system_info(struct retro_system_info *sys)
{
    if (sys == NULL) {
        return;
    }
    memset(sys, 0, sizeof *sys);
    sys->library_name = "schwaystation";
    sys->library_version = SCHWAYSTATION_LIBRETRO_VERSION;
#if SCHWAYSTATION_CHD
    sys->valid_extensions = "exe|psexe|cue|iso|m3u|pbp|ecm|ccd|chd";
#else
    sys->valid_extensions = "exe|psexe|cue|iso|m3u|pbp|ecm|ccd";
#endif
    sys->need_fullpath = true;
    sys->block_extract = true;
}

/* L8901: geometry and timing. The rates are the core's exact rationals from
   schway_get_info, divided once here; the display area fills a 4:3 raster at
   every width mode (HOSTS-AND-INTEGRATION section 1, AV fields). */
void retro_get_system_av_info(struct retro_system_av_info *av)
{
    if (av == NULL) {
        return;
    }
    memset(av, 0, sizeof *av);
    if (inst == NULL) {
        return;
    }
    av->geometry.base_width = info.width;
    av->geometry.base_height = info.height;
    av->geometry.max_width = LR_MAX_W;
    av->geometry.max_height = info.region == SCHWAY_REGION_PAL ? LR_MAX_H_PAL : LR_MAX_H_NTSC;
    av->geometry.aspect_ratio = 4.0f / 3.0f;
    av->timing.fps = (double)info.fps_num / (double)info.fps_den;
    av->timing.sample_rate = (double)info.sample_rate_num / (double)info.sample_rate_den;
}

void retro_set_controller_port_device(unsigned port, unsigned device)
{
    if (port >= lr_active_player_count ||
        (device != RETRO_DEVICE_NONE && device != RETRO_DEVICE_JOYPAD &&
         device != RETRO_DEVICE_ANALOG && device != RETRO_DEVICE_MOUSE &&
         device != LR_DEVICE_FLIGHT && device != LR_DEVICE_NEGCON &&
         device != LR_DEVICE_JOGCON && device != RETRO_DEVICE_LIGHTGUN &&
         device != LR_DEVICE_JUSTIFIER)) {
        return;
    }
    if (lr_is_gun_device(device)) {
        unsigned physical_port, socket;
        if (!lr_player_endpoint(port, &physical_port, &socket) || socket != 0u ||
            lr_multitap_enabled[physical_port] != 0u) {
            return;
        }
    }
    lr_controller_devices[port] = device;
    lr_toggle_frames[port] = 0u;
    lr_toggle_latched[port] = 0u;
    lr_mode_pulse_pending[port] =
        device == RETRO_DEVICE_ANALOG && lr_analog_mode == 0u ? 1u : 0u;
}

/* L8939: a power cycle, the only reset this release has. */
void retro_reset(void)
{
    lr_clear_rumble();
    for (unsigned port = 0u; port < LR_PLAYER_LIMIT; port++) {
        lr_mode_pulse_pending[port] =
            lr_controller_devices[port] == RETRO_DEVICE_ANALOG &&
                    lr_analog_mode == 0u
                ? 1u
                : 0u;
        lr_toggle_frames[port] = 0u;
        lr_toggle_latched[port] = 0u;
    }
    if (inst != NULL) {
        (void)schway_reset(inst, SCHWAY_RESET_POWER);
    }
}

/* Sends this frame's pairs, drained from the core, through the batch
   callback, or pair by pair when the frontend registered only the single
   sample callback (HOSTS-AND-INTEGRATION section 1, Frame delivery). */
static void lr_audio(void)
{
    schway_audio io;
    uint32_t i;
    memset(&io, 0, sizeof io);
    io.size = (uint32_t)sizeof io;
    io.samples = samples;
    io.capacity = info.max_audio_frames;
    if (schway_get_audio(inst, &io) != SCHWAY_STATUS_OK || io.written == 0u) {
        return;
    }
    lr_timing_audio_pairs += io.written;
    if (audio_batch_cb != NULL) {
        (void)audio_batch_cb(samples, io.written);
    } else if (audio_cb != NULL) {
        for (i = 0; i < io.written; i++) {
            audio_cb(samples[2u * i], samples[2u * i + 1u]);
        }
    }
}

/* Input options apply live; region selection is read at the next content load. */
static void lr_check_options(void)
{
    bool updated = false;
    if (env_cb != NULL && env_cb(RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE, &updated) && updated) {
        lr_refresh_input_options();
    }
}

/* L8953: one frame. Input is polled once and not yet read. The display area
   is converted into the adapter's buffer and sent with one video call; a
   failed frame sends no video or audio. */
void retro_run(void)
{
    schway_video video;
    schway_run_result result;
    unsigned gun_source;
    schway_status run_status;
    schway_status video_status;
    int converted;

    if (input_poll_cb != NULL) {
        input_poll_cb();
    }
    if (inst == NULL) {
        return;
    }
    lr_check_options();
    gun_source = lr_gun_host_source();
    lr_queue_input(gun_source);
    if (!schway__host_cheats_apply(&lr_cheats, inst)) {
        return;
    }
    memset(&result, 0, sizeof result);
    result.size = (uint32_t)sizeof result;
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_RUN_ERROR) {
        run_status = SCHWAY_STATUS_ERR_ARGUMENT;
    } else {
        run_status = schway_run_frame(inst, &result);
    }
    if (run_status == SCHWAY_STATUS_OK &&
        lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_RUN_STOP) {
        result.stop = SCHWAY_STOP_FAULT;
    }
    /* Apply test-only scanout controls after the guest frame so the retrieved frame observes them. */
    if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_DISPLAY_OFF) {
        (void)lr_test_write(0x1F801814u, 4u, 0x03000001u);
    } else if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_DISPLAY_ON) {
        (void)lr_test_write(0x1F801814u, 4u, 0x03000000u);
    }
#else
    run_status = schway_run_frame(inst, &result);
#endif
    if (run_status != SCHWAY_STATUS_OK) {
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_EXECUTION_ERROR, (uint32_t)run_status);
        return;
    }
    if (result.stop != SCHWAY_STOP_FRAME && result.stop != SCHWAY_STOP_HOOK) {
        /* The host is told the call stopped early. A budget stop still shows
           the scanout it reached and the audio it queued, so the host's frame
           and input accounting stays one call to one frame; a fault leaves
           nothing to deliver. */
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_EXECUTION_STOP, result.stop);
        if (result.stop == SCHWAY_STOP_FAULT) {
            return;
        }
    }
    for (unsigned port = 0u; port < 2u; port++) {
        uint8_t small = (uint8_t)(result.rumble[port] & 0xFFu);
        uint8_t large = (uint8_t)(result.rumble[port] >> 8);
        lr_set_rumble(port, RETRO_RUMBLE_STRONG, (uint16_t)((uint32_t)large * 257u));
        lr_set_rumble(port, RETRO_RUMBLE_WEAK, small != 0u ? UINT16_MAX : 0u);
    }
    memset(&video, 0, sizeof video);
    video.size = (uint32_t)sizeof video;
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_VIDEO_GET_ERROR) {
        video_status = SCHWAY_STATUS_ERR_ARGUMENT;
    } else {
        video_status = schway_get_video(inst, &video);
    }
#else
    video_status = schway_get_video(inst, &video);
#endif
    if (video_status != SCHWAY_STATUS_OK) {
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_VIDEO_RETRIEVE, (uint32_t)video_status);
        return;
    }
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_VIDEO_INVALID) {
        video.width = 0u;
    }
#endif
    if (!schway_host_video_valid(&video) || video.width > LR_MAX_W ||
        video.height > LR_MAX_H_PAL) {
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_VIDEO_VALIDATE, 0u);
        return;
    }
#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
    if (lr_test_diagnostics_mode == LR_TEST_DIAGNOSTICS_VIDEO_CONVERSION_ERROR) {
        converted = 0;
    } else {
        converted = schway_host_xrgb8888_frame(&video, pixels, video.width);
    }
#else
    converted = schway_host_xrgb8888_frame(&video, pixels, video.width);
#endif
    if (!converted) {
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_VIDEO_CONVERT, 0u);
        return;
    }
    if ((video.width != geometry_width || video.height != geometry_height) && env_cb != NULL) {
        struct retro_game_geometry geometry;
        memset(&geometry, 0, sizeof geometry);
        geometry.base_width = video.width;
        geometry.base_height = video.height;
        geometry.max_width = LR_MAX_W;
        geometry.max_height = info.region == SCHWAY_REGION_PAL ? LR_MAX_H_PAL : LR_MAX_H_NTSC;
        geometry.aspect_ratio = 4.0f / 3.0f;
        (void)env_cb(RETRO_ENVIRONMENT_SET_GEOMETRY, &geometry);
    }
    geometry_width = video.width;
    geometry_height = video.height;
    if (video_cb != NULL) {
        video_cb(pixels, video.width, video.height, (size_t)video.width * sizeof pixels[0]);
    }
    lr_audio();
    if (video_cb != NULL) {
        lr_log_frame_diagnostic(video.enabled == 0u ? LR_DIAGNOSTIC_DISPLAY_DISABLED
                                                    : LR_DIAGNOSTIC_VIDEO_DELIVERED,
                                0u);
    } else {
        lr_log_frame_diagnostic(LR_DIAGNOSTIC_VIDEO_CALLBACK_MISSING, 0u);
    }
    lr_poll_throttle();
    lr_log_timing(&result, &video);
}

static void lr_state_put_u16(uint8_t *bytes, uint16_t value)
{
    bytes[0] = (uint8_t)value;
    bytes[1] = (uint8_t)(value >> 8u);
}

static void lr_state_put_u32(uint8_t *bytes, uint32_t value)
{
    bytes[0] = (uint8_t)value;
    bytes[1] = (uint8_t)(value >> 8u);
    bytes[2] = (uint8_t)(value >> 16u);
    bytes[3] = (uint8_t)(value >> 24u);
}

static uint16_t lr_state_get_u16(const uint8_t *bytes)
{
    return (uint16_t)((uint16_t)bytes[0] | ((uint16_t)bytes[1] << 8u));
}

static uint32_t lr_state_get_u32(const uint8_t *bytes)
{
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8u) |
           ((uint32_t)bytes[2] << 16u) | ((uint32_t)bytes[3] << 24u);
}

static int lr_state_zero_bytes(const uint8_t *bytes, size_t size)
{
    for (size_t i = 0u; i < size; i++) {
        if (bytes[i] != 0u) return 0;
    }
    return 1;
}

static uint32_t lr_state_checksum(const uint8_t *bytes, size_t size)
{
    uint32_t crc = UINT32_MAX;
    for (size_t i = 0u; i < size; i++) {
        const uint8_t byte = i >= LR_STATE_CHECKSUM_OFFSET &&
                                     i < LR_STATE_CHECKSUM_OFFSET + sizeof(uint32_t)
                                 ? 0u
                                 : bytes[i];
        crc ^= byte;
        for (unsigned bit = 0u; bit < 8u; bit++) {
            crc = (crc >> 1u) ^ ((0u - (crc & 1u)) & UINT32_C(0xEDB88320));
        }
    }
    return ~crc;
}

static size_t lr_state_serialized_size(void)
{
    const size_t core_size = inst != NULL ? schway_state_size(inst) : 0u;
    const size_t envelope_size = LR_STATE_HEADER_SIZE + SCHWAY_HOST_CHEAT_SERIALIZED_SIZE;
    if (core_size == 0u || core_size > UINT32_MAX ||
        core_size > SIZE_MAX - envelope_size || core_size > UINT32_MAX - envelope_size) {
        return 0u;
    }
    return envelope_size + core_size;
}

static void lr_log_state_rejection(const char *operation, const char *reason)
{
    struct retro_log_callback callback;
    if (env_cb == NULL || operation == NULL || reason == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) && callback.log != NULL) {
        callback.log(RETRO_LOG_WARN, "schwaystation: %s rejected: %s\n", operation, reason);
    }
}

static void lr_log_state_detail_rejection(const char *operation, const char *reason,
                                          const struct schway__state_diagnostic *diagnostic)
{
    struct retro_log_callback callback;
    if (env_cb == NULL || operation == NULL || reason == NULL || diagnostic == NULL ||
        diagnostic->detail == NULL) {
        lr_log_state_rejection(operation, reason);
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) && callback.log != NULL) {
        if (diagnostic->has_frame_bounds != 0u) {
            callback.log(RETRO_LOG_WARN,
                         "schwaystation: %s rejected: %s (detail: %s; ticks=%llu "
                         "frame_end=%llu frame_max=%llu)\n",
                         operation, reason, diagnostic->detail,
                         (unsigned long long)diagnostic->ticks,
                         (unsigned long long)diagnostic->frame_end,
                         (unsigned long long)diagnostic->frame_max);
        } else {
            callback.log(RETRO_LOG_WARN, "schwaystation: %s rejected: %s (detail: %s)\n",
                         operation, reason, diagnostic->detail);
        }
    }
}

static const char *lr_state_envelope_rejection(const uint8_t *bytes, size_t len,
                                                size_t serialized_size, size_t core_size,
                                                size_t cheat_size)
{
    if (inst == NULL) return "no loaded instance";
    if (bytes == NULL) return "null state buffer";
    if (serialized_size == 0u) return "state size unavailable";
    if (len != serialized_size) return "unexpected state length";
    if (len < LR_STATE_HEADER_SIZE) return "truncated state header";
    if (memcmp(bytes, "SCHL", 4u) != 0) return "invalid state magic";
    if (lr_state_get_u16(bytes + 4u) != LR_STATE_VERSION) return "unsupported state version";
    if (lr_state_get_u16(bytes + 6u) != LR_STATE_HEADER_SIZE) return "invalid state header size";
    if (lr_state_get_u32(bytes + 8u) != serialized_size) return "invalid declared state length";
    if (lr_state_get_u32(bytes + 12u) != core_size) return "invalid declared core state length";
    if (lr_state_get_u32(bytes + 16u) != cheat_size) return "invalid declared cheat state length";
    if (!lr_state_zero_bytes(bytes + 24u, LR_STATE_HEADER_SIZE - 24u)) {
        return "nonzero reserved state header bytes";
    }
    if (lr_state_get_u32(bytes + LR_STATE_CHECKSUM_OFFSET) !=
        lr_state_checksum(bytes, serialized_size)) {
        return "state envelope checksum mismatch";
    }
    return NULL;
}

/* L8953-9007: a fixed-size little-endian host envelope saves the canonical
   cheat table beside the unchanged, validated library state. */
size_t retro_serialize_size(void)
{
    return lr_state_serialized_size();
}

bool retro_serialize(void *data, size_t len)
{
    uint8_t *bytes = (uint8_t *)data;
    const size_t serialized_size = lr_state_serialized_size();
    const size_t core_size = inst != NULL ? schway_state_size(inst) : 0u;
    const size_t cheat_size = SCHWAY_HOST_CHEAT_SERIALIZED_SIZE;
    if (inst == NULL || bytes == NULL || serialized_size == 0u || len != serialized_size) {
        lr_log_state_rejection("save state", "invalid buffer or state size");
        return false;
    }
    if (!schway__host_cheats_validate(&lr_cheats)) {
        lr_log_state_rejection("save state", "invalid cheat state");
        return false;
    }

    memset(bytes, 0, LR_STATE_HEADER_SIZE);
    memcpy(bytes, "SCHL", 4u);
    lr_state_put_u16(bytes + 4u, LR_STATE_VERSION);
    lr_state_put_u16(bytes + 6u, LR_STATE_HEADER_SIZE);
    lr_state_put_u32(bytes + 8u, (uint32_t)serialized_size);
    lr_state_put_u32(bytes + 12u, (uint32_t)core_size);
    lr_state_put_u32(bytes + 16u, (uint32_t)cheat_size);
    if (!schway__host_cheats_encode(&lr_cheats, bytes + LR_STATE_HEADER_SIZE, cheat_size)) {
        lr_log_state_rejection("save state", "could not encode cheat state");
        return false;
    }
    schway_status status = schway_save_state(inst, bytes + LR_STATE_HEADER_SIZE + cheat_size,
                                              core_size);
    if (status != SCHWAY_STATUS_OK) {
        lr_log_state_rejection("save state", schway_status_string(status));
        return false;
    }
    lr_state_put_u32(bytes + LR_STATE_CHECKSUM_OFFSET,
                     lr_state_checksum(bytes, serialized_size));
    return true;
}

bool retro_unserialize(const void *data, size_t len)
{
    const uint8_t *bytes = (const uint8_t *)data;
    const size_t serialized_size = lr_state_serialized_size();
    const size_t core_size = inst != NULL ? schway_state_size(inst) : 0u;
    const size_t cheat_size = SCHWAY_HOST_CHEAT_SERIALIZED_SIZE;
    const size_t cheat_offset = LR_STATE_HEADER_SIZE;
    const size_t core_offset = cheat_offset + cheat_size;
    struct schway__state_diagnostic core_diagnostic;
    const char *envelope_rejection = lr_state_envelope_rejection(
        bytes, len, serialized_size, core_size, cheat_size);
    if (envelope_rejection != NULL) {
        lr_log_state_rejection("load state", envelope_rejection);
        return false;
    }

    schway__host_cheats candidate;
    if (!schway__host_cheats_decode(&candidate, bytes + cheat_offset, cheat_size)) {
        lr_log_state_rejection("load state", "invalid cheat state");
        return false;
    }
    schway_status status = schway__state_load_diagnostic(
        inst, bytes + core_offset, core_size, &core_diagnostic, 0u);
    if (status != SCHWAY_STATUS_OK) {
        lr_log_state_detail_rejection("load state", schway_status_string(status),
                                      &core_diagnostic);
        return false;
    }
    lr_cheats = candidate;
    return true;
}

void retro_cheat_reset(void)
{
    schway__host_cheats_reset(&lr_cheats);
}

static size_t lr_cheat_text_size(const char *code)
{
    size_t length = 0u;
    if (code == NULL) {
        return 0u;
    }
    while (length <= SCHWAY_HOST_CHEAT_ENTRY_TEXT_MAX && code[length] != '\0') {
        length++;
    }
    return length;
}

static void lr_log_cheat_rejection(unsigned index)
{
    struct retro_log_callback callback;
    if (env_cb == NULL) {
        return;
    }
    memset(&callback, 0, sizeof callback);
    if (env_cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &callback) && callback.log != NULL) {
        callback.log(RETRO_LOG_WARN,
                     "schwaystation: rejected unsupported or invalid cheat entry %u\n", index);
    }
}

void retro_cheat_set(unsigned index, bool enabled, const char *code)
{
    size_t text_size = lr_cheat_text_size(code);
    if (!schway__host_cheats_replace(&lr_cheats, index, enabled, code, text_size)) {
        lr_log_cheat_rejection(index);
    }
}

/* L9020. NULL boots the test card or an explicitly selected BIOS. A fullpath
   PS-EXE always uses the core's real-MIPS stub. XRGB8888 is requested here
   (L870); the default 0RGB1555 is deprecated. */
bool retro_load_game(const struct retro_game_info *game)
{
    enum retro_pixel_format format = RETRO_PIXEL_FORMAT_XRGB8888;
    uint8_t *exe = NULL;
    size_t exe_size = 0u;
    schway_exe_info exe_info;
    uint8_t *bios = NULL;
    size_t bios_size = 0u;
    schway_disc_image *prepared_discs[LR_DISC_LIMIT] = {NULL};
    unsigned prepared_count = 0u;
    unsigned initial_disc_index = 0u;
    char card_paths[LR_CARD_ENDPOINT_COUNT][LR_CARD_PATH_CAP];
    int have_card_paths = 0;
    int disc_mode = 0;
    int region_overridden = 0;
    int disc_probe_attempted = 0;
    schway_host_disc_probe_status disc_probe_status = SCHWAY_HOST_DISC_PROBE_UNSUPPORTED;
    int fast_boot = lr_option_fast_boot();
    int disc_boot_exe_eligible = 0;
    uint32_t exe_licence_area = SCHWAY_LICENCE_NONE;
    uint32_t disc_licence_area = SCHWAY_LICENCE_NONE;
    uint32_t selected_board;
    char identity_serial[16] = "";

    lr_reset_frame_diagnostic();
    memset(card_paths, 0, sizeof card_paths);

    lr_acquire_rumble();
    lr_refresh_input_options();

    if (game != NULL) {
        if (lr_is_exe_path(game->path)) {
            exe = lr_read_exe(game->path, &exe_size);
            if (exe == NULL) {
                lr_log_load_failure("PS-X EXE could not be read");
                return false;
            }
            memset(&exe_info, 0, sizeof exe_info);
            exe_info.size = (uint32_t)sizeof exe_info;
            if (schway_probe_exe(exe, exe_size, &exe_info) != SCHWAY_STATUS_OK) {
                lr_log_load_failure("PS-X EXE is invalid");
                free(exe);
                return false;
            }
            exe_licence_area = exe_info.licence_area;
            have_card_paths = lr_card_paths_for_game(game, card_paths);
        } else if (lr_disc_path_supported(game->path)) {
            const char *bios_name = lr_option_bios();
            if (strcmp(bios_name, "none") == 0) {
                bios_name = "openbios-fast.bin";
            }
            bios = lr_read_bios(bios_name, &bios_size);
            if (bios == NULL) {
                lr_log_load_failure("BIOS image could not be read");
                return false;
            }
            if (!lr_disc_open_set(game->path, prepared_discs, &prepared_count)) {
                free(bios);
                lr_disc_close_set(prepared_discs, prepared_count);
                return false;
            }
            have_card_paths = lr_card_paths_for_game(game, card_paths);
            disc_mode = 1;
            if (lr_disc_initial_valid != 0 &&
                lr_disc_initial_index < prepared_count &&
                prepared_discs[lr_disc_initial_index] != NULL) {
                const char *initial_path = schway_disc_image_path(
                    prepared_discs[lr_disc_initial_index], 0u);
                if (initial_path != NULL &&
                    strcmp(initial_path, lr_disc_initial_path) == 0) {
                    initial_disc_index = lr_disc_initial_index;
                }
            }
        } else {
            return false;
        }
    } else {
        const char *bios_name = lr_option_bios();
        if (strcmp(bios_name, "none") != 0) {
            bios = lr_read_bios(bios_name, &bios_size);
            if (bios == NULL) {
                lr_log_load_failure("BIOS image could not be read");
                return false;
            }
        }
    }
    if (disc_mode && game != NULL && game->path != NULL) {
        schway_host_disc_probe identity;
        const char *probe_path = initial_disc_index < prepared_count &&
                                     prepared_discs[initial_disc_index] != NULL
                                     ? schway_disc_image_path(
                                           prepared_discs[initial_disc_index], 0u)
                                     : game->path;
        memset(&identity, 0, sizeof identity);
        if (probe_path != NULL) {
            disc_probe_attempted = 1;
            disc_probe_status = schway__disc_probe_region(probe_path, &identity);
        }
        if (disc_probe_attempted != 0 &&
            disc_probe_status == SCHWAY_HOST_DISC_PROBE_OK) {
            memcpy(identity_serial, identity.serial, sizeof identity_serial);
            identity_serial[sizeof identity_serial - 1u] = '\0';
            disc_licence_area = identity.licence_area;
            if (identity.exe_bytes != NULL && identity.exe_size != 0u) {
                schway_exe_info identity_exe;
                memset(&identity_exe, 0, sizeof identity_exe);
                identity_exe.size = (uint32_t)sizeof identity_exe;
                if (schway_probe_exe(identity.exe_bytes, identity.exe_size,
                                     &identity_exe) == SCHWAY_STATUS_OK) {
                    exe_licence_area = identity_exe.licence_area;
                    disc_boot_exe_eligible = 1;
                }
            }
            schway__disc_probe_dispose(&identity);
        }
    }
    /* Fast mode is a BIOS-shell shortcut for bootable discs. Fullpath
       PS-EXEs retain their BIOS-free stub path under full/default mode. */
    if (fast_boot && (game == NULL || disc_mode == 0 ||
                      disc_boot_exe_eligible == 0)) {
        free(exe);
        free(bios);
        lr_disc_close_set(prepared_discs, prepared_count);
        return false;
    }
    schway__region_resolution region_resolution = schway__region_resolve(
        identity_serial, disc_licence_area, exe_licence_area);
    uint32_t selected_region = lr_option_region(region_resolution.region,
                                                &region_overridden);
    selected_board = lr_option_board();
    lr_log_region_disagreement(&region_resolution, selected_region);
    if (env_cb == NULL || !env_cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &format)) {
        free(exe);
        free(bios);
        lr_disc_close_set(prepared_discs, prepared_count);
        return false;
    }
    if (!lr_create(selected_region, selected_board,
                   disc_mode != 0 ? SCHWAY_PROFILE_CD_LICENSED : 0u,
                   fast_boot && disc_mode)) {
        free(exe);
        free(bios);
        lr_disc_close_set(prepared_discs, prepared_count);
        return false;
    }
    if (disc_mode) {
        schway_status status = schway_load_bios(inst, bios, bios_size);
        free(bios);
        if (status != SCHWAY_STATUS_OK) {
            lr_disc_close_set(prepared_discs, prepared_count);
            lr_unload();
            return false;
        }
        lr_disc_count = prepared_count;
        prepared_count = 0u;
        for (unsigned i = 0u; i < lr_disc_count; i++) {
            lr_discs[i] = prepared_discs[i];
            prepared_discs[i] = NULL;
        }
        lr_disc_initial_valid = 0;
        lr_disc_initial_path[0] = '\0';
        lr_disc_index = initial_disc_index;
        schway_disc initial_disc;
        if (!lr_disc_make_descriptor(initial_disc_index, &initial_disc) ||
            schway_open_disc(inst, &initial_disc) != SCHWAY_STATUS_OK) {
            lr_unload();
            return false;
        }
    } else if (game != NULL) {
        schway_status status = schway_load_exe(inst, exe, exe_size);
        free(exe);
        if (status != SCHWAY_STATUS_OK) {
            lr_unload();
            return false;
        }
    } else if (bios != NULL) {
        schway_status status = schway_load_bios(inst, bios, bios_size);
        free(bios);
        if (status != SCHWAY_STATUS_OK) {
            lr_unload();
            return false;
        }
    }
    lr_disc_close_set(prepared_discs, prepared_count);
    if (have_card_paths) {
        const char *card_path_views[LR_CARD_ENDPOINT_COUNT];
        for (unsigned endpoint = 0u; endpoint < LR_CARD_ENDPOINT_COUNT; endpoint++) {
            card_path_views[endpoint] = card_paths[endpoint];
        }
        lr_card_sockets_load(card_path_views);
    }
    lr_apply_multitap_options();
    lr_memory_map_register();
    {
        unsigned level = LR_PERFORMANCE_LEVEL;
        (void)env_cb(RETRO_ENVIRONMENT_SET_PERFORMANCE_LEVEL, &level);
    }
    lr_log_content_profile(selected_region,
                           lr_region_source(&region_resolution, region_overridden),
                           disc_probe_attempted == 0 ? "not-attempted" :
                               disc_probe_status == SCHWAY_HOST_DISC_PROBE_OK ? "ok" : "failed",
                           selected_board);
    return true;
}

bool retro_load_game_special(unsigned game_type, const struct retro_game_info *game,
                             size_t num_info)
{
    (void)game_type;
    (void)game;
    (void)num_info;
    return false;
}

/* L9057: the instance goes with the game. */
void retro_unload_game(void)
{
    lr_unload();
}

/* L9071, values L443-444: from the loaded profile. */
unsigned retro_get_region(void)
{
    return info.region == SCHWAY_REGION_PAL ? RETRO_REGION_PAL : RETRO_REGION_NTSC;
}

static int lr_memory_span(unsigned id, schway_span *span)
{
    uint32_t memory;
    if (inst == NULL || span == NULL) {
        return 0;
    }
    if (id == RETRO_MEMORY_SAVE_RAM) {
        memory = SCHWAY_MEMORY_CARD1;
    } else if (id == RETRO_MEMORY_SYSTEM_RAM) {
        memory = SCHWAY_MEMORY_RAM;
    } else {
        return 0;
    }
    return schway_get_memory(inst, memory, span) == SCHWAY_STATUS_OK;
}

/* L9085: frontend SAVE_RAM is card 1; the system memory API reports main RAM. */
void *retro_get_memory_data(unsigned id)
{
    schway_span span;
    return lr_memory_span(id, &span) ? lr_memory_mutable_pointer(span.data) : NULL;
}

size_t retro_get_memory_size(unsigned id)
{
    schway_span span;
    return lr_memory_span(id, &span) ? span.size : 0u;
}

#if defined(SCHWAYSTATION_LIBRETRO_TESTING)
SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV schway__libretro_test_alloc_reset(void)
{
    lr_test_alloc_count = 0u;
    lr_test_free_count = 0u;
}

SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV
schway__libretro_test_alloc_counts(uint32_t *allocs, uint32_t *frees)
{
    if (allocs != NULL) {
        *allocs = lr_test_alloc_count;
    }
    if (frees != NULL) {
        *frees = lr_test_free_count;
    }
}

SCHWAYSTATION_TEST_EXPORT const uint8_t *RETRO_CALLCONV
schway__libretro_test_card2_data(size_t *size)
{
    schway_span card;
    if (size != NULL) {
        *size = 0u;
    }
    if (inst == NULL || schway_get_memory(inst, SCHWAY_MEMORY_CARD2, &card) != SCHWAY_STATUS_OK ||
        card.size != SCHWAY_MEMCARD_SIZE) {
        return NULL;
    }
    if (size != NULL) {
        *size = card.size;
    }
    return (const uint8_t *)card.data;
}

SCHWAYSTATION_TEST_EXPORT const char *RETRO_CALLCONV schway__libretro_test_card2_path(void)
{
    return lr_card_paths[4u][0] != '\0' ? lr_card_paths[4u] : NULL;
}

SCHWAYSTATION_TEST_EXPORT const uint8_t *RETRO_CALLCONV
schway__libretro_test_card_socket(unsigned port, unsigned socket, size_t *size,
                                  uint64_t *generation, uint64_t *saved_generation,
                                  const char **path)
{
    schway_span card;
    uint64_t current_generation;
    unsigned endpoint;
    if (size != NULL) *size = 0u;
    if (generation != NULL) *generation = 0u;
    if (saved_generation != NULL) *saved_generation = 0u;
    if (path != NULL) *path = NULL;
    if (inst == NULL || schway_get_memcard(inst, port, socket, &card) != SCHWAY_STATUS_OK ||
        card.size != SCHWAY_MEMCARD_SIZE ||
        schway_memcard_socket_generation(inst, port, socket, &current_generation) !=
            SCHWAY_STATUS_OK) {
        return NULL;
    }
    if (size != NULL) *size = card.size;
    if (generation != NULL) *generation = current_generation;
    endpoint = (port - 1u) * 4u + socket - 1u;
    if (saved_generation != NULL) *saved_generation = lr_card_saved_generations[endpoint];
    if (path != NULL && lr_card_paths[endpoint][0] != '\0') *path = lr_card_paths[endpoint];
    return (const uint8_t *)card.data;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_write_card_socket(unsigned port, unsigned socket, uint8_t value)
{
    uint32_t endpoint;
    schway_span card;
    if (inst == NULL || port < 1u || port > 2u || socket < 1u || socket > 4u ||
        schway_get_memcard(inst, port, socket, &card) != SCHWAY_STATUS_OK ||
        card.size != SCHWAY_MEMCARD_SIZE) {
        return 0;
    }
    endpoint = (port - 1u) * 4u + socket - 1u;
    if (inst->card.slot[endpoint].generation == UINT64_MAX) return 0;
    inst->card.slot[endpoint].bytes[128u] = value;
    inst->card.slot[endpoint].generation++;
    return 1;
}

SCHWAYSTATION_TEST_EXPORT void RETRO_CALLCONV schway__libretro_test_flush_cards(void)
{
    lr_cards_flush();
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_lifecycle(unsigned endpoint, const char **path,
                                     uint64_t *saved_generation)
{
    if (path != NULL) {
        *path = endpoint < LR_CARD_ENDPOINT_COUNT && lr_card_paths[endpoint][0] != '\0'
                    ? lr_card_paths[endpoint]
                    : NULL;
    }
    if (saved_generation != NULL) {
        *saved_generation = endpoint < LR_CARD_ENDPOINT_COUNT
                                ? lr_card_saved_generations[endpoint]
                                : 0u;
    }
    return endpoint < LR_CARD_ENDPOINT_COUNT;
}

static int lr_test_write(uint32_t address, uint32_t width, uint32_t value)
{
    uint32_t cycles = 0u;
    return inst != NULL && schway__bus_write(inst, address, width, value, &cycles) == 0u;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_diagnostics_mode(unsigned mode)
{
    if (mode > LR_TEST_DIAGNOSTICS_DISPLAY_ON || inst == NULL) {
        return 0;
    }
    lr_test_diagnostics_mode = mode;
    return 1;
}

static int lr_test_read(uint32_t address, uint32_t width, uint32_t *value)
{
    uint32_t cycles = 0u;
    return inst != NULL && schway__bus_read(inst, address, width, value, &cycles) == 0u;
}

static void lr_test_advance(uint64_t tick)
{
    inst->ticks = tick;
    schway__sched_sync(inst);
    schway__sched_run(inst);
    schway__spu_catch_up(inst, inst->ticks);
}

static int lr_test_exchange(uint8_t sent, unsigned port, int ack, uint8_t *received)
{
    uint32_t value = 0u;
    uint64_t start = inst->ticks;
    uint32_t port_bit = port == 0u ? 0u : 0x2000u;
    if (!lr_test_write(0x1F801040u, 1u, sent)) {
        return 0;
    }
    lr_test_advance(start + 1088u);
    if (!lr_test_read(0x1F801040u, 1u, &value)) {
        return 0;
    }
    *received = (uint8_t)value;
    if (ack) {
        lr_test_advance(start + 1426u);
        if (!lr_test_write(0x1F801070u, 4u, 0u) ||
            !lr_test_write(0x1F80104Au, 2u, 0x1013u | port_bit)) {
            return 0;
        }
        lr_test_advance(start + 1494u);
        return lr_test_write(0x1F80104Au, 2u, 0x1003u | port_bit);
    }
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_read_begin(unsigned port)
{
    uint8_t received;
    uint32_t port_bit = port == 0u ? 0u : 0x2000u;
    if (inst == NULL || port >= 2u ||
        !lr_test_write(0x1F801048u, 2u, 0x000Cu) ||
        !lr_test_write(0x1F80104Eu, 2u, 0x0088u) ||
        !lr_test_write(0x1F80104Au, 2u, 0x1003u | port_bit) ||
        !lr_test_exchange(0x81u, port, 1, &received) || received != 0xFFu ||
        !lr_test_exchange(0x52u, port, 1, &received) || received != 0x08u) {
        return 0;
    }
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_card_read_byte(unsigned port, uint8_t sent, int ack,
                                     uint8_t *received)
{
    return inst != NULL && port < 2u && received != NULL &&
           lr_test_exchange(sent, port, ack, received);
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_poll_endpoint(unsigned port, unsigned socket, uint16_t *buttons)
{
    uint8_t address_reply, id_reply, marker_reply, low_reply, high_reply;
    uint32_t port_bit = port == 0u ? 0u : 0x2000u;
    if (inst == NULL || buttons == NULL || port >= 2u || socket >= 4u ||
        (socket != 0u && inst->pad.multitap[port] == 0u)) {
        return 0;
    }
    if (!lr_test_write(0x1F801048u, 2u, 0x000Cu) ||
        !lr_test_write(0x1F80104Eu, 2u, 0x0088u) ||
        !lr_test_write(0x1F80104Au, 2u, 0x1003u | port_bit)) {
        return 0;
    }
    if (!lr_test_exchange((uint8_t)(socket + 1u), port, 1, &address_reply)) {
        return 0;
    }
    if (!lr_test_exchange(0x42u, port, 1, &id_reply) ||
        !lr_test_exchange(0u, port, 1, &marker_reply) ||
        !lr_test_exchange(0u, port, 1, &low_reply) ||
        !lr_test_exchange(0u, port, 0, &high_reply)) {
        return 0;
    }
    if (address_reply != 0xFFu || (id_reply != 0x41u && id_reply != 0x73u) ||
        marker_reply != 0x5Au) {
        return 0;
    }
    *buttons = (uint16_t)((uint16_t)low_reply | (uint16_t)((uint16_t)high_reply << 8));
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_poll_bytes(unsigned port, unsigned socket, uint8_t *reply,
                                 size_t capacity, size_t *written)
{
    uint8_t received;
    unsigned endpoint;
    unsigned payload_size;
    size_t count = 0u;
    if (written != NULL) {
        *written = 0u;
    }
    if (inst == NULL || reply == NULL || written == NULL || port >= 2u || socket >= 4u ||
        (socket != 0u && inst->pad.multitap[port] == 0u)) {
        return 0;
    }
    endpoint = socket == 0u ? port : (port == 0u ? socket + 1u : socket + 4u);
    switch (inst->pad.device[endpoint]) {
    case SCHWAY_INPUT_DEVICE_MOUSE:
        payload_size = 4u;
        break;
    case SCHWAY_INPUT_DEVICE_JUSTIFIER:
        payload_size = 2u;
        break;
    case SCHWAY_INPUT_DEVICE_GUNCON:
    case SCHWAY_INPUT_DEVICE_NEGCON:
    case SCHWAY_INPUT_DEVICE_JOGCON:
    case SCHWAY_INPUT_DEVICE_DUAL_ANALOG_FLIGHT:
        payload_size = 6u;
        break;
    default:
        return 0;
    }
    if (capacity < 3u + payload_size ||
        !lr_test_write(0x1F801048u, 2u, 0x000Cu) ||
        !lr_test_write(0x1F80104Eu, 2u, 0x0088u) ||
        !lr_test_write(0x1F80104Au, 2u, 0x1003u | (port == 0u ? 0u : 0x2000u))) {
        return 0;
    }
    if (!lr_test_exchange((uint8_t)(socket + 1u), port, 1, &received)) {
        return 0;
    }
    reply[count++] = received;
    if (!lr_test_exchange(0x42u, port, 1, &received)) {
        return 0;
    }
    reply[count++] = received;
    if (!lr_test_exchange(0u, port, 1, &received)) {
        return 0;
    }
    reply[count++] = received;
    for (unsigned i = 0u; i < payload_size; i++) {
        if (!lr_test_exchange(0u, port, i + 1u < payload_size, &received)) {
            return 0;
        }
        reply[count++] = received;
    }
    *written = count;
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_gun_input(unsigned port, schway_gun_input *out)
{
    if (inst == NULL || port >= 2u || out == NULL) {
        return 0;
    }
    *out = inst->pad.gun_input[port];
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV
schway__libretro_test_gun_sensor(unsigned port, unsigned *armed, unsigned *consumed)
{
    if (inst == NULL || port >= 2u || armed == NULL || consumed == NULL) {
        return 0;
    }
    *armed = inst->gpu.gun_sensor[port].armed;
    *consumed = inst->gpu.gun_sensor[port].consumed;
    return 1;
}

SCHWAYSTATION_TEST_EXPORT int RETRO_CALLCONV schway__libretro_test_fill_gun_frame(void)
{
    if (inst == NULL) {
        return 0;
    }
    /* GP1 sets a 320x240 scan window; GP0 fills it bright
       (.planning/preparation/PSX-GPU-AND-GTE.md §2.4). */
    return lr_test_write(0x1F801814u, 4u, 0x06A00000u) &&
           lr_test_write(0x1F801814u, 4u, 0x0703C000u) &&
           lr_test_write(0x1F801814u, 4u, 0x05000000u) &&
           lr_test_write(0x1F801814u, 4u, 0x08000001u) &&
           lr_test_write(0x1F801814u, 4u, 0x03000000u) &&
           lr_test_write(0x1F801810u, 4u, 0x02FFFFFFu) &&
           lr_test_write(0x1F801810u, 4u, 0u) &&
           lr_test_write(0x1F801810u, 4u, (240u << 16) | 320u);
}
#undef SCHWAYSTATION_TEST_EXPORT
#endif
