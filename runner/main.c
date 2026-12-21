/* schwaystation-run: the headless runner.
 *
 *   schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --frames N [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--png N:FILE]
 *   schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bench N [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--png N:FILE]
 *   schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE [--frames N] [--tty]
 *                     [--cheat CODE ...] [--hash] [--hash-audio] [--hash-state]
 *   schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE --disc FILE [--boot full|fast]
 *                     [--patch FILE [--patch-source-sha256 HEX]] [--frames N] [--stop-on mailbox] [--inputs FILE]
 *                     [--cheat CODE ...] [--hash] [--hash-audio]
 *   schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --exe FILE [--frames N] [--tty]
 *                     [--stop-on mailbox] [--trace first-fault] [--no-stop-on-fault] [--hash]
 *                     [--cheat CODE ...] [--hash-audio] [--hash-state]
 *   schwaystation-run --probe FILE
 *   schwaystation-run --help | --version
 *
 * A frame run without --bios, --exe or --disc shows the built-in test card. With
 * --hash the runner prints, after the last frame:
 *
 *   frame <N> sha256 <64 lowercase hex digits>
 *
 * The hash is SHA-256 over the video metadata as 13 little-endian u32 words
 * (field, interlaced, vres, hres, dot_div, region, x1, y1, start_x, start_y,
 * enabled, rgb24, bpp), then the display rows top to bottom, each pixel as a
 * little-endian u16 (RGB555) or packed RGB byte triples (RGB24), with no
 * padding (ARCHITECTURE section 7), so it does not depend on host byte order.
 *
 * --hash-state prints, after the frame line and every other line, the SHA-256 of the saved state
 * without its 24-byte header:
 *
 *   state sha256 <64 lowercase hex digits>
 *
 * --hash-vram prints the SHA-256 of all 1024x512 VRAM words after clearing bit 15 and serializing
 * each word low byte first, in row-major order:
 *
 *   vram sha256 <64 lowercase hex digits>
 *
 * With no picture beyond the test card a frame hash cannot show what the CPU, the GTE, DMA or the
 * timers did; the state hash can, and it is the same on every platform.
 *
 * --hash-audio prints one SHA-256 over every drained left/right sample, serialized as signed
 * 16-bit little-endian values with no padding, through the last frame that ran.
 *
 * --png N:FILE writes frame N (1 <= N <= --frames) to FILE as an 8-bit RGB
 * PNG, each pixel converted by the shared XRGB8888 converter with the X byte
 * dropped. A file that cannot be written in full is removed.
 *
 * --bench N runs N frames as --frames N does, times each schway_run_frame
 * with the runner's monotonic clock and prints the report described in
 * bench.h. The core reads no clock.
 *
 * --exe FILE loads a PS-EXE into the instance and runs it, 600 frames when
 * neither --frames nor --bench is given. --tty sets the profile's debug-port
 * flag and prints the guest's text, one "tty <line>" per line.
 *
 * --bios FILE loads an exactly 524288-byte BIOS image into the instance before
 * reset. It prints the copied image's SHA-256 and digest-table flags, then runs
 * it for 600 frames by default. Its file name does not determine recognition.
 *
 * --disc FILE attaches a cue sheet, ISO image or m3u playlist before the first
 * BIOS frame. --patch FILE validates and overlays one supported patch before
 * the first frame. PPF requires --patch-source-sha256; BPS uses its CRC checks.
 * The source image stays unchanged and the provider lives until the instance
 * is destroyed.
 *
 * --probe FILE prints the identity of a PS-EXE (probe.h) and runs nothing: no
 * instance is made and no frame runs. It is valid only alone.
 *
 * With --tty a guest can end the run through the exit port: byte 00h is
 * status 0, any other byte prints "exit code=0x<hh>" and is status 6.
 *
 * --stop-on mailbox reads the fixture mailbox after every frame (mailbox.h)
 * and ends the run when it reports done (status 0) or fault (status 6); a run
 * that reaches the frame cap with neither prints "hang frames=<N> pc=0x<pc>"
 * and is status 8.
 *
 * An --exe run stops at the program's first fault (--no-stop-on-fault turns that off): it prints
 * "fault frame=<N> line=<L> dot=<D> pc=0x<pc> op=0x<op> addr=0x<addr> width=<W> dev=<device>
 * kind=<kind>" and is status 7; with --no-stop-on-fault the run goes on, prints that line at the end
 * if the program made a fault, and keeps its own status. For --exe, --trace first-fault prints the last
 * 4,096 trace records, oldest first, after a fault line or mailbox hang. For a BIOS-disc run with an
 * explicit --frames cap, it prints the tail at that cap. Early completion does not print a cap tail.
 * Records use twelve tab-separated fields (trace.h). --trace iohist instead aggregates the ring into
 * one count line per (device, register address) pair and a records trailer, for a frame-bounded
 * BIOS-disc run only; it prints no pc, opcode, value or line field. --trace iohist-cumulative drains
 * the ring once per frame into a whole-run accumulator plus a bounded GPU register-value table, so
 * its records trailer is not capped at 4096; it is also legal only for a frame-bounded BIOS-disc run.
 * An --exe run that ends with a
 * non-zero count of accesses to devices that are not built prints one
 * "unbuilt dev=<device> n=<count> last_pc=0x<pc>" line.
 *
 * SIGINT or SIGTERM ends the run after the frame in progress: what was asked
 * is printed for the frames that ran, and the status is 0.
 *
 * --version prints the library's version and the Git revision the build was
 * configured from, or "unknown" when it was configured outside a Git
 * checkout. docs/runner.md describes all of this for users.
 *
 * Exit statuses are listed in exit_status.h and printed by --help.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>

#include "bench.h"
#include "cards.h"
#include "cheats.h"
#include "clock.h"
#include "dat_inventory.h"
#include "disc_image.h"
#include "disc_probe.h"
#include "exit_status.h"
#include "frame_hash.h"
#include "import.h"
#include "inputs.h"
#include "mailbox.h"
#include "movie.h"
#include "png.h"
#include "probe.h"
#include "region.h"
#include "revision.h"
#include "rss.h"
#include "save_game_identity.h"
#include "schwaystation.h"
#include "sha256.h"
#include "stop.h"
#include "trace.h"
#include "tty.h"
#include "xrgb8888.h"

#ifdef SCHWAY_RUN_TEST_HOOKS
#include "internal.h"
#endif

/* The tests build a second runner with SCHWAY_RUN_RAISE_AT=N, which raises
   SIGTERM from inside frame N, to show the stop is clean. The installed
   runner has no such hook. */
#ifdef SCHWAY_RUN_RAISE_AT
#include <signal.h>
#endif

#define FRAMES_MAX 1000000u
#define EXE_FRAMES_DEFAULT 600u /* an --exe run that gives no frame count */
#define TTY_LINE_MAX 4096u      /* a longer line is printed in pieces */
#define RUNNER_STATE_MAX_BYTES (4u * 1024u * 1024u) /* the largest state file a load reads */

/* The allocator the runner hands the core: the C library's malloc and free. */
static void *run_alloc(void *user, size_t size)
{
    (void)user;
    return malloc(size);
}

static void run_free(void *user, void *ptr, size_t size)
{
    (void)user;
    (void)size;
    free(ptr);
}

static const char synopsis[] =
    "usage: schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --frames N [--inputs FILE] [--import-pjm FILE] [--import-bk2 FILE] [--record-movie FILE] [--replay-movie FILE] [--save-dir DIR] [--multitap-port1 enabled|disabled] [--multitap-port2 enabled|disabled] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--png N:FILE] [--state-at-frame N:FILE] [--load-state FILE] [--input-display]\n"
    "       schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bench N [--timing] [--inputs FILE] [--import-pjm FILE] [--import-bk2 FILE] [--record-movie FILE] [--replay-movie FILE] [--save-dir DIR] [--multitap-port1 enabled|disabled] [--multitap-port2 enabled|disabled] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-vram] [--png N:FILE] [--state-at-frame N:FILE]\n";

static const char synopsis_rest[] =
    "       schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE [--frames N | --bench N] [--tty]\n"
    "                         [--multitap-port1 enabled|disabled] [--multitap-port2 enabled|disabled]\n"
    "                         [--cheat CODE ...] [--hash] [--hash-audio] [--hash-state]\n"
    "       schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --bios FILE --disc FILE [--boot full|fast]\n"
    "                         [--patch FILE [--patch-source-sha256 HEX]] [--frames N | --bench N] [--tty]\n"
    "                         [--stop-on mailbox] [--inputs FILE] [--import-pjm FILE] [--import-bk2 FILE] [--multitap-port1 enabled|disabled] [--multitap-port2 enabled|disabled] [--cheat CODE ...]\n"
    "                         [--hash] [--hash-audio]\n"
    "       schwaystation-run [--machine BOARD] [--region auto|ntsc-u|ntsc-j|pal] --exe FILE [--frames N] [--tty]\n"
    "                         [--stop-on mailbox] [--trace first-fault] [--no-stop-on-fault]\n"
    "                         [--inputs FILE] [--import-pjm FILE] [--import-bk2 FILE] [--save-dir DIR] [--memcard-names basename|serial]\n"
    "                         [--multitap-port1 enabled|disabled] [--multitap-port2 enabled|disabled]\n"
    "                         [--serial SERIAL] [--cheat CODE ...] [--hash] [--hash-audio] [--hash-state]\n"
    "                         [--state-at-frame N:FILE] [--load-state FILE] [--input-display]\n"
    "       schwaystation-run --probe FILE [--metadata-ledger CSV --metadata-dat DAT]\n"
    "       schwaystation-run --library-inventory DAT [--library-inventory-output FILE] [--library-evidence FILE]\n"
    "       schwaystation-run --help | --version\n";

/* The option descriptions are a second constant so neither literal exceeds the
   smallest ISO C99 translation limit. */
static const char synopsis_options[] =
    "  --machine NAME     pu7, pu8-early, pu8-late, pu18, pu20, pu22, pu23, pm41 or pm41-2\n"
    "  --region NAME      auto (default), ntsc-u, ntsc-j or pal\n"
    "  --frames N         run N frames (1 <= N <= 1000000)\n"
    "  --bench N          run N frames and report the time per frame\n"
    "  --timing           with --bench, append emulated ticks per frame, emulated microseconds per frame\n"
    "                    and effective speed against the core's frame-rate rational; needs --bench\n"
    "  --hash             print the SHA-256 of the last frame\n"
    "  --hash-audio      print the SHA-256 of the native PCM stream through the last frame\n"
    "  --hash-vram        print the SHA-256 of row-major little-endian VRAM RGB555 with bit 15 cleared\n"
    "  --hash-state       print the SHA-256 of the saved machine state\n"
    "  --inputs FILE     apply a validated controller script before each frame latch\n"
    "                    records may also use 'N lid=open', 'N disc=INDEX', 'N lid=closed'\n"
    "  --import-pjm FILE  import a PSXjin movie's per-frame schedule as the input source\n"
    "  --import-bk2 FILE  import a BizHawk BK2 movie's Input Log as the input source\n"
    "  --record-movie FILE  write this run's input schedule, identities and hashes as a movie\n"
    "  --replay-movie FILE  replay a recorded movie and refuse unless identities and hashes match\n"
    "  --input-display    print one line when the effective controller, lid or disc state changes\n"
    "  --multitap-portN MODE  enable or disable the four-device tap on physical port N (default disabled)\n"
    "  --save-dir DIR    import and save memory cards in this existing directory\n"
    "  --memcard-names MODE  basename (default) or serial; serial derives from an EXE or first disc member\n"
    "  --serial SERIAL   preserve this literal card basename as a compatibility override\n"
    "  --cheat CODE      apply one bounded GameShark write at each frame start; may be repeated\n"
    "  --png N:FILE       write frame N to FILE as a PNG (1 <= N <= --frames)\n"
    "  --state-at-frame N:FILE  write one ordinary state after frame N (needs --save-dir)\n"
    "  --load-state FILE  load one state before the run starts and continue after its saved frame\n"
    "                    (needs an explicit --frames and --save-dir; not with --bench or --probe)\n"
    "  --bios FILE        load an exactly 524288-byte BIOS image and report its identity\n"
    "  --disc FILE        attach a cue sheet, ISO image or m3u playlist (needs --bios)\n"
    "  --boot MODE        full (default) or fast for eligible BIOS-backed discs\n"
    "  --patch FILE       apply one validated PPF1/2/3 or BPS overlay (needs --disc; no --bench)\n"
    "  --patch-source-sha256 HEX  bind PPF to the whole raw source image; optional for BPS\n"
    "  --exe FILE         load a PS-EXE and run it (600 frames unless --frames or --bench)\n"
    "  --tty              print guest text as tty lines; needs --exe or --bios\n"
    "  --stop-on mailbox  end the run when the program's mailbox says done or fault; needs --exe or --disc\n"
    "  --trace first-fault|iohist|iohist-cumulative  bounded tail, ring histogram or whole-run histogram (BIOS-disc: --frames)\n"
    "  --no-stop-on-fault   keep running after the program's first fault; needs --exe\n"
    "  --probe FILE       print PS-EXE or disc metadata; runs nothing\n"
    "  --metadata-ledger CSV and --metadata-dat DAT  reveal identity only on exact match\n"
    "  --library-inventory DAT  count DAT game occurrences; inventory is not playability evidence\n"
    "  --library-inventory-output FILE  write a private per-occurrence report\n"
    "  --library-evidence FILE  attach exact-occurrence evidence to the report\n"
    "  --help             print this text and the exit statuses\n"
    "  --version          print the version\n";

static void runner_print_synopsis(FILE *stream)
{
    fputs(synopsis, stream);
    fputs(synopsis_rest, stream);
    fputs(synopsis_options, stream);
}

static int usage(const char *why)
{
    fprintf(stderr, "schwaystation-run: %s\n", why);
    runner_print_synopsis(stderr);
    return SCHWAY__EXIT_USAGE;
}

/* Read one exact-size BIOS image. The extra-byte probe bounds memory even for
   a hostile file and distinguishes a valid 512 KiB image from a longer one. */
static uint8_t *runner_read_bios_file(const char *path)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL) {
        schway__refuse_file(path, "cannot open");
        return NULL;
    }
    uint8_t *bytes = (uint8_t *)malloc(SCHWAY_BIOS_SIZE);
    if (bytes == NULL) {
        (void)fclose(file);
        fprintf(stderr, "schwaystation-run: out of memory\n");
        return NULL;
    }
    size_t count = fread(bytes, 1u, SCHWAY_BIOS_SIZE, file);
    int read_error = ferror(file);
    int extra = EOF;
    if (count == SCHWAY_BIOS_SIZE && !read_error) {
        extra = fgetc(file);
        read_error = ferror(file);
    }
    if (fclose(file) != 0) {
        read_error = 1;
    }
    if (read_error) {
        schway__refuse_file(path, "cannot read");
        free(bytes);
        return NULL;
    }
    if (count != SCHWAY_BIOS_SIZE || extra != EOF) {
        schway__refuse_file(path, "BIOS must be exactly 524288 bytes");
        free(bytes);
        return NULL;
    }
    return bytes;
}

static const char *runner_bios_status_name(uint32_t status)
{
    return status == SCHWAY_BIOS_STATUS_RECOGNIZED ? "recognized" : "unknown";
}

static const char *runner_bios_region_name(uint32_t region)
{
    switch (region) {
    case SCHWAY_REGION_NTSC_U:
        return "ntsc-u";
    case SCHWAY_REGION_NTSC_J:
        return "ntsc-j";
    case SCHWAY_REGION_PAL:
        return "pal";
    case SCHWAY_BIOS_REGION_ANY:
        return "any";
    default:
        return "unknown";
    }
}

static const char *runner_region_name(uint32_t region)
{
    switch (region) {
    case SCHWAY_REGION_NTSC_J: return "ntsc-j";
    case SCHWAY_REGION_NTSC_U: return "ntsc-u";
    case SCHWAY_REGION_PAL: return "pal";
    default: return "unknown";
    }
}

static const char *runner_region_hint_name(uint32_t region)
{
    return region != 0u ? runner_region_name(region) : "none";
}

static const char *runner_bios_flags_name(uint32_t flags)
{
    if (flags == (SCHWAY_BIOS_INFO_LOADED | SCHWAY_BIOS_INFO_RECOGNIZED)) {
        return "loaded,recognized";
    }
    if (flags == SCHWAY_BIOS_INFO_LOADED) {
        return "loaded";
    }
    return "none";
}

static int runner_print_bios_info(const schway *inst)
{
    schway_bios_info info;
    memset(&info, 0, sizeof info);
    info.size = (uint32_t)sizeof info;
    if (schway_get_bios_info(inst, &info) != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: cannot read BIOS identity\n");
        return SCHWAY__EXIT_FAILURE;
    }
    char sha256[65];
    schway__sha256_hex(info.sha256, sha256);
    printf("bios flags=%s status=%s region=%s sha256=%s\n",
           runner_bios_flags_name(info.flags), runner_bios_status_name(info.status),
           runner_bios_region_name(info.region), sha256);
    return SCHWAY__EXIT_OK;
}

static void help(void)
{
    runner_print_synopsis(stdout);
    fputs("exit status:\n", stdout);
    for (size_t i = 0; i < sizeof schway__exit_statuses / sizeof schway__exit_statuses[0]; i++) {
        printf("  %d  %-7s  %s\n", schway__exit_statuses[i].code, schway__exit_statuses[i].name,
               schway__exit_statuses[i].meaning);
    }
}

/* The library's version, which is the release's version, and the revision
   the build was configured from. */
static void version(void)
{
    schway_versions v;
    memset(&v, 0, sizeof v);
    v.size = (uint32_t)sizeof v;
    (void)schway_get_versions(&v);
    printf("schwaystation-run %lu.%lu.%lu %s\n", (unsigned long)v.library_major,
           (unsigned long)v.library_minor, (unsigned long)v.library_patch,
           SCHWAY__RUNNER_REVISION);
}

/* Parses text as a decimal number from 1 to FRAMES_MAX. Returns 0 on any
   other text. */
static int parse_frames(const char *text, uint32_t *out)
{
    uint32_t v = 0;
    if (text == NULL || *text == '\0') {
        return 0;
    }
    for (const char *p = text; *p != '\0'; p++) {
        if (*p < '0' || *p > '9') {
            return 0;
        }
        v = v * 10u + (uint32_t)(*p - '0');
        if (v > FRAMES_MAX) {
            return 0;
        }
    }
    if (v == 0u) {
        return 0;
    }
    *out = v;
    return 1;
}

/* Parses "N:FILE" with N a frame count as parse_frames reads it and FILE
   not empty. Returns 0 on any other text. */
static int parse_frame_spec(const char *text, uint32_t *frame, const char **path)
{
    const char *colon = text != NULL ? strchr(text, ':') : NULL;
    char number[8];
    size_t len = colon != NULL ? (size_t)(colon - text) : 0u;
    if (colon == NULL || len == 0u || len >= sizeof number || colon[1] == '\0') {
        return 0;
    }
    memcpy(number, text, len);
    number[len] = '\0';
    if (!parse_frames(number, frame)) {
        return 0;
    }
    *path = colon + 1;
    return 1;
}

typedef struct options {
    uint32_t frames;
    int bench; /* --bench N rather than --frames N */
    int timing; /* --timing: append the emulated timing block to the bench report */
    int hash;
    int hash_audio; /* --hash-audio: accumulated canonical LE stereo PCM */
    int hash_vram; /* --hash-vram: canonical whole-VRAM RGB555 bytes */
    int hash_state; /* --hash-state: the SHA-256 of the saved state */
    uint32_t cheat_count;
    schway__host_cheats cheats;
    uint32_t png_frame; /* 0 when no --png was given */
    const char *png_path;
    uint32_t state_frame; /* 0 when no --state-at-frame was given */
    const char *state_path;
    const char *load_state; /* --load-state FILE, else NULL */
    int frames_set;         /* --frames or --bench was supplied */
    const char *inputs; /* --inputs FILE, else NULL */
    const char *import_pjm; /* --import-pjm FILE, else NULL */
    const char *import_bk2; /* --import-bk2 FILE, else NULL */
    const char *record_movie; /* --record-movie FILE, else NULL */
    const char *replay_movie; /* --replay-movie FILE, else NULL */
    int input_display; /* --input-display: print effective input changes */
    const char *save_dir; /* --save-dir DIR, else NULL */
    uint32_t multitap[2];
    int multitap_set[2];
    const char *serial; /* --serial SERIAL when serial card naming is selected */
    int serial_card_names; /* --memcard-names serial */
    int memcard_names_set;
    int region_set; /* --region was supplied */
    const char *probe; /* --probe FILE, else NULL */
    const char *metadata_ledger;
    const char *metadata_dat;
    const char *library_inventory; /* --library-inventory DAT, else NULL */
    const char *library_inventory_output;
    const char *library_evidence;
    int machine_set; /* --machine was supplied */
    uint32_t board;
#ifdef SCHWAY_RUN_TEST_HOOKS
    const char *test_ledger;
    const char *test_dat;
    const char *test_root;
    const char *test_config;
    const char *test_audio_file;
#endif
    const char *bios;  /* --bios FILE, else NULL */
    const char *disc;  /* --disc FILE, else NULL */
    const char *patch; /* --patch FILE, else NULL */
    uint8_t patch_source_sha256[SCHWAY_DISC_PATCH_SHA256_BYTES];
    int patch_source_sha256_set;
    const char *exe;   /* --exe FILE, else NULL */
    int boot_set;      /* --boot was supplied */
    int boot_fast;     /* --boot fast, else full/default */
    int tty;           /* --tty: debug-port flag and the tty lines */
    int stop_mailbox;  /* --stop-on mailbox */
    int trace;         /* --trace first-fault, or any --trace mode */
    int trace_iohist;  /* --trace iohist selects the device-register histogram */
    int trace_iohist_cumulative; /* --trace iohist-cumulative selects the whole-run accumulator */
    int keep_going;    /* --no-stop-on-fault */
    uint32_t region;
    int printed; /* --help or --version ran; nothing else to do */
#ifdef SCHWAY_RUN_TEST_HOOKS
    int test_card_write;
    int test_save_failure;
    int test_disc_identity_read_failure;
    int test_audio_failure;
    int test_patch_sector_zero;
    int test_race_trace; /* --test-race-trace: I_STAT/I_MASK/beam per interval */
#endif
} options;

#define RUNNER_BPS_PATCH_MAX_BYTES (64u * 1024u * 1024u)

static int runner_patch_hex_value(char value)
{
    if (value >= '0' && value <= '9') return value - '0';
    if (value >= 'a' && value <= 'f') return value - 'a' + 10;
    if (value >= 'A' && value <= 'F') return value - 'A' + 10;
    return -1;
}

static int runner_patch_parse_sha256(const char *text, uint8_t out[32])
{
    if (text == NULL || strlen(text) != 64u) return 0;
    for (size_t i = 0u; i < 32u; i++) {
        int high = runner_patch_hex_value(text[i * 2u]);
        int low = runner_patch_hex_value(text[i * 2u + 1u]);
        if (high < 0 || low < 0) return 0;
        out[i] = (uint8_t)((high << 4) | low);
    }
    return 1;
}

static schway_disc_patch_format runner_patch_format(const uint8_t *bytes,
                                                    size_t size)
{
    if (size >= 5u && memcmp(bytes, "PPF10", 5u) == 0) {
        return SCHWAY_DISC_PATCH_FORMAT_PPF1;
    }
    if (size >= 5u && memcmp(bytes, "PPF20", 5u) == 0) {
        return SCHWAY_DISC_PATCH_FORMAT_PPF2;
    }
    if (size >= 5u && memcmp(bytes, "PPF30", 5u) == 0) {
        return SCHWAY_DISC_PATCH_FORMAT_PPF3;
    }
    if (size >= 4u && memcmp(bytes, "BPS1", 4u) == 0) {
        return SCHWAY_DISC_PATCH_FORMAT_BPS;
    }
    return 0;
}

static const char *runner_patch_format_name(uint32_t format)
{
    switch (format) {
    case SCHWAY_DISC_PATCH_FORMAT_PPF1: return "PPF1";
    case SCHWAY_DISC_PATCH_FORMAT_PPF2: return "PPF2";
    case SCHWAY_DISC_PATCH_FORMAT_PPF3: return "PPF3";
    case SCHWAY_DISC_PATCH_FORMAT_BPS: return "BPS";
    default: return "unknown";
    }
}

static void runner_patch_error_set(schway_disc_patch_error *error,
                                   schway_disc_patch_status status,
                                   const char *message)
{
    memset(error, 0, sizeof *error);
    error->size = (uint32_t)sizeof *error;
    error->status = (uint32_t)status;
    (void)snprintf(error->message, sizeof error->message, "%s", message);
}

static schway_disc_patch_status runner_patch_read_file(
    const char *path, schway_disc_patch_format *format, uint8_t **out_bytes,
    size_t *out_size, schway_disc_patch_error *error)
{
    FILE *file = fopen(path, "rb");
    uint8_t prefix[5];
    size_t prefix_size;
    long file_size;
    size_t maximum;
    uint8_t *bytes;
    size_t read_size;
    int close_error;
    if (file == NULL) {
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_IO,
                               "cannot open patch file");
        return SCHWAY_DISC_PATCH_IO;
    }
    prefix_size = fread(prefix, 1u, sizeof prefix, file);
    if (ferror(file) || fseek(file, 0L, SEEK_END) != 0) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_IO,
                               "cannot read patch file");
        return SCHWAY_DISC_PATCH_IO;
    }
    *format = runner_patch_format(prefix, prefix_size);
    if (*format == 0) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_UNSUPPORTED,
                               "patch is not PPF1, PPF2, PPF3, or BPS");
        return SCHWAY_DISC_PATCH_UNSUPPORTED;
    }
    file_size = ftell(file);
    if (file_size < 0L) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_IO,
                               "cannot size patch file");
        return SCHWAY_DISC_PATCH_IO;
    }
    maximum = *format == SCHWAY_DISC_PATCH_FORMAT_BPS ?
              RUNNER_BPS_PATCH_MAX_BYTES : SCHWAY_DISC_PATCH_MAX_BYTES;
    if (file_size == 0L) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_BAD_PATCH,
                               "patch file is empty");
        return SCHWAY_DISC_PATCH_BAD_PATCH;
    }
    if ((unsigned long)file_size > (unsigned long)maximum) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_LIMIT,
                               "patch exceeds its format size limit");
        return SCHWAY_DISC_PATCH_LIMIT;
    }
    if (fseek(file, 0L, SEEK_SET) != 0) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_IO,
                               "cannot rewind patch file");
        return SCHWAY_DISC_PATCH_IO;
    }
    bytes = (uint8_t *)malloc((size_t)file_size);
    if (bytes == NULL) {
        (void)fclose(file);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_OUT_OF_MEMORY,
                               "out of memory reading patch");
        return SCHWAY_DISC_PATCH_OUT_OF_MEMORY;
    }
    read_size = fread(bytes, 1u, (size_t)file_size, file);
    close_error = fclose(file);
    if (read_size != (size_t)file_size || close_error != 0) {
        free(bytes);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_IO,
                               "cannot read complete patch file");
        return SCHWAY_DISC_PATCH_IO;
    }
    *out_bytes = bytes;
    *out_size = read_size;
    return SCHWAY_DISC_PATCH_OK;
}

static schway_disc_patch_status runner_patch_load_image(
    const options *opt, schway_disc_image *image,
    schway_disc_patch_report *report, schway_disc_patch_error *error)
{
    schway_disc_patch_source source;
    schway_disc_patch_candidate *candidate = NULL;
    schway_disc_patch_format format = 0;
    uint8_t *patch_bytes = NULL;
    size_t patch_size = 0u;
    schway_disc_patch_status status;
    status = runner_patch_read_file(opt->patch, &format, &patch_bytes,
                                    &patch_size, error);
    if (status != SCHWAY_DISC_PATCH_OK) return status;
    if (format != SCHWAY_DISC_PATCH_FORMAT_BPS &&
        !opt->patch_source_sha256_set) {
        free(patch_bytes);
        runner_patch_error_set(error, SCHWAY_DISC_PATCH_BAD_ARGUMENT,
                               "PPF requires --patch-source-sha256");
        return SCHWAY_DISC_PATCH_BAD_ARGUMENT;
    }
    memset(&source, 0, sizeof source);
    source.size = (uint32_t)sizeof source;
    status = schway_disc_image_patch_source(image, &source, error);
    if (status == SCHWAY_DISC_PATCH_OK) {
        status = schway_disc_patch_load(
            &source, format, patch_bytes, patch_size,
            opt->patch_source_sha256_set ? opt->patch_source_sha256 : NULL,
            &candidate, report, error);
    }
    free(patch_bytes);
    if (status == SCHWAY_DISC_PATCH_OK) {
        status = schway_disc_image_patch_replace(image, &candidate, error);
    }
    schway_disc_patch_candidate_destroy(candidate);
    return status;
}

static void runner_print_patch_report(const schway_disc_patch_report *report)
{
    static const struct {
        uint32_t flag;
        const char *name;
    } checks[] = {
        { SCHWAY_DISC_PATCH_CHECK_SOURCE_SHA256, "source-sha256" },
        { SCHWAY_DISC_PATCH_CHECK_PPF2_SOURCE_SIZE, "ppf2-source-size" },
        { SCHWAY_DISC_PATCH_CHECK_PPF2_BLOCK, "ppf2-block" },
        { SCHWAY_DISC_PATCH_CHECK_PPF3_BLOCK, "ppf3-block" },
        { SCHWAY_DISC_PATCH_CHECK_BPS_SOURCE_CRC, "bps-source-crc" },
        { SCHWAY_DISC_PATCH_CHECK_BPS_TARGET_CRC, "bps-target-crc" },
        { SCHWAY_DISC_PATCH_CHECK_BPS_PATCH_CRC, "bps-patch-crc" }
    };
    printf("patch format=%s source-sha256=",
           runner_patch_format_name(report->format));
    if ((report->checks & SCHWAY_DISC_PATCH_CHECK_SOURCE_SHA256) != 0u) {
        for (size_t i = 0u; i < sizeof report->source_sha256; i++) {
            printf("%02x", (unsigned)report->source_sha256[i]);
        }
    } else {
        fputs("not-supplied", stdout);
    }
    fputs(" checks=", stdout);
    int separator = 0;
    for (size_t i = 0u; i < sizeof checks / sizeof checks[0]; i++) {
        if ((report->checks & checks[i].flag) != 0u) {
            printf("%s%s", separator ? "," : "", checks[i].name);
            separator = 1;
        }
    }
    if (!separator) fputs("none", stdout);
    printf(" records=%lu source-bytes=%llu patch-bytes=%llu\n",
           (unsigned long)report->records,
           (unsigned long long)report->source_bytes,
           (unsigned long long)report->patch_bytes);
}

/* Returns 0 when the options are valid, else 2 after a usage message. Any
   option not listed in the synopsis, and any other argument, is a usage
   error. */
static int parse_options(int argc, char **argv, options *o)
{
    if (argc == 2 && strcmp(argv[1], "--help") == 0) {
        help();
        o->printed = 1;
        return SCHWAY__EXIT_OK;
    }
    if (argc == 2 && strcmp(argv[1], "--version") == 0) {
        version();
        o->printed = 1;
        return SCHWAY__EXIT_OK;
    }
    schway__host_cheats_reset(&o->cheats);
    for (int i = 1; i < argc; i++) {
        const char *arg = argv[i];
        const char *value = i + 1 < argc ? argv[i + 1] : NULL;
        if (strcmp(arg, "--frames") == 0 || strcmp(arg, "--bench") == 0) {
            if (o->frames != 0u) {
                return usage("give --frames or --bench once");
            }
            o->bench = strcmp(arg, "--bench") == 0;
            if (!parse_frames(value, &o->frames) || schway__bench_bytes(o->frames) == 0u) {
                return usage("--frames and --bench need a whole number from 1 to 1000000");
            }
            o->frames_set = 1;
            i++;
        } else if (strcmp(arg, "--timing") == 0) {
            if (o->timing) {
                return usage("give --timing once");
            }
            o->timing = 1;
        } else if (strcmp(arg, "--hash") == 0) {
            o->hash = 1;
        } else if (strcmp(arg, "--hash-audio") == 0) {
            if (o->hash_audio) {
                return usage("give --hash-audio once");
            }
            o->hash_audio = 1;
        } else if (strcmp(arg, "--hash-vram") == 0) {
            if (o->hash_vram) {
                return usage("give --hash-vram once");
            }
            o->hash_vram = 1;
        } else if (strcmp(arg, "--hash-state") == 0) {
            o->hash_state = 1;
        } else if (strcmp(arg, "--cheat") == 0) {
            if (value == NULL || value[0] == '-') {
                return usage("--cheat needs CODE");
            }
            if (o->cheat_count >= SCHWAY_HOST_CHEAT_ENTRY_COUNT) {
                return usage("too many --cheat entries");
            }
            if (!schway__host_cheats_replace(&o->cheats, o->cheat_count, true,
                                             value, strlen(value))) {
                return usage("--cheat contains malformed, unsupported, or out-of-range code");
            }
            o->cheat_count++;
            i++;
        } else if (strcmp(arg, "--inputs") == 0) {
            if (o->inputs != NULL) {
                return usage("give --inputs once");
            }
            if (value == NULL || value[0] == '-') {
                return usage("--inputs needs a file");
            }
            o->inputs = value;
            i++;
        } else if (strcmp(arg, "--import-pjm") == 0) {
            if (o->import_pjm != NULL) {
                return usage("give --import-pjm once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--import-pjm needs a file");
            }
            o->import_pjm = value;
            i++;
        } else if (strcmp(arg, "--import-bk2") == 0) {
            if (o->import_bk2 != NULL) {
                return usage("give --import-bk2 once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--import-bk2 needs a file");
            }
            o->import_bk2 = value;
            i++;
        } else if (strcmp(arg, "--record-movie") == 0) {
            if (o->record_movie != NULL) {
                return usage("give --record-movie once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--record-movie needs a file");
            }
            o->record_movie = value;
            i++;
        } else if (strcmp(arg, "--replay-movie") == 0) {
            if (o->replay_movie != NULL) {
                return usage("give --replay-movie once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--replay-movie needs a file");
            }
            o->replay_movie = value;
            i++;
        } else if (strcmp(arg, "--multitap-port1") == 0 ||
                   strcmp(arg, "--multitap-port2") == 0) {
            uint32_t port = strcmp(arg, "--multitap-port1") == 0 ? 0u : 1u;
            if (o->multitap_set[port] || value == NULL) {
                return usage("give each --multitap-port option once with enabled or disabled");
            }
            if (strcmp(value, "enabled") == 0) {
                o->multitap[port] = 1u;
            } else if (strcmp(value, "disabled") != 0) {
                return usage("--multitap-port1 and --multitap-port2 need enabled or disabled");
            }
            o->multitap_set[port] = 1;
            i++;
        } else if (strcmp(arg, "--save-dir") == 0) {
            if (o->save_dir != NULL) {
                return usage("give --save-dir once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--save-dir needs a directory");
            }
            o->save_dir = value;
            i++;
        } else if (strcmp(arg, "--memcard-names") == 0) {
            if (o->memcard_names_set || value == NULL) {
                return usage("give --memcard-names basename or serial once");
            }
            o->memcard_names_set = 1;
            if (strcmp(value, "serial") == 0) {
                o->serial_card_names = 1;
            } else if (strcmp(value, "basename") != 0) {
                return usage("--memcard-names needs basename or serial");
            }
            i++;
        } else if (strcmp(arg, "--serial") == 0) {
            if (o->serial != NULL) {
                return usage("give --serial once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--serial needs a value");
            }
            o->serial = value;
            i++;
#ifdef SCHWAY_RUN_TEST_HOOKS
        } else if (strcmp(arg, "--test-card-write") == 0) {
            if (o->test_card_write != 0 || value == NULL) {
                return usage("give --test-card-write once");
            }
            if (strcmp(value, "slot1") == 0) {
                o->test_card_write = 1;
            } else if (strcmp(value, "slot2") == 0) {
                o->test_card_write = 2;
            } else if (strcmp(value, "partial1") == 0) {
                o->test_card_write = 3;
            } else if (strcmp(value, "bad1") == 0) {
                o->test_card_write = 4;
            } else if (strcmp(value, "slot1_then_bad") == 0) {
                o->test_card_write = 5;
            } else if (strcmp(value, "port1a") == 0) {
                o->test_card_write = 6;
            } else if (strcmp(value, "port1b") == 0) {
                o->test_card_write = 7;
            } else if (strcmp(value, "port1c") == 0) {
                o->test_card_write = 8;
            } else if (strcmp(value, "port1d") == 0) {
                o->test_card_write = 9;
            } else if (strcmp(value, "port2a") == 0) {
                o->test_card_write = 10;
            } else if (strcmp(value, "port2b") == 0) {
                o->test_card_write = 11;
            } else if (strcmp(value, "port2c") == 0) {
                o->test_card_write = 12;
            } else if (strcmp(value, "port2d") == 0) {
                o->test_card_write = 13;
            } else if (strcmp(value, "reload-port1a") == 0) {
                o->test_card_write = 14;
            } else if (strcmp(value, "reload-port1b") == 0) {
                o->test_card_write = 15;
            } else if (strcmp(value, "reload-port1c") == 0) {
                o->test_card_write = 16;
            } else if (strcmp(value, "reload-port1d") == 0) {
                o->test_card_write = 17;
            } else if (strcmp(value, "reload-port2a") == 0) {
                o->test_card_write = 18;
            } else if (strcmp(value, "reload-port2b") == 0) {
                o->test_card_write = 19;
            } else if (strcmp(value, "reload-port2c") == 0) {
                o->test_card_write = 20;
            } else if (strcmp(value, "reload-port2d") == 0) {
                o->test_card_write = 21;
            } else if (strcmp(value, "partial-port1b") == 0) {
                o->test_card_write = 22;
            } else if (strcmp(value, "bad-port1b") == 0) {
                o->test_card_write = 23;
            } else {
                return usage("--test-card-write needs a known card test mode");
            }
            i++;
        } else if (strcmp(arg, "--test-save-failure") == 0) {
            if (o->test_save_failure != 0 || value == NULL) {
                return usage("give --test-save-failure once");
            }
            if (strcmp(value, "flush") == 0) {
                o->test_save_failure = SCHWAY_HOST_CARD_TEST_FAILURE_FLUSH;
            } else if (strcmp(value, "rename") == 0) {
                o->test_save_failure = SCHWAY_HOST_CARD_TEST_FAILURE_RENAME;
            } else {
                return usage("--test-save-failure needs flush or rename");
            }
            i++;
        } else if (strcmp(arg, "--test-disc-identity-read-failure") == 0) {
            if (o->test_disc_identity_read_failure) {
                return usage("give --test-disc-identity-read-failure once");
            }
            o->test_disc_identity_read_failure = 1;
        } else if (strcmp(arg, "--test-audio-failure") == 0) {
            if (o->test_audio_failure) {
                return usage("give --test-audio-failure once");
            }
            o->test_audio_failure = 1;
        } else if (strcmp(arg, "--test-audio-file") == 0) {
            if (o->test_audio_file != NULL || value == NULL || value[0] == '\0' ||
                value[0] == '-') {
                return usage("give --test-audio-file a path once");
            }
            o->test_audio_file = value;
            i++;
        } else if (strcmp(arg, "--test-patch-sector-zero") == 0) {
            if (o->test_patch_sector_zero) {
                return usage("give --test-patch-sector-zero once");
            }
            o->test_patch_sector_zero = 1;
        } else if (strcmp(arg, "--test-race-trace") == 0) {
            if (o->test_race_trace) {
                return usage("give --test-race-trace once");
            }
            o->test_race_trace = 1;
#endif
        } else if (strcmp(arg, "--png") == 0) {
            if (o->png_frame != 0u) {
                return usage("give --png once");
            }
            if (!parse_frame_spec(value, &o->png_frame, &o->png_path)) {
                return usage("--png needs N:FILE with N from 1 to 1000000");
            }
            i++;
        } else if (strcmp(arg, "--state-at-frame") == 0) {
            if (o->state_frame != 0u) {
                return usage("give --state-at-frame once");
            }
            if (!parse_frame_spec(value, &o->state_frame, &o->state_path)) {
                return usage("--state-at-frame needs N:FILE with N from 1 to 1000000");
            }
            i++;
        } else if (strcmp(arg, "--load-state") == 0) {
            if (o->load_state != NULL) {
                return usage("give --load-state once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--load-state needs a file");
            }
            o->load_state = value;
            i++;
        } else if (strcmp(arg, "--machine") == 0) {
            if (o->machine_set || value == NULL) {
                return usage("give --machine board once");
            }
            if (strcmp(value, "pu7") == 0) o->board = SCHWAY_BOARD_PU7;
            else if (strcmp(value, "pu8-early") == 0) o->board = SCHWAY_BOARD_PU8_EARLY;
            else if (strcmp(value, "pu8-late") == 0) o->board = SCHWAY_BOARD_PU8_LATE;
            else if (strcmp(value, "pu18") == 0) o->board = SCHWAY_BOARD_PU18;
            else if (strcmp(value, "pu20") == 0) o->board = SCHWAY_BOARD_PU20;
            else if (strcmp(value, "pu22") == 0) o->board = SCHWAY_BOARD_PU22;
            else if (strcmp(value, "pu23") == 0) o->board = SCHWAY_BOARD_PU23;
            else if (strcmp(value, "pm41") == 0) o->board = SCHWAY_BOARD_PM41;
            else if (strcmp(value, "pm41-2") == 0) o->board = SCHWAY_BOARD_PM41_2;
            else return usage("--machine needs a documented board token");
            o->machine_set = 1;
            i++;
        } else if (strcmp(arg, "--region") == 0) {
            if (o->region_set || value == NULL) {
                return usage("give --region once");
            }
            if (strcmp(value, "auto") == 0) {
                o->region = 0u;
            } else if (strcmp(value, "ntsc-u") == 0) {
                o->region = SCHWAY_REGION_NTSC_U;
            } else if (strcmp(value, "ntsc-j") == 0) {
                o->region = SCHWAY_REGION_NTSC_J;
            } else if (strcmp(value, "pal") == 0) {
                o->region = SCHWAY_REGION_PAL;
            } else {
                return usage("--region needs auto, ntsc-u, ntsc-j or pal");
            }
            o->region_set = 1;
            i++;
        } else if (strcmp(arg, "--exe") == 0) {
            if (o->exe != NULL) {
                return usage("give --exe once");
            }
            if (value == NULL || value[0] == '-') {
                return usage("--exe needs a file");
            }
            o->exe = value;
            i++;
        } else if (strcmp(arg, "--bios") == 0) {
            if (o->bios != NULL) {
                return usage("give --bios once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--bios needs a file");
            }
            o->bios = value;
            i++;
        } else if (strcmp(arg, "--disc") == 0) {
            if (o->disc != NULL) {
                return usage("give --disc once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--disc needs a file");
            }
            o->disc = value;
            i++;
        } else if (strcmp(arg, "--patch") == 0) {
            if (o->patch != NULL) {
                return usage("give --patch once");
            }
            if (value == NULL || value[0] == '\0' || value[0] == '-') {
                return usage("--patch needs a file");
            }
            o->patch = value;
            i++;
        } else if (strcmp(arg, "--patch-source-sha256") == 0) {
            if (o->patch_source_sha256_set || value == NULL ||
                !runner_patch_parse_sha256(value, o->patch_source_sha256)) {
                return usage("--patch-source-sha256 needs 64 hexadecimal digits once");
            }
            o->patch_source_sha256_set = 1;
            i++;
        } else if (strcmp(arg, "--boot") == 0) {
            if (o->boot_set || value == NULL) {
                return usage("give --boot full or fast once");
            }
            if (strcmp(value, "full") == 0) {
                o->boot_fast = 0;
            } else if (strcmp(value, "fast") == 0) {
                o->boot_fast = 1;
            } else {
                return usage("--boot needs full or fast");
            }
            o->boot_set = 1;
            i++;
        } else if (strcmp(arg, "--tty") == 0) {
            o->tty = 1;
        } else if (strcmp(arg, "--input-display") == 0) {
            o->input_display = 1;
        } else if (strcmp(arg, "--stop-on") == 0) {
            if (o->stop_mailbox) {
                return usage("give --stop-on once");
            }
            if (value == NULL || strcmp(value, "mailbox") != 0) {
                return usage("--stop-on needs mailbox");
            }
            o->stop_mailbox = 1;
            i++;
        } else if (strcmp(arg, "--trace") == 0) {
            if (o->trace) {
                return usage("give --trace once");
            }
            if (value == NULL ||
                (strcmp(value, "first-fault") != 0 && strcmp(value, "iohist") != 0 &&
                 strcmp(value, "iohist-cumulative") != 0)) {
                return usage("--trace needs first-fault, iohist or iohist-cumulative");
            }
            o->trace = 1;
            o->trace_iohist = strcmp(value, "iohist") == 0;
            o->trace_iohist_cumulative = strcmp(value, "iohist-cumulative") == 0;
            i++;
        } else if (strcmp(arg, "--no-stop-on-fault") == 0) {
            o->keep_going = 1;
        } else if (strcmp(arg, "--library-inventory") == 0) {
            if (o->library_inventory != NULL || value == NULL ||
                value[0] == '\0' || value[0] == '-') {
                return usage("--library-inventory needs one DAT file");
            }
            o->library_inventory = value;
            i++;
        } else if (strcmp(arg, "--library-inventory-output") == 0) {
            if (o->library_inventory_output != NULL || value == NULL ||
                value[0] == '\0' || value[0] == '-') {
                return usage("--library-inventory-output needs one file");
            }
            o->library_inventory_output = value;
            i++;
        } else if (strcmp(arg, "--library-evidence") == 0) {
            if (o->library_evidence != NULL || value == NULL ||
                value[0] == '\0' || value[0] == '-') {
                return usage("--library-evidence needs one file");
            }
            o->library_evidence = value;
            i++;
        } else if (strcmp(arg, "--probe") == 0) {
            if (o->probe != NULL || value == NULL || value[0] == '-') {
                return usage("--probe needs one file");
            }
            o->probe = value;
            i++;
        } else if (strcmp(arg, "--metadata-ledger") == 0 ||
                   strcmp(arg, "--metadata-dat") == 0) {
            const char **slot = strcmp(arg, "--metadata-ledger") == 0 ?
                                &o->metadata_ledger : &o->metadata_dat;
            if (*slot != NULL || value == NULL || value[0] == '-') {
                return usage("--metadata-* takes one path once");
            }
            *slot = value;
            i++;
#ifdef SCHWAY_RUN_TEST_HOOKS
        } else if (strcmp(arg, "--test-ledger") == 0 ||
                   strcmp(arg, "--test-dat") == 0 ||
                   strcmp(arg, "--test-root") == 0 ||
                   strcmp(arg, "--test-config") == 0) {
            const char **slot = NULL;
            if (strcmp(arg, "--test-ledger") == 0) slot = &o->test_ledger;
            else if (strcmp(arg, "--test-dat") == 0) slot = &o->test_dat;
            else if (strcmp(arg, "--test-root") == 0) slot = &o->test_root;
            else slot = &o->test_config;
            if (*slot != NULL || value == NULL || value[0] == '-') {
                return usage("--test-* takes one path once");
            }
            *slot = value;
            i++;
#endif
        } else if (strcmp(arg, "--help") == 0 || strcmp(arg, "--version") == 0) {
            return usage("--help and --version take no other arguments");
        } else {
            return usage(arg[0] == '-' ? "unknown option" : "unexpected argument");
        }
    }
    if (o->timing && !o->bench) {
        return usage("--timing needs --bench");
    }
    if (o->library_inventory != NULL || o->library_inventory_output != NULL ||
        o->library_evidence != NULL) {
        int other_options = o->library_inventory == NULL || o->frames != 0u ||
            o->bench || o->hash || o->hash_audio || o->hash_vram || o->hash_state ||
            o->cheat_count != 0u || o->png_path != NULL || o->inputs != NULL ||
            o->import_pjm != NULL || o->import_bk2 != NULL ||
            o->record_movie != NULL ||
            o->replay_movie != NULL ||
            o->input_display ||
            o->save_dir != NULL || o->multitap_set[0] || o->multitap_set[1] ||
            o->serial != NULL || o->memcard_names_set || o->region_set ||
            o->machine_set || o->probe != NULL || o->metadata_ledger != NULL ||
            o->metadata_dat != NULL || o->bios != NULL || o->disc != NULL ||
            o->patch != NULL || o->exe != NULL || o->boot_set || o->tty ||
            o->stop_mailbox || o->trace || o->keep_going ||
            o->state_path != NULL || o->load_state != NULL;
#ifdef SCHWAY_RUN_TEST_HOOKS
        other_options = other_options || o->test_ledger != NULL || o->test_dat != NULL ||
            o->test_root != NULL || o->test_config != NULL || o->test_audio_file != NULL ||
            o->test_audio_failure || o->test_disc_identity_read_failure ||
            o->test_patch_sector_zero || o->test_card_write || o->test_save_failure;
#endif
        if (other_options) return usage("--library-inventory cannot be combined with other modes");
        return SCHWAY__EXIT_OK;
    }
    if (o->bios != NULL && o->exe != NULL) {
        return usage("--bios and --exe cannot be used together");
    }
    if (o->disc != NULL && o->bios == NULL) {
        return usage("--disc needs --bios");
    }
    if (o->disc != NULL && o->exe != NULL) {
        return usage("--disc cannot be used with --exe");
    }
    if (o->boot_set && (o->bios == NULL || o->disc == NULL || o->exe != NULL)) {
        return usage("--boot needs --bios and --disc");
    }
    if (o->disc != NULL && o->hash_state) {
        return usage("--hash-state is unavailable with --disc");
    }
    if (o->patch != NULL && o->disc == NULL) {
        return usage("--patch needs --disc");
    }
    if (o->patch_source_sha256_set && o->patch == NULL) {
        return usage("--patch-source-sha256 needs --patch");
    }
    if (o->patch != NULL && o->bench) {
        return usage("--patch is unavailable with --bench");
    }
    if (o->state_path != NULL && o->save_dir == NULL) {
        return usage("--state-at-frame needs --save-dir");
    }
    if (o->load_state != NULL && o->save_dir == NULL) {
        return usage("--load-state needs --save-dir");
    }
    if (o->state_frame != 0u && o->load_state != NULL) {
        return usage("--state-at-frame and --load-state cannot be used together");
    }
    if (o->load_state != NULL && !o->frames_set) {
        return usage("--load-state needs an explicit --frames");
    }
    if (o->load_state != NULL && o->bench) {
        return usage("--load-state is unavailable with --bench");
    }
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (o->probe != NULL) {
        int any_test_input = o->test_ledger != NULL || o->test_dat != NULL ||
                             o->test_root != NULL || o->test_config != NULL;
        int all_test_inputs = o->test_ledger != NULL && o->test_dat != NULL &&
                              o->test_root != NULL && o->test_config != NULL;
        int any_metadata = o->metadata_ledger != NULL || o->metadata_dat != NULL;
        int all_metadata = o->metadata_ledger != NULL && o->metadata_dat != NULL;
        if ((any_test_input && !all_test_inputs) || (any_metadata && !all_metadata) ||
            (any_test_input && any_metadata) || o->frames != 0u || o->bios != NULL ||
            o->exe != NULL || o->disc != NULL || o->inputs != NULL ||
            o->import_pjm != NULL || o->import_bk2 != NULL || o->record_movie != NULL ||
            o->replay_movie != NULL || o->input_display ||
            o->save_dir != NULL || o->hash || o->hash_audio ||
            o->hash_state || o->hash_vram || o->cheat_count != 0u || o->bench || o->tty || o->stop_mailbox || o->trace ||
            o->keep_going || o->png_path != NULL || o->memcard_names_set || o->serial != NULL ||
            o->region_set || o->machine_set || o->boot_set || o->test_audio_failure ||
            o->test_patch_sector_zero || o->state_path != NULL || o->load_state != NULL ||
            o->multitap_set[0] || o->multitap_set[1]) {
            return usage("--probe cannot be combined with run options or partial test metadata");
        }
        return SCHWAY__EXIT_OK;
    }
    if (o->test_ledger != NULL || o->test_dat != NULL || o->test_root != NULL || o->test_config != NULL) {
        return usage("--test-* needs --probe");
    }
    if (o->metadata_ledger != NULL || o->metadata_dat != NULL) {
        return usage("--metadata-* needs --probe");
    }
#else
    if (o->probe != NULL) {
        if ((o->metadata_ledger == NULL) != (o->metadata_dat == NULL) ||
            o->frames != 0u || o->bios != NULL || o->exe != NULL || o->disc != NULL || o->inputs != NULL ||
            o->import_pjm != NULL || o->import_bk2 != NULL ||
            o->record_movie != NULL ||
            o->replay_movie != NULL || o->input_display ||
            o->save_dir != NULL || o->hash || o->hash_audio || o->hash_state || o->hash_vram || o->cheat_count != 0u || o->bench || o->tty ||
            o->stop_mailbox || o->trace || o->keep_going || o->png_path != NULL ||
            o->memcard_names_set || o->serial != NULL || o->region_set || o->machine_set ||
            o->boot_set || o->state_path != NULL || o->load_state != NULL ||
            o->multitap_set[0] || o->multitap_set[1]) {
            return usage("--probe takes no other option");
        }
        return SCHWAY__EXIT_OK;
    }
    if (o->metadata_ledger != NULL || o->metadata_dat != NULL) {
        return usage("--metadata-* needs --probe");
    }
#endif
    if (o->record_movie != NULL &&
        (o->cheat_count != 0u || o->load_state != NULL || o->patch != NULL)) {
        return usage("--record-movie is unavailable with --cheat, --load-state or --patch");
    }
    /* Exactly one input source: --inputs, either import and a replay all supply the schedule the
       frame loop applies, so any pair is refused before anything loads. --record-movie is an
       output and stays outside the count. */
    int input_sources = (o->inputs != NULL ? 1 : 0) + (o->import_pjm != NULL ? 1 : 0) +
                        (o->import_bk2 != NULL ? 1 : 0) + (o->replay_movie != NULL ? 1 : 0);
    if (input_sources > 1) {
        return usage("give at most one of --inputs, --import-pjm, --import-bk2 and --replay-movie");
    }
    /* Replay refuses every option that would replace or cut short the movie body it replays, so
       the trailer comparison is never skipped. The paths are never opened: parsing refuses first. */
    if (o->replay_movie != NULL &&
        (o->bench || o->load_state != NULL || o->patch != NULL || o->cheat_count != 0u ||
         o->boot_set || o->stop_mailbox)) {
        return usage("--replay-movie is unavailable with --bench, --load-state, --patch, "
                     "--cheat, --boot or --stop-on");
    }
    if (o->replay_movie != NULL && o->record_movie != NULL) {
        return usage("--replay-movie and --record-movie cannot be used together");
    }
    if (o->tty && o->exe == NULL && o->bios == NULL) {
        return usage("--tty needs --exe or --bios");
    }
    if (o->stop_mailbox && o->exe == NULL && o->disc == NULL) {
        return usage("--stop-on needs --exe or --disc");
    }
    if (o->trace_iohist &&
        (o->exe != NULL || o->bench || o->bios == NULL || o->disc == NULL || o->frames == 0u)) {
        return usage("--trace iohist needs --bios, --disc and explicit --frames, not --exe or --bench");
    }
    if (o->trace_iohist_cumulative &&
        (o->exe != NULL || o->bench || o->bios == NULL || o->disc == NULL || o->frames == 0u)) {
        return usage("--trace iohist-cumulative needs --bios, --disc and explicit --frames, "
                     "not --exe or --bench");
    }
    if (o->trace && o->exe == NULL &&
        !(o->bios != NULL && o->disc != NULL && o->frames != 0u && !o->bench)) {
        return usage("--trace needs --exe or --bios, --disc and explicit --frames");
    }
    if (o->keep_going && o->exe == NULL) {
        return usage("--no-stop-on-fault needs --exe");
    }
    if (o->serial_card_names && o->save_dir == NULL) {
        return usage("--memcard-names serial needs --save-dir");
    }
    if (o->serial_card_names && o->serial == NULL && o->exe == NULL && o->disc == NULL) {
        return usage("--memcard-names serial needs --serial unless --exe or --disc is supplied");
    }
    if (o->serial != NULL && !o->serial_card_names) {
        return usage("--serial needs --memcard-names serial");
    }
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (o->test_patch_sector_zero && (o->patch == NULL || o->disc == NULL)) {
        return usage("--test-patch-sector-zero needs --disc and --patch");
    }
    if ((o->test_card_write != 0 || o->test_save_failure != 0) && o->save_dir == NULL) {
        return usage("card test options need --save-dir");
    }
    if (o->test_disc_identity_read_failure &&
        (o->save_dir == NULL || o->disc == NULL || !o->serial_card_names)) {
        return usage("disc identity read failure test needs disc serial card names and --save-dir");
    }
    if (o->test_audio_failure && !o->hash_audio) {
        return usage("--test-audio-failure needs --hash-audio");
    }
    if (o->test_audio_file != NULL && !o->hash_audio) {
        return usage("--test-audio-file needs --hash-audio");
    }
#endif
    /* A replay's length is the movie's own frame count, which is not known until it loads, so the
       explicit default and the --png/--state-at-frame bounds are checked after schway__movie_load. */
    if (o->replay_movie == NULL) {
        if (o->frames == 0u && (o->exe != NULL || o->bios != NULL)) {
            o->frames = EXE_FRAMES_DEFAULT;
        }
        if (o->frames == 0u) {
            return usage("--frames N or --bench N is required");
        }
        if (o->png_frame > o->frames) {
            return usage("--png N must not exceed --frames");
        }
        if (o->state_frame > o->frames) {
            return usage("--state-at-frame N must not exceed --frames");
        }
    }
    return SCHWAY__EXIT_OK;
}

enum { RUNNER_CARD_SOCKET_COUNT = 8 };

typedef struct runner_card_files {
    char *path[RUNNER_CARD_SOCKET_COUNT];
    uint64_t saved_generation[RUNNER_CARD_SOCKET_COUNT];
    int ready;
} runner_card_files;

static void runner_cards_release(runner_card_files *cards)
{
    for (uint32_t i = 0u; i < RUNNER_CARD_SOCKET_COUNT; i++) {
        free(cards->path[i]);
    }
    memset(cards, 0, sizeof *cards);
}

static int runner_card_basename(const options *opt, char out[64])
{
    const char *name = "schwaystation";
    if (opt->exe != NULL) {
        name = opt->exe;
        for (const char *p = opt->exe; *p != '\0'; p++) {
            if (*p == '/' || *p == '\\') {
                name = p + 1;
            }
        }
        const char *dot = strrchr(name, '.');
        if (dot != NULL && dot != name) {
            size_t length = (size_t)(dot - name);
            if (length == 0u || length >= 64u) {
                return 0;
            }
            memcpy(out, name, length);
            out[length] = '\0';
            return 1;
        }
    }
    size_t length = strlen(name);
    if (length == 0u || length >= 64u) {
        return 0;
    }
    memcpy(out, name, length + 1u);
    return 1;
}

static void runner_card_lint(const char *path, const schway_host_card_lint *lint)
{
    if ((lint->flags & SCHWAY_HOST_CARD_LINT_BAD_HEADER) != 0u) {
        fprintf(stderr, "schwaystation-run: card %s: missing MC header\n", path);
    }
    if ((lint->flags & SCHWAY_HOST_CARD_LINT_BAD_CHECKSUM) != 0u) {
        fprintf(stderr, "schwaystation-run: card %s: %lu bad frame checksums\n", path,
                (unsigned long)lint->bad_frame_checksums);
    }
}

static int runner_cards_load(const options *opt, schway *inst, runner_card_files *cards,
                             const uint8_t *exe, size_t exe_size,
                             const schway_disc_image *disc_image)
{
    if (opt->save_dir == NULL) {
        return SCHWAY__EXIT_OK;
    }

    schway__save_game_identity identity;
    const char *component;
    int literal_identity = 0;
    char basename[64];
    if (opt->serial_card_names) {
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt->test_disc_identity_read_failure) {
            schway__save_game_identity_test_fail_after(0u);
        }
#endif
        schway__save_game_identity_status identity_status = schway__save_game_identity_resolve(
            opt->serial, opt->disc == NULL ? exe : NULL,
            opt->disc == NULL ? exe_size : 0u,
            opt->disc == NULL ? opt->exe : opt->disc,
            disc_image, &identity);
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt->test_disc_identity_read_failure) {
            schway__save_game_identity_test_fail_after(UINT32_MAX);
        }
#endif
        if (identity_status != SCHWAY__SAVE_GAME_IDENTITY_OK) {
            if (identity_status == SCHWAY__SAVE_GAME_IDENTITY_NO_SOURCE) {
                fprintf(stderr, "schwaystation-run: --memcard-names serial needs --serial unless --exe or --disc is supplied\n");
            } else if (identity_status == SCHWAY__SAVE_GAME_IDENTITY_ERR_IO) {
                fprintf(stderr, "schwaystation-run: cannot read disc for card identity\n");
                return SCHWAY__EXIT_FAILURE;
            } else if (identity_status == SCHWAY__SAVE_GAME_IDENTITY_ERR_MEMORY) {
                fprintf(stderr, "schwaystation-run: out of memory resolving card identity\n");
                return SCHWAY__EXIT_FAILURE;
            } else {
                fprintf(stderr, "schwaystation-run: invalid serial card identity\n");
            }
            return SCHWAY__EXIT_USAGE;
        }
        component = identity.value;
        literal_identity = identity.kind == SCHWAY__SAVE_GAME_IDENTITY_LITERAL;
    } else {
        if (!runner_card_basename(opt, basename)) {
            fprintf(stderr, "schwaystation-run: invalid card save basename\n");
            return SCHWAY__EXIT_USAGE;
        }
        component = basename;
    }
    size_t component_size = strlen(component);
    size_t path_extra = component_size + sizeof(".p2d.mcr") + 1u;
    size_t directory_size = strlen(opt->save_dir);
    if (path_extra < component_size || directory_size > SIZE_MAX - path_extra) {
        fprintf(stderr, "schwaystation-run: card save path is too long\n");
        return SCHWAY__EXIT_FAILURE;
    }
    size_t path_capacity = directory_size + path_extra;

    for (uint32_t i = 0u; i < RUNNER_CARD_SOCKET_COUNT; i++) {
        uint32_t port = i / 4u + SCHWAY_CARD_PORT_1;
        uint32_t socket = i % 4u + SCHWAY_CARD_SOCKET_A;
        cards->path[i] = (char *)malloc(path_capacity);
        if (cards->path[i] == NULL) {
            fprintf(stderr, "schwaystation-run: out of memory\n");
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }
        schway_host_card_status path_status = literal_identity || !opt->serial_card_names
            ? schway__host_card_path_for_socket(opt->save_dir, component, port, socket,
                                                 cards->path[i], path_capacity)
            : schway__host_card_identity_path_for_socket(opt->save_dir, component, port, socket,
                                                          cards->path[i], path_capacity);
        if (path_status != SCHWAY_HOST_CARD_OK) {
            fprintf(stderr, "schwaystation-run: invalid card save path\n");
            runner_cards_release(cards);
            return path_status == SCHWAY_HOST_CARD_ERR_ARGUMENT ? SCHWAY__EXIT_USAGE
                                                                : SCHWAY__EXIT_FAILURE;
        }
        uint8_t *image = (uint8_t *)malloc(SCHWAY_MEMCARD_SIZE);
        if (image == NULL) {
            fprintf(stderr, "schwaystation-run: out of memory\n");
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }

        errno = 0;
        FILE *file = fopen(cards->path[i], "rb");
        if (file == NULL && errno == ENOENT) {
            free(image);
            continue;
        }
        if (file == NULL) {
            fprintf(stderr, "schwaystation-run: cannot read card file %s\n", cards->path[i]);
            free(image);
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }
        if (fclose(file) != 0) {
            fprintf(stderr, "schwaystation-run: cannot read card file %s\n", cards->path[i]);
            free(image);
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }

        schway_host_card_lint lint;
        memset(&lint, 0, sizeof lint);
        schway_host_card_status import_status = schway_host_card_import_file(
            cards->path[i], image, SCHWAY_MEMCARD_SIZE, &lint);
        if (import_status != SCHWAY_HOST_CARD_OK) {
            fprintf(stderr, "schwaystation-run: cannot import card file %s\n", cards->path[i]);
            free(image);
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }
        runner_card_lint(cards->path[i], &lint);
        schway_status status = schway_load_memcard_socket(inst, port, socket, image,
                                                          SCHWAY_MEMCARD_SIZE);
        free(image);
        if (status != SCHWAY_STATUS_OK ||
            schway_memcard_socket_generation(inst, port, socket,
                                              &cards->saved_generation[i]) != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: cannot load card file %s\n", cards->path[i]);
            runner_cards_release(cards);
            return SCHWAY__EXIT_FAILURE;
        }
    }
    cards->ready = 1;
    return SCHWAY__EXIT_OK;
}

static int runner_cards_flush(const options *opt, schway *inst, runner_card_files *cards, int status)
{
    if (opt->save_dir == NULL || cards->ready == 0) {
        return status;
    }
    for (uint32_t i = 0u; i < RUNNER_CARD_SOCKET_COUNT; i++) {
        uint32_t port = i / 4u + SCHWAY_CARD_PORT_1;
        uint32_t socket = i % 4u + SCHWAY_CARD_SOCKET_A;
        uint64_t generation = 0u;
        if (schway_memcard_socket_generation(inst, port, socket, &generation) != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: cannot read card generation for port %lu socket %lu\n",
                    (unsigned long)port, (unsigned long)socket);
            if (status == SCHWAY__EXIT_OK) {
                status = SCHWAY__EXIT_FAILURE;
            }
            continue;
        }
        if (generation == cards->saved_generation[i]) {
            continue;
        }
        schway_span span;
        if (schway_get_memcard(inst, port, socket, &span) != SCHWAY_STATUS_OK ||
            span.data == NULL || span.size != SCHWAY_MEMCARD_SIZE) {
            fprintf(stderr, "schwaystation-run: cannot read card port %lu socket %lu\n",
                    (unsigned long)port, (unsigned long)socket);
            if (status == SCHWAY__EXIT_OK) {
                status = SCHWAY__EXIT_FAILURE;
            }
            continue;
        }
        schway_host_card_status save_status;
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt->test_save_failure != 0) {
            save_status = schway_host_card_test_save_atomic(
                cards->path[i], span.data, span.size,
                (schway_host_card_test_failure)opt->test_save_failure);
        } else
#endif
        {
            save_status = schway_host_card_save_atomic(cards->path[i], span.data, span.size);
        }
        if (save_status != SCHWAY_HOST_CARD_OK) {
            fprintf(stderr, "schwaystation-run: cannot save card file %s\n", cards->path[i]);
            if (status == SCHWAY__EXIT_OK) {
                status = SCHWAY__EXIT_FAILURE;
            }
            continue;
        }
        cards->saved_generation[i] = generation;
    }
    return status;
}

#ifdef SCHWAY_RUN_TEST_HOOKS
enum {
    SCHWAY__TEST_JOY_DATA = 0x1F801040u,
    SCHWAY__TEST_JOY_MODE = 0x1F801048u,
    SCHWAY__TEST_JOY_CTRL = 0x1F80104Au,
    SCHWAY__TEST_JOY_BAUD = 0x1F80104Eu,
    SCHWAY__TEST_I_STAT = 0x1F801070u,
    SCHWAY__TEST_CARD_ACK = 1500u
};

static int runner_test_mmio_write(schway *inst, uint32_t address, uint32_t width, uint32_t value)
{
    uint32_t cycles = 0u;
    return schway__bus_write(inst, address, width, value, &cycles) == 0u;
}

static int runner_test_mmio_read(schway *inst, uint32_t address, uint32_t width, uint32_t *value)
{
    uint32_t cycles = 0u;
    return schway__bus_read(inst, address, width, value, &cycles) == 0u;
}

static int runner_test_advance(schway *inst, uint64_t tick)
{
    if (tick < inst->ticks) {
        return 0;
    }
    inst->ticks = tick;
    schway__sched_sync(inst);
    schway__sched_run(inst);
    return 1;
}

static int runner_test_transfer(schway *inst, uint8_t sent, uint32_t ack_ticks, uint8_t *received)
{
    uint64_t start = inst->ticks;
    uint32_t port_bit = (inst->sio.ctrl & 0x2000u) != 0u ? 0x2000u : 0u;
    uint32_t value = 0u;
    if (!runner_test_mmio_write(inst, SCHWAY__TEST_JOY_DATA, 1u, sent) ||
        !runner_test_advance(inst, start + 1088u) ||
        !runner_test_mmio_read(inst, SCHWAY__TEST_JOY_DATA, 1u, &value)) {
        return 0;
    }
    *received = (uint8_t)value;
    if (ack_ticks == 0u) {
        return 1;
    }
    if (inst->sio.ack_pending == 0u || inst->sio.ack_deadline != start + ack_ticks ||
        !runner_test_advance(inst, start + ack_ticks) || inst->sio.ack_low == 0u ||
        !runner_test_mmio_write(inst, SCHWAY__TEST_I_STAT, 4u, 0u) ||
        !runner_test_mmio_write(inst, SCHWAY__TEST_JOY_CTRL, 2u, 0x1013u | port_bit) ||
        !runner_test_advance(inst, start + ack_ticks + 68u) || inst->sio.ack_low != 0u ||
        !runner_test_mmio_write(inst, SCHWAY__TEST_JOY_CTRL, 2u, 0x1003u | port_bit)) {
        return 0;
    }
    return 1;
}

static int runner_test_card_write(schway *inst, uint32_t port, uint32_t socket, uint8_t seed,
                                  uint32_t mode, uint8_t expected_flag)
{
    uint32_t port_bit = port == 0u ? 0u : 0x2000u;
    uint8_t reply = 0u;
    uint8_t data[128];
    if (!runner_test_mmio_write(inst, SCHWAY__TEST_JOY_MODE, 2u, 0x000Cu) ||
        !runner_test_mmio_write(inst, SCHWAY__TEST_JOY_BAUD, 2u, 0x0088u) ||
        !runner_test_mmio_write(inst, SCHWAY__TEST_JOY_CTRL, 2u, 0x1003u | port_bit)) {
        return 0;
    }
    if (!runner_test_transfer(inst, (uint8_t)(0x80u + socket), SCHWAY__TEST_CARD_ACK, &reply) ||
        reply != 0xFFu ||
        !runner_test_transfer(inst, 0x57u, SCHWAY__TEST_CARD_ACK, &reply) ||
        reply != expected_flag ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0x5Au ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0x5Du ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0u ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0u ||
        !runner_test_transfer(inst, 7u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0u) {
        return 0;
    }
    for (uint32_t i = 0u; i < 128u; i++) {
        data[i] = (uint8_t)(i * 29u + seed);
    }
    uint8_t checksum = 7u;
    checksum ^= 0u;
    for (uint32_t i = 0u; i < 128u; i++) {
        if (mode == 3u && i == 32u) {
            return 1;
        }
        if (!runner_test_transfer(inst, data[i], SCHWAY__TEST_CARD_ACK, &reply) || reply != 0u) {
            return 0;
        }
        checksum ^= data[i];
    }
    uint8_t sent_checksum = mode == 4u ? (uint8_t)(checksum ^ 1u) : checksum;
    if (!runner_test_transfer(inst, sent_checksum, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0u ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0x5Cu ||
        !runner_test_transfer(inst, 0u, SCHWAY__TEST_CARD_ACK, &reply) || reply != 0x5Du ||
        !runner_test_transfer(inst, 0u, 0u, &reply)) {
        return 0;
    }
    return reply == (mode == 4u ? 0x4Eu : 0x47u);
}

static int runner_test_card_mode(schway *inst, int mode)
{
    if (mode == 1) {
        return runner_test_card_write(inst, 0u, 1u, 0x31u, 1u, 0x08u);
    }
    if (mode == 2) {
        return runner_test_card_write(inst, 1u, 1u, 0x62u, 1u, 0x08u);
    }
    if (mode == 3) {
        return runner_test_card_write(inst, 0u, 1u, 0x31u, 3u, 0x08u);
    }
    if (mode == 4) {
        return runner_test_card_write(inst, 0u, 1u, 0x62u, 4u, 0x08u);
    }
    if (mode == 5) {
        return runner_test_card_write(inst, 0u, 1u, 0x31u, 1u, 0x08u) &&
               runner_test_card_write(inst, 0u, 1u, 0x62u, 4u, 0u);
    }
    if (mode >= 14 && mode < 22) {
        uint32_t endpoint = (uint32_t)(mode - 14);
        uint32_t port = endpoint / 4u;
        uint32_t socket = endpoint % 4u + 1u;
        uint8_t seed = (uint8_t)(0x31u + endpoint * 17u);
        if (socket != 1u) {
            inst->pad.multitap[port] = 1u;
        }
        schway_span span;
        if (schway_get_memcard(inst, port + 1u, socket, &span) != SCHWAY_STATUS_OK ||
            span.data == NULL || span.size != SCHWAY_MEMCARD_SIZE) {
            return 0;
        }
        const uint8_t *card_bytes = (const uint8_t *)span.data;
        for (uint32_t i = 0u; i < 128u; i++) {
            if (card_bytes[7u * 128u + i] != (uint8_t)(i * 29u + seed)) {
                return 0;
            }
        }
        return runner_test_card_write(inst, port, socket, (uint8_t)(seed + 1u), 1u, 0x08u);
    }
    if (mode == 22 || mode == 23) {
        inst->pad.multitap[0] = 1u;
        return runner_test_card_write(inst, 0u, 2u, 0xC1u, mode == 22 ? 3u : 4u, 0x08u);
    }
    if (mode >= 6 && mode < 14) {
        uint32_t endpoint = (uint32_t)(mode - 6);
        uint32_t port = endpoint / 4u;
        uint32_t socket = endpoint % 4u + 1u;
        if (socket != 1u) {
            inst->pad.multitap[port] = 1u;
        }
        return runner_test_card_write(inst, port, socket,
                                      (uint8_t)(0x31u + endpoint * 17u), 1u, 0x08u);
    }
    return 0;
}
#endif

/* Fills a 65-byte lowercase hex string with the digest of the last frame. Returns the exit
   status. The printers and the movie writer both consume it, so every hash line stays one
   definition. */
static int runner_frame_hash_hex(const schway *inst, char hex[65])
{
    schway_video v;
    memset(&v, 0, sizeof v);
    v.size = (uint32_t)sizeof v;
    schway_status st = schway_get_video(inst, &v);
    if (st != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: schway_get_video failed: %s\n",
                schway_status_string(st));
        return SCHWAY__EXIT_FAILURE;
    }
    if (!schway__runner_frame_hash(&v, hex)) {
        fprintf(stderr, "schwaystation-run: unexpected video format\n");
        return SCHWAY__EXIT_FAILURE;
    }
    return SCHWAY__EXIT_OK;
}

/* Prints the hash line for the frame just run. Returns the exit status. */
static int print_hash(const schway *inst, uint32_t frames)
{
    char hex[65];
    int status = runner_frame_hash_hex(inst, hex);
    if (status != SCHWAY__EXIT_OK) {
        return status;
    }
    printf("frame %lu sha256 %s\n", (unsigned long)frames, hex);
    return SCHWAY__EXIT_OK;
}

/* One PAL frame can produce at most 887 native stereo pairs (docs/runner.md).
   Drain once after each selected frame, then hash only the pairs actually written. */
static int hash_audio_frame(schway *inst, schway__sha256 *state
#ifdef SCHWAY_RUN_TEST_HOOKS
                            , int force_failure, FILE *capture
#endif
)
{
    enum { RUNNER_AUDIO_MAX_PAIRS = 887u };
    int16_t samples[2u * RUNNER_AUDIO_MAX_PAIRS];
    uint8_t bytes[4u * RUNNER_AUDIO_MAX_PAIRS];
    schway_audio io;
    memset(&io, 0, sizeof io);
    io.size = (uint32_t)sizeof io;
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (force_failure) {
        io.size = 0u;
    }
#endif
    io.samples = samples;
    io.capacity = RUNNER_AUDIO_MAX_PAIRS;
    schway_status st = schway_get_audio(inst, &io);
    if (st != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: schway_get_audio failed: %s\n",
                schway_status_string(st));
        return SCHWAY__EXIT_FAILURE;
    }
    if (io.written > io.capacity || io.dropped != 0u) {
        fprintf(stderr, "schwaystation-run: audio drain lost or exceeded its bounded frame buffer\n");
        return SCHWAY__EXIT_FAILURE;
    }
    for (uint32_t i = 0u; i < io.written; i++) {
        uint16_t left = (uint16_t)samples[2u * i];
        uint16_t right = (uint16_t)samples[2u * i + 1u];
        bytes[4u * i] = (uint8_t)left;
        bytes[4u * i + 1u] = (uint8_t)(left >> 8);
        bytes[4u * i + 2u] = (uint8_t)right;
        bytes[4u * i + 3u] = (uint8_t)(right >> 8);
    }
    schway__sha256_update(state, bytes, 4u * (size_t)io.written);
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (capture != NULL && fwrite(bytes, 1u, 4u * (size_t)io.written, capture) !=
                               4u * (size_t)io.written) {
        fprintf(stderr, "schwaystation-run: cannot write test audio capture\n");
        return SCHWAY__EXIT_FAILURE;
    }
#endif
    return SCHWAY__EXIT_OK;
}

/* schway__sha256_final mutates its accumulator, so the audio digest is finalised once into a
   65-byte lowercase hex string. The printed line and the movie trailer consume the same local. */
static void runner_audio_hash_hex(schway__sha256 *state, char hex[65])
{
    uint8_t digest[32];
    schway__sha256_final(state, digest);
    schway__sha256_hex(digest, hex);
}

static int print_audio_hash(const char *hex)
{
    printf("audio sha256 %s\n", hex);
    return SCHWAY__EXIT_OK;
}

/* The standalone executable's bytes, hashed exactly as read, so a movie can name its content. */
static void runner_content_digest(const uint8_t *bytes, size_t size, uint8_t digest[32])
{
    schway__sha256 state;
    schway__sha256_init(&state);
    schway__sha256_update(&state, bytes, size);
    schway__sha256_final(&state, digest);
}

/* The state's header: magic, format, behaviour revision, total size and body CRC-32, 24 bytes
   (docs/embedding.md). The hash covers the body only, so it does not depend on the format number,
   the behaviour revision or the checksum. */
#define STATE_HEADER_SIZE 24u

/* Fills a 65-byte lowercase hex string with the SHA-256 of the saved state after its header.
   The runner may allocate; the core does not. Returns the exit status. */
static int runner_state_hash_hex(const schway *inst, const schway__host_cheats *cheats,
                                 int include_cheats, char hex[65])
{
    size_t size = schway_state_size(inst);
    uint8_t *buf = size > STATE_HEADER_SIZE ? (uint8_t *)malloc(size) : NULL;
    uint8_t cheat_state[SCHWAY_HOST_CHEAT_SERIALIZED_SIZE];
    if (buf == NULL) {
        fprintf(stderr, "schwaystation-run: cannot size the state\n");
        return SCHWAY__EXIT_FAILURE;
    }
    if (include_cheats &&
        !schway__host_cheats_encode(cheats, cheat_state, sizeof cheat_state)) {
        fprintf(stderr, "schwaystation-run: cannot encode cheat state for hashing\n");
        free(buf);
        return SCHWAY__EXIT_FAILURE;
    }
    schway_status st = schway_save_state(inst, buf, size);
    if (st != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: schway_save_state failed: %s\n",
                schway_status_string(st));
        free(buf);
        return SCHWAY__EXIT_FAILURE;
    }
    schway__sha256 s;
    uint8_t digest[32];
    schway__sha256_init(&s);
    schway__sha256_update(&s, buf + STATE_HEADER_SIZE, size - STATE_HEADER_SIZE);
    if (include_cheats) {
        static const char domain[] = "schwaystation-run/cheat-state";
        const uint8_t version = 1u;
        schway__sha256_update(&s, domain, sizeof domain - 1u);
        schway__sha256_update(&s, &version, sizeof version);
        schway__sha256_update(&s, cheat_state, sizeof cheat_state);
    }
    schway__sha256_final(&s, digest);
    schway__sha256_hex(digest, hex);
    free(buf);
    return SCHWAY__EXIT_OK;
}

static int print_state_hash(const schway *inst, const schway__host_cheats *cheats,
                            int include_cheats)
{
    char hex[65];
    int status = runner_state_hash_hex(inst, cheats, include_cheats, hex);
    if (status != SCHWAY__EXIT_OK) {
        return status;
    }
    printf("state sha256 %s\n", hex);
    return SCHWAY__EXIT_OK;
}

/* The saved frame number, read through the state visitor's instance.frame field (8 bytes). */
static void state_frame_field(void *user, const char *name, const void *data, uint32_t count,
                              uint32_t width)
{
    if (strcmp(name, "instance.frame") == 0 && count == 1u && width == 8u) {
        memcpy(user, data, 8u);
    }
}

/* Loads one ordinary state before frame 1 and reports the frame to start after.
   Returns the exit status: 1 for a missing or unreadable file, 5 for a rejected
   state or one above RUNNER_STATE_MAX_BYTES, and 2 when the saved frame is not
   before the run's frame count. The runner may allocate; the core does not. */
static int runner_load_state(schway *inst, const char *path, uint32_t frames,
                             uint32_t *start_frame)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL) {
        fprintf(stderr, "schwaystation-run: cannot read state %s\n", path);
        return SCHWAY__EXIT_FAILURE;
    }
    long file_size;
    if (fseek(file, 0L, SEEK_END) != 0 || (file_size = ftell(file)) < 0L ||
        fseek(file, 0L, SEEK_SET) != 0) {
        (void)fclose(file);
        fprintf(stderr, "schwaystation-run: cannot read state %s\n", path);
        return SCHWAY__EXIT_FAILURE;
    }
    if ((unsigned long)file_size > (unsigned long)RUNNER_STATE_MAX_BYTES) {
        (void)fclose(file);
        fprintf(stderr, "schwaystation-run: state %s exceeds 4194304 bytes\n", path);
        return SCHWAY__EXIT_STATE;
    }
    size_t size = (size_t)file_size;
    uint8_t *bytes = size != 0u ? (uint8_t *)malloc(size) : NULL;
    if (bytes == NULL) {
        (void)fclose(file);
        fprintf(stderr, "schwaystation-run: state %s is empty or memory ran out\n", path);
        return SCHWAY__EXIT_STATE;
    }
    size_t count = fread(bytes, 1u, size, file);
    int read_error = ferror(file);
    int close_error = fclose(file);
    if (count != size || read_error || close_error != 0) {
        free(bytes);
        fprintf(stderr, "schwaystation-run: cannot read state %s\n", path);
        return SCHWAY__EXIT_STATE;
    }
    schway_status st = schway_load_state(inst, bytes, size);
    if (st != SCHWAY_STATUS_OK) {
        free(bytes);
        fprintf(stderr, "schwaystation-run: rejected state %s: %s\n", path,
                schway_status_string(st));
        return SCHWAY__EXIT_STATE;
    }
    uint64_t saved_frame = 0u;
    if (schway_state_visit(inst, state_frame_field, &saved_frame) != SCHWAY_STATUS_OK) {
        free(bytes);
        fprintf(stderr, "schwaystation-run: cannot read the saved frame of %s\n", path);
        return SCHWAY__EXIT_STATE;
    }
    free(bytes);
    if (saved_frame >= (uint64_t)frames) {
        return usage("--load-state frame is not before --frames");
    }
    *start_frame = (uint32_t)(saved_frame + 1u);
    return SCHWAY__EXIT_OK;
}

/* Writes one ordinary state to path through the atomic card writer. Returns the
   exit status: 0 on success, 1 on any failure. */
static int runner_write_state(schway *inst, const char *path)
{
    size_t size = schway_state_size(inst);
    uint8_t *bytes = size != 0u ? (uint8_t *)malloc(size) : NULL;
    if (bytes == NULL) {
        fprintf(stderr, "schwaystation-run: cannot size the state\n");
        return SCHWAY__EXIT_FAILURE;
    }
    schway_status st = schway_save_state(inst, bytes, size);
    if (st != SCHWAY_STATUS_OK) {
        free(bytes);
        fprintf(stderr, "schwaystation-run: schway_save_state failed: %s\n",
                schway_status_string(st));
        return SCHWAY__EXIT_FAILURE;
    }
    schway_host_card_status save_status = schway_host_file_save_atomic(path, bytes, size);
    free(bytes);
    if (save_status != SCHWAY_HOST_CARD_OK) {
        fprintf(stderr, "schwaystation-run: cannot write state %s\n", path);
        return SCHWAY__EXIT_FAILURE;
    }
    return SCHWAY__EXIT_OK;
}

/* A bounded disc identity for save states: the first 16 user-data sectors of the
   first data track plus the ISO9660 boot name. The core refuses to save or load a
   disc-backed state without one, so a disc continuation needs this before
   schway_open_disc. With a disc serial present this is the adapter's rule; the
   runner also accepts a serial-less homebrew disc, which the adapter refuses. */
enum { RUNNER_DISC_IDENTITY_SECTORS = 16u, RUNNER_DISC_USER_DATA_BYTES = 2048u };

static int runner_disc_identity(const schway_disc *source, const char *path,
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
    boot_name_size = (size_t)(boot_name_end - probe.boot_name);
    memset(&toc, 0, sizeof toc);
    toc.size = (uint32_t)sizeof toc;
    if (source->toc(source->user, &toc) == 0u || toc.track_count > SCHWAY_DISC_MAX_TRACKS) {
        goto cleanup;
    }
    for (uint32_t i = 0u; i < toc.track_count; i++) {
        const schway_disc_track *track = &toc.tracks[i];
        if (track->type == SCHWAY_DISC_TRACK_MODE1 || track->type == SCHWAY_DISC_TRACK_MODE2) {
            data_track = track;
            break;
        }
    }
    if (data_track == NULL || data_track->leadout < data_track->index1 ||
        data_track->leadout - data_track->index1 < RUNNER_DISC_IDENTITY_SECTORS) {
        goto cleanup;
    }
    data_offset = data_track->type == SCHWAY_DISC_TRACK_MODE1 ? 16u : 24u;
    schway__sha256_init(&hash);
    for (uint32_t i = 0u; i < RUNNER_DISC_IDENTITY_SECTORS; i++) {
        const uint32_t lba = data_track->index1 + i;
        memset(sector, 0, sizeof sector);
        memset(subcode, 0, sizeof subcode);
        if (source->read_sector(source->user, lba, sector, subcode) == 0u) {
            goto cleanup;
        }
        schway__sha256_update(&hash, sector + data_offset, RUNNER_DISC_USER_DATA_BYTES);
    }
    schway__sha256_update(&hash, probe.boot_name, boot_name_size);
    schway__sha256_final(&hash, identity);
    ok = 1;
cleanup:
    schway__disc_probe_dispose(&probe);
    return ok;
}

/* Appends one lag marker to the movie being recorded. Returns 0 on memory failure. */
static int runner_movie_add_lag(schway__movie *movie, uint32_t frame)
{
    if (movie->lag_count == movie->lag_capacity) {
        size_t next = movie->lag_capacity == 0u ? 16u : movie->lag_capacity * 2u;
        if (next > FRAMES_MAX) {
            next = FRAMES_MAX;
        }
        if (next > SIZE_MAX / sizeof *movie->lag_frames) {
            return 0;
        }
        uint32_t *grown =
            (uint32_t *)realloc(movie->lag_frames, next * sizeof *movie->lag_frames);
        if (grown == NULL) {
            return 0;
        }
        movie->lag_frames = grown;
        movie->lag_capacity = next;
    }
    movie->lag_frames[movie->lag_count++] = frame;
    return 1;
}

/* Fills the trailer, formats the recorded movie and writes it through the atomic card writer.
   Returns the run status, changed to 1 only while it is still 0. */
static int runner_record_movie(schway *inst, const options *opt, schway__movie *movie,
                               uint32_t ran, const char *stop, uint32_t lag_total,
                               const char *audio_hex, int status)
{
    movie->frames = ran;
    schway__movie_set_stop(movie, stop);
    movie->lag_total = lag_total;
    movie->has_state_hash = movie->identity.disc_count == 0u ? 1 : 0;
    memcpy(movie->hash_audio, audio_hex, SCHWAY__MOVIE_HEX_BYTES);
    int movie_status = runner_frame_hash_hex(inst, movie->hash_frame);
    if (movie_status == SCHWAY__EXIT_OK && movie->has_state_hash != 0) {
        movie_status = runner_state_hash_hex(inst, &opt->cheats, opt->cheat_count != 0u,
                                             movie->hash_state);
    }
    if (movie_status == SCHWAY__EXIT_OK) {
        size_t size = 0u;
        char *bytes = schway__movie_format(movie, &size);
        if (bytes == NULL) {
            fprintf(stderr, "schwaystation-run: cannot format movie %s\n", opt->record_movie);
            movie_status = SCHWAY__EXIT_FAILURE;
        } else {
            schway_host_card_status save_status =
                schway_host_file_save_atomic(opt->record_movie, bytes, size);
            free(bytes);
            if (save_status != SCHWAY_HOST_CARD_OK) {
                fprintf(stderr, "schwaystation-run: cannot write movie %s\n", opt->record_movie);
                movie_status = SCHWAY__EXIT_FAILURE;
            }
        }
    }
    return status == SCHWAY__EXIT_OK ? movie_status : status;
}

/* Hashes all native VRAM as row-major little-endian RGB555 words. Bit 15 is
   the console mask/semi-transparency flag, not a colour channel. */
static int print_vram_hash(const schway *inst)
{
    enum { VRAM_WORDS = 1024u * 512u, VRAM_BYTES = VRAM_WORDS * 2u };
    schway_span span;
    memset(&span, 0, sizeof span);
    schway_status st = schway_get_vram(inst, &span);
    if (st != SCHWAY_STATUS_OK || span.data == NULL || span.size != VRAM_BYTES) {
        fprintf(stderr, "schwaystation-run: cannot read the complete VRAM span\n");
        return SCHWAY__EXIT_FAILURE;
    }

    const uint16_t *words = (const uint16_t *)span.data;
    schway__sha256 state;
    uint8_t digest[32];
    char hex[65];
    uint8_t bytes[256];
    schway__sha256_init(&state);
    for (size_t base = 0u; base < VRAM_WORDS; base += sizeof bytes / 2u) {
        size_t count = VRAM_WORDS - base;
        if (count > sizeof bytes / 2u) {
            count = sizeof bytes / 2u;
        }
        for (size_t i = 0u; i < count; i++) {
            uint16_t word = (uint16_t)(words[base + i] & 0x7fffu);
            bytes[2u * i] = (uint8_t)word;
            bytes[2u * i + 1u] = (uint8_t)(word >> 8);
        }
        schway__sha256_update(&state, bytes, count * 2u);
    }
    schway__sha256_final(&state, digest);
    schway__sha256_hex(digest, hex);
    printf("vram sha256 %s\n", hex);
    return SCHWAY__EXIT_OK;
}

/* Writes the frame just run to path as a PNG. The file is built in memory
   and written with one fwrite; a file that cannot be written in full is
   removed. Returns the exit status. */
static int write_png(const schway *inst, const char *path)
{
    schway_video v;
    memset(&v, 0, sizeof v);
    v.size = (uint32_t)sizeof v;
    schway_status st = schway_get_video(inst, &v);
    if (st != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: schway_get_video failed: %s\n",
                schway_status_string(st));
        return SCHWAY__EXIT_FAILURE;
    }
    if (!schway_host_video_valid(&v)) {
        fprintf(stderr, "schwaystation-run: unexpected video format\n");
        return SCHWAY__EXIT_FAILURE;
    }
    size_t size = schway__png_size(v.width, v.height);
    if (size == 0u) {
        fprintf(stderr, "schwaystation-run: unexpected video format\n");
        return SCHWAY__EXIT_FAILURE;
    }
    size_t count = (size_t)v.width * v.height;
    uint32_t *xrgb = (uint32_t *)malloc(count * sizeof *xrgb);
    uint8_t *rgb = (uint8_t *)malloc(count * 3u);
    uint8_t *file = (uint8_t *)malloc(size);
    int status = SCHWAY__EXIT_OK;
    if (xrgb == NULL || rgb == NULL || file == NULL) {
        fprintf(stderr, "schwaystation-run: out of memory\n");
        status = SCHWAY__EXIT_FAILURE;
    } else {
        size_t n = 0u;
        if (schway_host_xrgb8888_frame(&v, xrgb, v.width)) {
            for (size_t i = 0; i < count; i++) {
                rgb[3u * i] = (uint8_t)(xrgb[i] >> 16);
                rgb[3u * i + 1u] = (uint8_t)(xrgb[i] >> 8);
                rgb[3u * i + 2u] = (uint8_t)xrgb[i];
            }
            n = schway__png_write(file, size, rgb, v.width, v.height);
        }
        if (n == 0u) {
            fprintf(stderr, "schwaystation-run: unexpected video format\n");
            status = SCHWAY__EXIT_FAILURE;
        }
        FILE *f = n != 0u ? fopen(path, "wb") : NULL;
        int ok = f != NULL && fwrite(file, 1, n, f) == n;
        if (f != NULL && fclose(f) != 0) {
            ok = 0;
        }
        if (n != 0u && !ok) {
            fprintf(stderr, "schwaystation-run: cannot write %s\n", path);
            if (f != NULL) {
                (void)remove(path);
            }
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    free(xrgb);
    free(rgb);
    free(file);
    return status;
}

/* The guest's text, collected a line at a time. A line is the bytes up to a
   0Ah, which is not part of it; other non-text bytes are replaced with '?'. */
typedef struct tty_lines {
    uint8_t line[TTY_LINE_MAX];
    uint32_t len;
} tty_lines;

static void tty_emit(tty_lines *t)
{
    fputs("tty ", stdout);
    (void)fwrite(t->line, 1u, t->len, stdout);
    fputc('\n', stdout);
    t->len = 0u;
}

/* Drains the instance's TTY ring (4 KiB, so one call takes all of it) and
   prints each line that is now complete. A line over TTY_LINE_MAX bytes is
   printed in pieces, so a guest that never ends a line cannot grow memory. */
static void tty_drain(schway *inst, tty_lines *t)
{
    uint8_t bytes[4096];
    schway_tty io;
    memset(&io, 0, sizeof io);
    io.size = (uint32_t)sizeof io;
    io.bytes = bytes;
    io.capacity = (uint32_t)sizeof bytes;
    if (schway_get_tty(inst, &io) != SCHWAY_STATUS_OK) {
        return;
    }
    for (uint32_t i = 0; i < io.written; i++) {
        if (bytes[i] == 0x0Au) {
            tty_emit(t);
        } else {
            if (t->len == TTY_LINE_MAX) {
                tty_emit(t);
            }
            t->line[t->len++] = schway__runner_tty_byte(bytes[i]);
        }
    }
}

/* The program counter, read through the state visitor's cpu.pc field. */
static void pc_field(void *user, const char *name, const void *data, uint32_t count,
                     uint32_t width)
{
    if (strcmp(name, "cpu.pc") == 0 && count == 1u && width == 4u) {
        memcpy(user, data, 4u);
    }
}

static uint32_t guest_pc(const schway *inst)
{
    uint32_t pc = 0u;
    (void)schway_state_visit(inst, pc_field, &pc);
    return pc;
}

/* The bus's unbuilt-device counters and the last unbuilt access, read through the state visitor. */
typedef struct unbuilt_view {
    uint32_t n[SCHWAY_DEVICE_UNMAPPED + 1u];
    uint32_t last_dev;
    uint32_t last_pc;
} unbuilt_view;

static void unbuilt_field(void *user, const char *name, const void *data, uint32_t count,
                          uint32_t width)
{
    unbuilt_view *v = (unbuilt_view *)user;
    if (width != 4u) {
        return;
    }
    if (strcmp(name, "bus.unbuilt_n") == 0 && count == SCHWAY_DEVICE_UNMAPPED + 1u) {
        memcpy(v->n, data, sizeof v->n);
    } else if (strcmp(name, "bus.last_unbuilt.dev") == 0 && count == 1u) {
        memcpy(&v->last_dev, data, 4u);
    } else if (strcmp(name, "bus.last_unbuilt.pc") == 0 && count == 1u) {
        memcpy(&v->last_pc, data, 4u);
    }
}

/* Prints the unbuilt line when any device that is not built has been accessed: the last such device,
   how many times it was, and the program counter of the last access. */
static void print_unbuilt(const schway *inst)
{
    unbuilt_view v;
    memset(&v, 0, sizeof v);
    if (schway_state_visit(inst, unbuilt_field, &v) != SCHWAY_STATUS_OK) {
        return;
    }
    uint32_t any = 0u;
    for (size_t i = 0; i < sizeof v.n / sizeof v.n[0]; i++) {
        any |= v.n[i];
    }
    if (any == 0u || v.last_dev >= sizeof v.n / sizeof v.n[0]) {
        return;
    }
    printf("unbuilt dev=%s n=%lu last_pc=0x%08lx\n", schway__trace_device_name(v.last_dev),
           (unsigned long)v.n[v.last_dev], (unsigned long)v.last_pc);
}

/* The first-fault line, from the core's fault record: 1 when there was a fault to print. */
static int print_fault(const schway *inst)
{
    schway_fault f;
    memset(&f, 0, sizeof f);
    f.size = (uint32_t)sizeof f;
    if (schway_get_fault(inst, &f) != SCHWAY_STATUS_OK || f.kind == SCHWAY_FAULT_NONE) {
        return 0;
    }
    printf("fault frame=%llu line=%lu dot=%lu pc=0x%08lx op=0x%08lx addr=0x%08lx width=%lu dev=%s "
           "kind=%s\n",
           (unsigned long long)f.frame, (unsigned long)f.line, (unsigned long)f.dot,
           (unsigned long)f.pc, (unsigned long)f.opcode, (unsigned long)f.addr,
           (unsigned long)f.width, schway__trace_device_name(f.device),
           schway__trace_kind_name(f.kind));
    return 1;
}

/* The trace ring, oldest record first, one twelve-field line each. */
static void print_tail(const schway *inst)
{
    schway_trace r;
    char line[SCHWAY__TRACE_LINE_MAX];
    memset(&r, 0, sizeof r);
    r.size = (uint32_t)sizeof r;
    for (uint32_t i = 0; schway_get_trace(inst, i, &r) == SCHWAY_STATUS_OK; i++) {
        if (schway__trace_write_record(line, sizeof line, &r) < 0) {
            return;
        }
        puts(line);
    }
}

/* Runs the frames. The bench samples take 4 bytes per frame, so they are
   on the heap. Returns the exit status. */
static int run(const options *opt)
{
    schway__input_movie movie;
    memset(&movie, 0, sizeof movie);
    schway__input_movie imported;
    memset(&imported, 0, sizeof imported);
    if (opt->inputs != NULL) {
        schway__inputs_error error;
        memset(&error, 0, sizeof error);
        schway__inputs_status input_status = schway__inputs_load(opt->inputs, &movie, &error);
        if (input_status != SCHWAY__INPUTS_OK) {
            if (input_status == SCHWAY__INPUTS_INVALID) {
                fprintf(stderr, "schwaystation-run: invalid input movie");
                if (error.line != 0u) {
                    fprintf(stderr, " at line %lu", (unsigned long)error.line);
                }
                if (error.reason != NULL) {
                    fprintf(stderr, ": %s", error.reason);
                }
                fputc('\n', stderr);
                runner_print_synopsis(stderr);
                return SCHWAY__EXIT_USAGE;
            }
            fprintf(stderr, "schwaystation-run: %s\n",
                    input_status == SCHWAY__INPUTS_MEMORY ? "out of memory" :
                                                           "cannot read input movie");
            return SCHWAY__EXIT_FAILURE;
        }
    }
    /* The import is a pure translation, validated in full before the instance exists: a malformed
       or unsupported movie refuses before frame one with exit status 9. */
    if (opt->import_pjm != NULL || opt->import_bk2 != NULL) {
        const char *import_path = opt->import_bk2 != NULL ? opt->import_bk2 : opt->import_pjm;
        schway__import_error import_error;
        memset(&import_error, 0, sizeof import_error);
        schway__import_status import_status =
            opt->import_bk2 != NULL
                ? schway__import_bk2(opt->import_bk2, &imported, &import_error)
                : schway__import_pjm(opt->import_pjm, &imported, &import_error);
        if (import_status != SCHWAY__IMPORT_OK) {
            if (import_status == SCHWAY__IMPORT_INVALID) {
                fprintf(stderr, "schwaystation-run: invalid movie %s", import_path);
                if (import_error.line != 0u) {
                    fprintf(stderr, " at line %lu", (unsigned long)import_error.line);
                }
                if (import_error.message[0] != '\0') {
                    fprintf(stderr, ": %s", import_error.message);
                }
                fputc('\n', stderr);
                return SCHWAY__EXIT_MOVIE;
            }
            fprintf(stderr, "schwaystation-run: %s movie %s\n",
                    import_status == SCHWAY__IMPORT_MEMORY ? "out of memory reading" :
                                                             "cannot read",
                    import_path);
            return SCHWAY__EXIT_FAILURE;
        }
    }
    /* The movie is parsed and validated in full before the instance exists or a frame runs, so a
       structural refusal costs no execution. Its length and profile are only known after the load. */
    schway__movie replay;
    memset(&replay, 0, sizeof replay);
    uint32_t run_frames = opt->frames;
    uint32_t multitap[2] = {opt->multitap[0], opt->multitap[1]};
    if (opt->replay_movie != NULL) {
        schway__movie_error movie_error;
        memset(&movie_error, 0, sizeof movie_error);
        schway__movie_status movie_status = schway__movie_load(opt->replay_movie, &replay,
                                                               &movie_error);
        if (movie_status != SCHWAY__MOVIE_OK) {
            if (movie_status == SCHWAY__MOVIE_INVALID) {
                fprintf(stderr, "schwaystation-run: invalid movie %s", opt->replay_movie);
                if (movie_error.line != 0u) {
                    fprintf(stderr, " at line %lu", (unsigned long)movie_error.line);
                }
                if (movie_error.message[0] != '\0') {
                    fprintf(stderr, ": %s", movie_error.message);
                }
                fputc('\n', stderr);
                return SCHWAY__EXIT_MOVIE;
            }
            fprintf(stderr, "schwaystation-run: %s movie %s\n",
                    movie_status == SCHWAY__MOVIE_MEMORY ? "out of memory reading" :
                                                           "cannot read",
                    opt->replay_movie);
            return SCHWAY__EXIT_FAILURE;
        }
        /* An explicit run length above the movie's own is a usage error; an absent value takes the
           movie's length and a smaller value replays a prefix. */
        if (opt->frames != 0u && opt->frames > replay.frames) {
            schway__movie_release(&replay);
            return usage("--frames N must not exceed the movie's frame count");
        }
        run_frames = opt->frames != 0u ? opt->frames : replay.frames;
        if (opt->png_frame > run_frames) {
            schway__movie_release(&replay);
            return usage("--png N must not exceed --frames");
        }
        if (opt->state_frame > run_frames) {
            schway__movie_release(&replay);
            return usage("--state-at-frame N must not exceed --frames");
        }
        /* The movie's recorded profile wins; an explicit option that would change it is refused. */
        uint32_t movie_board = replay.profile.board != 0u ? replay.profile.board : SCHWAY_BOARD_PU18;
        uint32_t cli_board = opt->board != 0u ? opt->board : SCHWAY_BOARD_PU18;
        if ((opt->machine_set && cli_board != movie_board) ||
            (opt->region_set && opt->region != 0u && opt->region != replay.profile.region) ||
            (opt->multitap_set[0] && opt->multitap[0] != replay.profile.multitap[0]) ||
            (opt->multitap_set[1] && opt->multitap[1] != replay.profile.multitap[1])) {
            schway__movie_release(&replay);
            return usage("--replay-movie's recorded machine, region or multitap differs from the "
                         "explicit option");
        }
        multitap[0] = replay.profile.multitap[0];
        multitap[1] = replay.profile.multitap[1];
    }
    uint8_t *bios = NULL;
    if (opt->bios != NULL) {
        bios = runner_read_bios_file(opt->bios);
        if (bios == NULL) {
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return SCHWAY__EXIT_FAILURE;
        }
    }
    uint8_t *exe = NULL;
    size_t exe_size = 0;
    if (opt->exe != NULL) {
        exe = schway__read_exe_file(opt->exe, &exe_size);
        if (exe == NULL) {
            free(bios);
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return SCHWAY__EXIT_FAILURE;
        }
    }
    uint32_t *samples = NULL;
    if (opt->bench) {
        samples = (uint32_t *)malloc(schway__bench_bytes(opt->frames));
        if (samples == NULL) {
            fprintf(stderr, "schwaystation-run: out of memory\n");
            free(bios);
            free(exe);
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return SCHWAY__EXIT_FAILURE;
        }
    }
    schway_disc_image *disc_image = NULL;
    uint32_t disc_count = 0u;
    if (opt->disc != NULL) {
        schway_disc_image_error error;
        memset(&error, 0, sizeof error);
        schway_disc_image_status image_status =
            schway_disc_image_open(opt->disc, &disc_image, &error);
        if (image_status != SCHWAY_DISC_IMAGE_OK) {
            fprintf(stderr, "schwaystation-run: disc: %s",
                    error.message[0] != '\0' ? error.message :
                    schway_disc_image_status_string(image_status));
            if (error.line != 0u) {
                fprintf(stderr, " at line %lu", (unsigned long)error.line);
            }
            fputc('\n', stderr);
            free(samples);
            free(bios);
            free(exe);
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return image_status == SCHWAY_DISC_IMAGE_UNSUPPORTED ?
                   SCHWAY__EXIT_UNSUPPORTED : SCHWAY__EXIT_FAILURE;
        }
        disc_count = schway_disc_image_count(disc_image);
    }
    if (opt->patch != NULL) {
        schway_disc_patch_report report;
        schway_disc_patch_error error;
        memset(&report, 0, sizeof report);
        report.size = (uint32_t)sizeof report;
        memset(&error, 0, sizeof error);
        error.size = (uint32_t)sizeof error;
        schway_disc_patch_status patch_status =
            runner_patch_load_image(opt, disc_image, &report, &error);
        if (patch_status != SCHWAY_DISC_PATCH_OK) {
            fprintf(stderr, "schwaystation-run: patch: %s\n",
                    error.message[0] != '\0' ? error.message : "patch refused");
            schway_disc_image_close(disc_image);
            free(samples);
            free(bios);
            free(exe);
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return patch_status == SCHWAY_DISC_PATCH_UNSUPPORTED ?
                   SCHWAY__EXIT_UNSUPPORTED :
                   patch_status == SCHWAY_DISC_PATCH_BAD_ARGUMENT ?
                   SCHWAY__EXIT_USAGE : SCHWAY__EXIT_FAILURE;
        }
        runner_print_patch_report(&report);
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt->test_patch_sector_zero) {
            const schway_disc *disc = schway_disc_image_disc(disc_image);
            uint8_t sector[2352];
            uint8_t subcode[96];
            if (disc == NULL || disc->read_sector == NULL ||
                disc->read_sector(disc->user, 0u, sector, subcode) == 0u) {
                fprintf(stderr, "schwaystation-run: patch test provider read failed\n");
                schway_disc_image_close(disc_image);
                free(samples);
                free(bios);
                free(exe);
                schway__movie_release(&replay);
                schway__inputs_release(&movie);
                schway__inputs_release(&imported);
                return SCHWAY__EXIT_FAILURE;
            }
            printf("patch test sector0 byte24=%02X\n", (unsigned)sector[24]);
        }
#endif
    }
    if (opt->inputs != NULL) {
        schway__inputs_error error;
        schway__inputs_status input_status =
            schway__inputs_validate_disc_controls(&movie, disc_count, &error);
        if (input_status != SCHWAY__INPUTS_OK) {
            fprintf(stderr, "schwaystation-run: invalid input movie");
            if (error.line != 0u) fprintf(stderr, " at line %lu", (unsigned long)error.line);
            if (error.reason != NULL) fprintf(stderr, ": %s", error.reason);
            fputc('\n', stderr);
            runner_print_synopsis(stderr);
            schway_disc_image_close(disc_image);
            free(samples);
            free(bios);
            free(exe);
            schway__movie_release(&replay);
            schway__inputs_release(&movie);
        schway__inputs_release(&imported);
            return SCHWAY__EXIT_USAGE;
        }
    }
    uint32_t disc_licence_area = SCHWAY_LICENCE_NONE;
    uint32_t exe_licence_area = SCHWAY_LICENCE_NONE;
    int disc_boot_exe_eligible = 0;
    char identity_serial[16] = "";
    if (exe != NULL) {
        schway_exe_info info;
        memset(&info, 0, sizeof info);
        info.size = (uint32_t)sizeof info;
        if (schway_probe_exe(exe, exe_size, &info) == SCHWAY_STATUS_OK) {
            exe_licence_area = info.licence_area;
        }
    }
    if (opt->disc != NULL) {
        schway_host_disc_probe identity;
        schway_host_disc_probe_status probe_status =
            schway__disc_probe_region(opt->disc, &identity);
        if (probe_status == SCHWAY_HOST_DISC_PROBE_OK) {
            memcpy(identity_serial, identity.serial, sizeof identity_serial);
            identity_serial[sizeof identity_serial - 1u] = '\0';
            disc_licence_area = identity.licence_area;
            schway_exe_info info;
            memset(&info, 0, sizeof info);
            info.size = (uint32_t)sizeof info;
            if (schway_probe_exe(identity.exe_bytes, identity.exe_size, &info) ==
                SCHWAY_STATUS_OK) {
                exe_licence_area = info.licence_area;
                disc_boot_exe_eligible = 1;
            }
            schway__disc_probe_dispose(&identity);
        }
    }
    if (opt->boot_fast && !disc_boot_exe_eligible) {
        schway_disc_image_close(disc_image);
        free(samples);
        free(bios);
        free(exe);
        schway__movie_release(&replay);
        schway__inputs_release(&movie);
        schway__inputs_release(&imported);
        return usage("--boot fast needs an eligible disc boot executable");
    }
    schway__region_resolution region_resolution = schway__region_resolve(
        identity_serial, disc_licence_area, exe_licence_area);
    uint32_t selected_region = opt->region_set && opt->region != 0u ?
                               opt->region : region_resolution.region;
    if (region_resolution.disagreements != 0u) {
        fprintf(stderr,
                "schwaystation-run: region hint disagreement: serial=%s disc=%s exe=%s; selected=%s\n",
                runner_region_hint_name(region_resolution.serial_region),
                runner_region_hint_name(region_resolution.disc_region),
                runner_region_hint_name(region_resolution.exe_region),
                runner_region_name(selected_region));
    }
    schway_config cfg;
    memset(&cfg, 0, sizeof cfg);
    cfg.size = (uint32_t)sizeof cfg;
    cfg.allocator.alloc = run_alloc;
    cfg.allocator.free = run_free;
    schway *inst = NULL;
    schway_status st = schway_create(&cfg, &inst);
    if (st != SCHWAY_STATUS_OK) {
        fprintf(stderr, "schwaystation-run: schway_create failed: %s\n",
                schway_status_string(st));
        free(samples);
        free(bios);
        free(exe);
        schway_disc_image_close(disc_image);
        schway__movie_release(&replay);
        schway__inputs_release(&movie);
        schway__inputs_release(&imported);
        return SCHWAY__EXIT_FAILURE;
    }
    int status = SCHWAY__EXIT_OK;
#ifdef SCHWAY_RUN_TEST_HOOKS
    FILE *audio_capture = NULL;
#endif
    runner_card_files card_files;
    memset(&card_files, 0, sizeof card_files);
    schway_profile profile;
    memset(&profile, 0, sizeof profile);
    /* A replay applies the movie's resolved profile exactly: board, region, flags and disc flags
       were recorded after auto-region and fast boot, and --tty never adds the debug-port flag. */
    if (status == SCHWAY__EXIT_OK && opt->replay_movie != NULL) {
        profile.size = (uint32_t)sizeof profile;
        profile.board = replay.profile.board != 0u ? replay.profile.board : SCHWAY_BOARD_PU18;
        profile.region = replay.profile.region;
        profile.flags = replay.profile.flags;
        profile.disc_flags = replay.profile.disc_flags;
        st = schway_set_profile(inst, &profile);
        if (st != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: schway_set_profile failed: %s\n",
                    schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        }
    } else if (status == SCHWAY__EXIT_OK &&
        (opt->region_set || opt->machine_set || opt->tty || opt->disc != NULL || opt->exe != NULL)) {
        profile.size = (uint32_t)sizeof profile;
        profile.region = selected_region;
        profile.flags = opt->tty ? SCHWAY_PROFILE_DEBUG_PORT : 0u;
        if (opt->board == SCHWAY_BOARD_PU7 || opt->board == SCHWAY_BOARD_PU8_EARLY) {
            profile.flags |= SCHWAY_PROFILE_GPU_V0;
        }
        profile.disc_flags = opt->disc != NULL ? SCHWAY_PROFILE_CD_LICENSED : 0u;
        profile.board = opt->board;
        st = schway_set_profile(inst, &profile);
        if (st != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: schway_set_profile failed: %s\n",
                    schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    if (status == SCHWAY__EXIT_OK && bios != NULL) {
        st = schway_load_bios(inst, bios, SCHWAY_BIOS_SIZE);
        if (st != SCHWAY_STATUS_OK) {
            schway__refuse_file(opt->bios, schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        } else {
            status = runner_print_bios_info(inst);
        }
    }
    if (status == SCHWAY__EXIT_OK && disc_image != NULL) {
        const schway_disc *source = schway_disc_image_disc(disc_image);
        if (source == NULL) {
            fprintf(stderr, "schwaystation-run: disc provider returned no initial image\n");
            status = SCHWAY__EXIT_FAILURE;
        } else {
            schway_disc descriptor;
            memset(&descriptor, 0, sizeof descriptor);
            memcpy(&descriptor, source,
                   source->size < sizeof descriptor ? (size_t)source->size : sizeof descriptor);
            /* A continuation needs the disc identity the core compares; compute it only
               when a state is written or read, and only when the provider has none. */
            if (source->identity_size == 0u &&
                (opt->state_frame != 0u || opt->load_state != NULL) &&
                runner_disc_identity(source, opt->disc, descriptor.identity_sha256)) {
                descriptor.identity_size = (uint32_t)sizeof descriptor.identity_sha256;
            }
            st = schway_open_disc(inst, &descriptor);
            if (st != SCHWAY_STATUS_OK) {
                fprintf(stderr, "schwaystation-run: schway_open_disc failed: %s\n",
                        schway_status_string(st));
                status = SCHWAY__EXIT_FAILURE;
            }
        }
    }
    /* Replay decides before any frame: compare the movie's recorded identities with the actual
       core revision, state format, BIOS and disc members. A mismatch runs no frame. */
    if (status == SCHWAY__EXIT_OK && opt->replay_movie != NULL) {
        schway_versions versions;
        memset(&versions, 0, sizeof versions);
        versions.size = (uint32_t)sizeof versions;
        schway__movie_identity actual;
        memset(&actual, 0, sizeof actual);
        schway__movie_error movie_error;
        memset(&movie_error, 0, sizeof movie_error);
        if (schway_get_versions(&versions) != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: cannot read the library versions for the movie\n");
            status = SCHWAY__EXIT_FAILURE;
        }
        if (status == SCHWAY__EXIT_OK && opt->bios != NULL) {
            schway_bios_info info;
            memset(&info, 0, sizeof info);
            info.size = (uint32_t)sizeof info;
            if (schway_get_bios_info(inst, &info) != SCHWAY_STATUS_OK) {
                fprintf(stderr, "schwaystation-run: cannot read the BIOS identity for the movie\n");
                status = SCHWAY__EXIT_FAILURE;
            } else {
                actual.bios_present = 1;
                memcpy(actual.bios, info.sha256, SCHWAY__MOVIE_DIGEST_BYTES);
            }
        }
        /* The standalone executable is content too: a replay of a different file is refused
           before any frame, including a prefix replay that skips the trailer comparison. */
        if (status == SCHWAY__EXIT_OK && opt->exe != NULL) {
            actual.content_present = 1;
            runner_content_digest(exe, exe_size, actual.content);
        }
        if (status == SCHWAY__EXIT_OK && disc_image != NULL) {
            uint32_t count = schway_disc_image_count(disc_image);
            actual.disc_count = count;
            for (uint32_t i = 0u; status == SCHWAY__EXIT_OK && i < count; i++) {
                const schway_disc *member = NULL;
                if (schway_disc_image_select(disc_image, i, &member) != SCHWAY_DISC_IMAGE_OK) {
                    member = NULL;
                }
                /* The member's own path, not the playlist: a probe of the .m3u finds no boot
                   record, so index 0 of an m3u must resolve like every other member. */
                const char *path = schway_disc_image_path(disc_image, i);
                if (!runner_disc_identity(member, path, actual.disc[i])) {
                    fprintf(stderr,
                            "schwaystation-run: cannot compute disc identity for the movie\n");
                    status = SCHWAY__EXIT_FAILURE;
                }
            }
            const schway_disc *restored = NULL;
            (void)schway_disc_image_select(disc_image, 0u, &restored);
        }
        if (status == SCHWAY__EXIT_OK) {
            schway__movie_status check_status = schway__movie_check(
                &replay, &actual, versions.behaviour_revision, versions.state_format, &movie_error);
            if (check_status != SCHWAY__MOVIE_OK) {
                fprintf(stderr, "schwaystation-run: movie %s: %s\n", opt->replay_movie,
                        movie_error.message);
                status = SCHWAY__EXIT_MOVIE;
            }
        }
        if (status == SCHWAY__EXIT_OK && replay.events.count != 0u) {
            schway__inputs_error control_error;
            memset(&control_error, 0, sizeof control_error);
            if (schway__inputs_validate_disc_controls(&replay.events, actual.disc_count,
                                                      &control_error) != SCHWAY__INPUTS_OK) {
                fprintf(stderr, "schwaystation-run: movie %s", opt->replay_movie);
                if (control_error.line != 0u) {
                    fprintf(stderr, " at line %lu", (unsigned long)control_error.line);
                }
                if (control_error.reason != NULL) {
                    fprintf(stderr, ": %s", control_error.reason);
                }
                fputc('\n', stderr);
                status = SCHWAY__EXIT_MOVIE;
            }
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->boot_fast) {
        profile.flags |= SCHWAY_PROFILE_FAST_BOOT;
        st = schway_set_profile(inst, &profile);
        if (st != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: fast boot profile selection failed: %s\n",
                    schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    /* The frame-rate rational is read once after the resolved profile, including the fast-boot
       re-application, and before the first frame: the region locks at frame one, so this earlier
       call is the correct one. Emulated time is derived from it, never a nominal rate. */
    uint32_t display_fps_num = 0u;
    uint32_t display_fps_den = 0u;
    if (status == SCHWAY__EXIT_OK) {
        schway_info info;
        memset(&info, 0, sizeof info);
        info.size = (uint32_t)sizeof info;
        if (schway_get_info(inst, &info) != SCHWAY_STATUS_OK || info.fps_num == 0u ||
            info.fps_den == 0u) {
            fprintf(stderr, "schwaystation-run: cannot read the frame rate for the movie display\n");
            status = SCHWAY__EXIT_FAILURE;
        } else {
            display_fps_num = info.fps_num;
            display_fps_den = info.fps_den;
        }
    }
    if (status == SCHWAY__EXIT_OK && exe != NULL) {
        st = schway_load_exe(inst, exe, exe_size);
        if (st != SCHWAY_STATUS_OK) {
            schway__refuse_file(opt->exe, schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    /* The recording header carries the resolved profile and the identities of everything that can
       change the frame stream, built once before the loop. The board token maps zero to the PU18
       create default, and the flags are read after the fast-boot re-application. */
    schway__movie movie_header;
    memset(&movie_header, 0, sizeof movie_header);
    if (status == SCHWAY__EXIT_OK && opt->record_movie != NULL) {
        schway_versions versions;
        memset(&versions, 0, sizeof versions);
        versions.size = (uint32_t)sizeof versions;
        if (schway_get_versions(&versions) != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: cannot read the library versions for the movie\n");
            status = SCHWAY__EXIT_FAILURE;
        } else {
            movie_header.behaviour_revision = versions.behaviour_revision;
            movie_header.state_format = versions.state_format;
            movie_header.library_major = versions.library_major;
            movie_header.library_minor = versions.library_minor;
            movie_header.library_patch = versions.library_patch;
            movie_header.profile.board = profile.board != 0u ? profile.board : SCHWAY_BOARD_PU18;
            movie_header.profile.region = selected_region;
            movie_header.profile.flags = profile.flags;
            movie_header.profile.disc_flags = profile.disc_flags;
            movie_header.profile.multitap[0] = opt->multitap[0];
            movie_header.profile.multitap[1] = opt->multitap[1];
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->record_movie != NULL && opt->bios != NULL) {
        schway_bios_info info;
        memset(&info, 0, sizeof info);
        info.size = (uint32_t)sizeof info;
        if (schway_get_bios_info(inst, &info) != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: cannot read the BIOS identity for the movie\n");
            status = SCHWAY__EXIT_FAILURE;
        } else {
            movie_header.identity.bios_present = 1;
            memcpy(movie_header.identity.bios, info.sha256, SCHWAY__MOVIE_DIGEST_BYTES);
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->record_movie != NULL && opt->exe != NULL) {
        movie_header.identity.content_present = 1;
        runner_content_digest(exe, exe_size, movie_header.identity.content);
    }
    if (status == SCHWAY__EXIT_OK && opt->record_movie != NULL && disc_image != NULL) {
        uint32_t count = schway_disc_image_count(disc_image);
        if (count == 0u || count > SCHWAY__MOVIE_MAX_DISCS) {
            fprintf(stderr, "schwaystation-run: cannot read the disc playlist for the movie\n");
            status = SCHWAY__EXIT_FAILURE;
        } else {
            movie_header.identity.disc_count = count;
            for (uint32_t i = 0u; status == SCHWAY__EXIT_OK && i < count; i++) {
                const schway_disc *member = NULL;
                if (schway_disc_image_select(disc_image, i, &member) != SCHWAY_DISC_IMAGE_OK) {
                    member = NULL;
                }
                /* Probe the member's own path, never the playlist it came from. */
                const char *path = schway_disc_image_path(disc_image, i);
                if (!runner_disc_identity(member, path, movie_header.identity.disc[i])) {
                    fprintf(stderr,
                            "schwaystation-run: cannot compute disc identity for the movie\n");
                    status = SCHWAY__EXIT_FAILURE;
                }
            }
            /* Leave the playlist where the run starts. */
            const schway_disc *restored = NULL;
            (void)schway_disc_image_select(disc_image, 0u, &restored);
        }
    }
    if (status == SCHWAY__EXIT_OK) {
        status = runner_cards_load(opt, inst, &card_files, exe, exe_size, disc_image);
    }
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (status == SCHWAY__EXIT_OK && opt->test_audio_file != NULL) {
#ifdef _MSC_VER
        if (fopen_s(&audio_capture, opt->test_audio_file, "wb") != 0) {
            audio_capture = NULL;
        }
#else
        audio_capture = fopen(opt->test_audio_file, "wb");
#endif
        if (audio_capture == NULL) {
            fprintf(stderr, "schwaystation-run: cannot open test audio capture\n");
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->test_card_write != 0 &&
        !runner_test_card_mode(inst, opt->test_card_write)) {
        fprintf(stderr, "schwaystation-run: card test transaction failed\n");
        status = SCHWAY__EXIT_FAILURE;
    }
#endif
    free(bios);
    free(exe);
    uint32_t start_frame = 1u;
    if (status == SCHWAY__EXIT_OK && opt->load_state != NULL) {
        status = runner_load_state(inst, opt->load_state, opt->frames, &start_frame);
    }
    tty_lines tty;
    tty.len = 0u;
    /* Only schway_run_frame is timed, not hashing or writing files. */
    uint32_t ran = 0;
    uint64_t ticks_total = 0u;  /* emulated ticks advanced over the timed frames */
    uint64_t ticks_prev = 0u;   /* schway_run_result.ticks is cumulative since power-on */
    uint64_t host_ns_total = 0u; /* measured host time over the timed frames */
    uint32_t lag_frames = 0u;
    uint32_t exit_code = 0u; /* the byte the guest wrote to the exit port */
    int ended = 0;           /* the loop ended before the frame cap, by a stop of any kind */
    int faulted = 0;         /* the core stopped the run on the program's first fault */
    int bios_disc_trace = opt->trace && opt->bios != NULL && opt->disc != NULL;
    int trace_aggregate = opt->trace_iohist || opt->trace_iohist_cumulative;
    int trace_printed = 0;
    schway_budget budget;    /* EXE and opted-in BIOS-disc runs use schway_run */
    memset(&budget, 0, sizeof budget);
    budget.size = (uint32_t)sizeof budget;
    budget.max_cycles = UINT64_MAX;
    budget.flags = bios_disc_trace ? SCHWAY_RUN_TRACE :
                   ((opt->keep_going ? 0u : SCHWAY_RUN_STOP_ON_FAULT) |
                    (opt->trace ? SCHWAY_RUN_TRACE : 0u));
    size_t input_cursor = 0u;
    /* Replay is the only input source; an import is an ordinary schedule; the movie body is
       applied through the same cursor either way. */
    const schway__input_movie *input_source =
        opt->replay_movie != NULL ? &replay.events :
        (opt->import_pjm != NULL || opt->import_bk2 != NULL) ? &imported : &movie;
    size_t lag_index = 0u; /* the next recorded lag marker a replay must match */
    const char *stop_reason = "frame"; /* the closed movie vocabulary, set at each loop exit */
    /* --bench stop-reason histogram: a budget stop advances one frame of guest
       ticks without completing a public frame, so a nonzero budget count during
       a run means the GPU frame boundary is not reached within that frame. */
    uint32_t bench_frame_stops = 0u;
    uint32_t bench_budget_stops = 0u;
    uint32_t bench_hook_stops = 0u;
    uint32_t bench_fault_stops = 0u;
    schway_input input_snapshot;
    memset(&input_snapshot, 0, sizeof input_snapshot);
    input_snapshot.size = (uint32_t)sizeof input_snapshot;
    /* --input-display tracks the last printed effective snapshot, lid state and disc index; it
       prints a baseline at frame one and then only real changes. */
    int display_have_last = 0;
    schway_input display_last;
    memset(&display_last, 0, sizeof display_last);
    int display_lid_open = 0;
    uint32_t display_disc = 0u;
    int display_now = 0;
    int display_lid_changed = 0;
    int display_disc_changed = 0;
    schway__sha256 audio_digest;
    if (opt->hash_audio || opt->record_movie != NULL || opt->replay_movie != NULL) {
        schway__sha256_init(&audio_digest);
    }
    /* The whole-run accumulator is fed one frame at a time; it is NULL unless the cumulative mode
       was asked for. A failed allocation leaves status non-OK, so the loop below does not run. */
    schway__trace_cumulative *cumulative = NULL;
    if (opt->trace_iohist_cumulative) {
        cumulative = schway__trace_cumulative_create();
        if (cumulative == NULL) {
            fprintf(stderr, "schwaystation-run: out of memory\n");
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    for (uint32_t n = start_frame; n <= run_frames && status == SCHWAY__EXIT_OK; n++) {
        size_t input_cursor_before = input_cursor;
        if (opt->inputs != NULL || opt->replay_movie != NULL || opt->import_pjm != NULL ||
            opt->import_bk2 != NULL) {
            /* The applied events are exactly the range the cursor advances over; the recording
               borrows the contiguous consumed prefix instead of synthesising a snapshot. */
            st = schway__inputs_apply_frame(inst, input_source, &input_cursor, &input_snapshot, n,
                                            disc_image);
            if (st != SCHWAY_STATUS_OK) {
                fprintf(stderr, "schwaystation-run: applying input event failed: %s\n",
                        schway_status_string(st));
                status = SCHWAY__EXIT_FAILURE;
                break;
            }
            if (opt->record_movie != NULL && input_cursor < input_cursor_before) {
                fprintf(stderr, "schwaystation-run: movie input cursor went backwards\n");
                status = SCHWAY__EXIT_FAILURE;
                break;
            }
        }
        input_snapshot.multitap[0] = multitap[0];
        input_snapshot.multitap[1] = multitap[1];
        for (uint32_t port = 0u; port < 2u; port++) {
            if (input_snapshot.multitap[port] != 0u) {
                schway_controller_input *socket_a = &input_snapshot.controllers[port][0];
                socket_a->device = input_snapshot.device[port];
                socket_a->buttons = input_snapshot.buttons[port];
                memcpy(socket_a->axes, input_snapshot.axes[port], sizeof socket_a->axes);
                socket_a->analog_button = input_snapshot.analog_button[port];
            }
        }
        st = schway_set_input(inst, &input_snapshot);
        if (st != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: applying input options failed: %s\n",
                    schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
            break;
        }
        /* Track lid and disc from the events this frame consumed in the same cursor range. */
        display_now = 0;
        display_lid_changed = 0;
        display_disc_changed = 0;
        if (opt->input_display) {
            for (size_t e = input_cursor_before; e < input_cursor; e++) {
                const schway__input_event *event = &input_source->events[e];
                if (event->kind == SCHWAY__INPUT_EVENT_LID) {
                    if ((int)event->value != display_lid_open) {
                        display_lid_changed = 1;
                    }
                    display_lid_open = (int)event->value;
                } else if (event->kind == SCHWAY__INPUT_EVENT_DISC) {
                    if (event->value != display_disc) {
                        display_disc_changed = 1;
                    }
                    display_disc = event->value;
                }
            }
            int changed = display_have_last == 0 ||
                          !schway__inputs_same(&display_last, &input_snapshot);
            display_now = changed || display_lid_changed || display_disc_changed;
            if (display_now) {
                display_last = input_snapshot;
                display_have_last = 1;
            }
        }
        if (opt->cheat_count != 0u && !schway__host_cheats_apply(&opt->cheats, inst)) {
            fprintf(stderr, "schwaystation-run: applying cheat options failed\n");
            status = SCHWAY__EXIT_FAILURE;
            break;
        }
        uint64_t start_ns = opt->bench ? schway__clock_ns() : 0u;
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt->test_race_trace) {
            inst->io_stats.enabled = 1u;
        }
#endif
        schway_run_result res;
        memset(&res, 0, sizeof res);
        res.size = (uint32_t)sizeof res;
        st = (opt->exe != NULL || bios_disc_trace) ?
             schway_run(inst, &budget, &res) : schway_run_frame(inst, &res);
#ifdef SCHWAY_RUN_TEST_HOOKS
        /* Test-hook race trace: the guest's interrupt state and the GPU beam at
           each interval, plus what the guest spends its time on. The counters
           are taken at the access site in the core, not from the trace ring,
           which keeps only a frame's tail and missed the polling loop entirely.
           A missed vblank edge, an unserviced IRQ, a post-vblank stall and a
           flip-path gate separate. */
        if (opt->test_race_trace) {
            /* Absolute core counters; the window reports the delta, so nothing
               resets inside the core. */
            static struct schway__io_stats rt_prev;
            static int rt_prev_valid;
            static uint32_t rt_disp_start_prev;
            static int rt_disp_start_have;
            static uint64_t rt_disp_start_changes;
            /* The devices the guest can poll, in the order the line prints them. */
            static const struct {
                uint32_t dev;
                const char *name;
            } rt_devices[] = {
                { SCHWAY__DEV_IRQ, "irq" },     { SCHWAY__DEV_DMA, "dma" },
                { SCHWAY__DEV_TIMER, "timer" }, { SCHWAY__DEV_CDROM, "cdrom" },
                { SCHWAY__DEV_GPU, "gpu" },     { SCHWAY__DEV_SPU, "spu" },
                { SCHWAY__DEV_SIO, "sio" },     { SCHWAY__DEV_MDEC, "mdec" },
            };
            struct schway__io_stats now;
            memcpy(&now, &inst->io_stats, sizeof now);
            /* Watch the branch that ends the polling loop: the loop head is the
               GPUSTAT read's program counter, and its back edge lies within the
               window of instructions printed below. */
            if (now.gpustat_poll_pc != 0u) {
                inst->io_stats.branch_watch_lo = now.gpustat_poll_pc;
                inst->io_stats.branch_watch_hi = now.gpustat_poll_pc + 96u;
                inst->cpu.watch_lo = now.gpustat_poll_pc;
                inst->cpu.watch_hi = now.gpustat_poll_pc + 96u;
            }
            /* The display start is a GPU field, not a trace record: the ring keeps
               only a frame's tail, so counting flips from it undercounts. Sampling
               the field every call counts every flip exactly. */
            {
                uint32_t disp_start = inst->gpu.display_start;
                if (rt_disp_start_have != 0 && disp_start != rt_disp_start_prev) {
                    rt_disp_start_changes++;
                }
                rt_disp_start_prev = disp_start;
                rt_disp_start_have = 1;
            }
            if ((ran % 60u) == 0u) {
                uint32_t disp_start = inst->gpu.display_start;
                if (rt_prev_valid == 0) {
                    memcpy(&rt_prev, &now, sizeof rt_prev);
                    rt_prev_valid = 1;
                }
                fprintf(stdout,
                        "race_trace call=%u frame=%llu ticks=%llu istat=%08x imask=%08x "
                        "beam=%u disp=%u vrange=%06x disp_start=%08x disp_start_changes=%llu "
                        "gpustat_reads=%llu poll_reads=%llu poll_ticks=%llu poll_pc=%08x "
                        "gp1_05=%llu gp1_05_changes=%llu io=",
                        ran, (unsigned long long)res.frame, (unsigned long long)res.ticks,
                        (unsigned)inst->irq.stat, (unsigned)inst->irq.mask,
                        (unsigned)inst->gpu.beam_line, (unsigned)inst->gpu.display_disabled,
                        (unsigned)inst->gpu.vertical_range, (unsigned)disp_start,
                        (unsigned long long)rt_disp_start_changes,
                        (unsigned long long)(now.reads[SCHWAY__DEV_GPU] -
                                             rt_prev.reads[SCHWAY__DEV_GPU]),
                        (unsigned long long)(now.gpustat_poll_reads - rt_prev.gpustat_poll_reads),
                        (unsigned long long)(now.gpustat_poll_ticks - rt_prev.gpustat_poll_ticks),
                        (unsigned)now.gpustat_poll_pc,
                        (unsigned long long)(now.gp1_05_writes - rt_prev.gp1_05_writes),
                        (unsigned long long)(now.gp1_05_changes - rt_prev.gp1_05_changes));
                /* Reads per device and the mean ticks between them: a register the
                   guest polls every loop iteration shows many reads and a small
                   mean, which names the loop the guest is spinning in. */
                for (size_t d = 0u; d < sizeof rt_devices / sizeof rt_devices[0]; d++) {
                    uint32_t dev = rt_devices[d].dev;
                    uint64_t reads = now.reads[dev] - rt_prev.reads[dev];
                    uint64_t gap = now.read_gap[dev] - rt_prev.read_gap[dev];
                    fprintf(stdout, "%s%s=%llu/%llu", d == 0u ? "" : ",",
                            rt_devices[d].name, (unsigned long long)reads,
                            (unsigned long long)(reads != 0u ? gap / reads : 0u));
                }
                fputc('\n', stdout);
                /* What the loop is waiting on: the value its last read returned,
                   how often each ready bit was set, the sampled register file and
                   the instructions at the loop head. The ticks include the rest of
                   the loop body, so the condition has to be read from here. */
                {
                    uint64_t reads_total = now.gpustat_reads_total - rt_prev.gpustat_reads_total;
                    uint32_t pc = now.gpustat_poll_pc;
                    uint32_t phys = pc & 0x1FFFFFFFu;
                    fprintf(stdout,
                            "race_loop pc=%08x reads=%llu value=%08x b26=%llu b27=%llu b28=%llu "
                            "changes=%llu field_toggles=%llu exits=%llu ",
                            (unsigned)pc, (unsigned long long)reads_total,
                            (unsigned)now.gpustat_last_value,
                            (unsigned long long)(now.gpustat_b26_set - rt_prev.gpustat_b26_set),
                            (unsigned long long)(now.gpustat_b27_set - rt_prev.gpustat_b27_set),
                            (unsigned long long)(now.gpustat_b28_set - rt_prev.gpustat_b28_set),
                            (unsigned long long)(now.gpustat_value_changes -
                                                 rt_prev.gpustat_value_changes),
                            (unsigned long long)(now.gpustat_b31_changes -
                                                 rt_prev.gpustat_b31_changes),
                            (unsigned long long)(now.gpustat_exits - rt_prev.gpustat_exits));
                    if (phys + 96u <= (uint32_t)SCHWAY__RAM_SIZE) {
                        fprintf(stdout, "words=");
                        for (uint32_t w = 0u; w < 24u; w++) {
                            uint32_t word = 0u;
                            memcpy(&word, &inst->bus.ram[phys + w * 4u], sizeof word);
                            fprintf(stdout, "%s%08x", w == 0u ? "" : ",", (unsigned)word);
                        }
                        fputc(' ', stdout);
                    }
                    if (now.gpustat_sample_valid != 0u) {
                        fprintf(stdout, "sample_pc=%08x regs=",
                                (unsigned)now.gpustat_sample_pc);
                        for (uint32_t r = 1u; r < 32u; r++) {
                            fprintf(stdout, "%s%08x", r == 1u ? "" : ",",
                                    (unsigned)now.gpustat_sample_regs[r]);
                        }
                    } else {
                        fprintf(stdout, "sample=none");
                    }
                    fputc('\n', stdout);
                    /* Which bit actually moves: the mask the loop uses is in
                       its words and registers, and the entry here that moves
                       about once per frame is the one that releases it. */
                    fprintf(stdout, "race_bits");
                    for (uint32_t bit = 0u; bit < 32u; bit++) {
                        uint64_t moved = now.gpustat_bit_changes[bit] -
                                         rt_prev.gpustat_bit_changes[bit];
                        if (moved != 0u) {
                            fprintf(stdout, " %u=%llu", (unsigned)bit,
                                    (unsigned long long)moved);
                        }
                    }
                    fputc('\n', stdout);
                    /* Each watched branch's own outcomes, keyed by its program
                       counter: the operands it compared and where control went
                       (the target when taken, pc+8 when not). The window delta
                       is taken against the previous snapshot, so nothing resets
                       inside the core. A slot is assigned the first time its
                       branch commits and keeps that program counter for the
                       run. The ta/tb/t1/tto fields are the most recent taken
                       commit's operands, raw Timer 1 count and destination, so
                       the exit transition is not hidden by later fall-throughs. */
                    for (uint32_t i = 0u; i < SCHWAY__IO_BRANCH_SLOTS; i++) {
                        const struct schway__io_branch_slot *bs = &now.branch_slots[i];
                        const struct schway__io_branch_slot *prev = &rt_prev.branch_slots[i];
                        uint32_t same = prev->pc == bs->pc ? 1u : 0u;
                        uint64_t taken = bs->taken - (same != 0u ? prev->taken : 0u);
                        uint64_t fallthrough =
                            bs->fallthrough - (same != 0u ? prev->fallthrough : 0u);
                        uint64_t taken_transitions =
                            bs->taken_transitions -
                            (same != 0u ? prev->taken_transitions : 0u);
                        if (bs->pc == 0u || (taken == 0u && fallthrough == 0u)) {
                            continue;
                        }
                        fprintf(stdout,
                                "race_branch pc=%08x taken=%llu fallthrough=%llu "
                                "taken_transitions=%llu a=%08x b=%08x to=%08x "
                                "ta=%08x tb=%08x t1=%08x tto=%08x "
                                "period_mean=%llu period_min=%llu period_max=%llu\n",
                                (unsigned)bs->pc, (unsigned long long)taken,
                                (unsigned long long)fallthrough,
                                (unsigned long long)taken_transitions, (unsigned)bs->last_a,
                                (unsigned)bs->last_b, (unsigned)bs->last_target,
                                (unsigned)bs->taken_a, (unsigned)bs->taken_b,
                                (unsigned)bs->taken_timer1, (unsigned)bs->taken_target,
                                (unsigned long long)(taken_transitions != 0u
                                    ? (bs->taken_ticks_sum -
                                       (same != 0u ? prev->taken_ticks_sum : 0u)) /
                                      taken_transitions
                                    : 0u),
                                (unsigned long long)(bs->taken_ticks_min -
                                    (same != 0u ? prev->taken_ticks_min : 0u)),
                                (unsigned long long)(bs->taken_ticks_max -
                                    (same != 0u ? prev->taken_ticks_max : 0u)));
                    }
                    {
                        uint64_t unslotted =
                            now.branch_unslotted - rt_prev.branch_unslotted;
                        if (unslotted != 0u) {
                            fprintf(stdout, "race_branch_unslotted=%llu\n",
                                    (unsigned long long)unslotted);
                        }
                    }
                }
                memcpy(&rt_prev, &now, sizeof rt_prev);
                rt_disp_start_changes = 0u;
            }
        }
#endif
        /* Drain the ring once per consumed frame so the histogram is whole-run, not the tail. */
        if (cumulative != NULL && schway__trace_cumulative_drain(cumulative, inst) != 0) {
            fprintf(stderr, "schwaystation-run: cannot read the trace ring\n");
            status = SCHWAY__EXIT_FAILURE;
        }
        if (opt->bench) {
            uint64_t elapsed_ns = schway__clock_ns() - start_ns;
            samples[ran] = schway__bench_us(elapsed_ns);
            host_ns_total += elapsed_ns;
            ticks_total += res.ticks - ticks_prev;
            ticks_prev = res.ticks;
            switch (res.stop) {
            case SCHWAY_STOP_FRAME: bench_frame_stops++; break;
            case SCHWAY_STOP_BUDGET: bench_budget_stops++; break;
            case SCHWAY_STOP_HOOK: bench_hook_stops++; break;
            case SCHWAY_STOP_FAULT: bench_fault_stops++; break;
            default: break;
            }
        }
        if (res.stop == SCHWAY_STOP_FAULT) {
            stop_reason = "fault";
        } else if (res.stop == SCHWAY_STOP_BUDGET) {
            stop_reason = "budget";
        } else if (res.stop == SCHWAY_STOP_HOOK) {
            stop_reason = "hook";
        }
        if (st == SCHWAY_STATUS_OK && res.lag != 0u &&
            (opt->inputs != NULL || opt->record_movie != NULL || opt->replay_movie != NULL ||
             opt->import_pjm != NULL || opt->import_bk2 != NULL)) {
            /* A recording carries one marker per lagged frame even without --inputs; the count
               and the markers stay equal so the trailer's total agrees. A replay accumulates the
               same count the summary reports, so it is never zero. */
            if (opt->record_movie != NULL && !runner_movie_add_lag(&movie_header, n)) {
                fprintf(stderr, "schwaystation-run: out of memory\n");
                status = SCHWAY__EXIT_FAILURE;
            } else {
                lag_frames++;
            }
        }
        if (st == SCHWAY_STATUS_OK && opt->replay_movie != NULL) {
            /* Compare the marker stream frame by frame: a lagged frame needs the next recorded
               marker at this frame, and a clean frame must not have one. */
            int marker_here = lag_index < replay.lag_count && replay.lag_frames[lag_index] == n;
            if (res.lag != 0u && !marker_here) {
                uint32_t expected =
                    lag_index < replay.lag_count ? replay.lag_frames[lag_index] : 0u;
                fprintf(stderr,
                        "schwaystation-run: movie %s: lag marker expected %lu found %lu\n",
                        opt->replay_movie, (unsigned long)expected, (unsigned long)n);
                if (status == SCHWAY__EXIT_OK) {
                    status = SCHWAY__EXIT_MOVIE;
                }
            } else if (res.lag == 0u && marker_here) {
                fprintf(stderr,
                        "schwaystation-run: movie %s: lag marker expected none found %lu\n",
                        opt->replay_movie, (unsigned long)n);
                if (status == SCHWAY__EXIT_OK) {
                    status = SCHWAY__EXIT_MOVIE;
                }
                lag_index++;
            } else if (marker_here) {
                lag_index++;
            }
        }
        if (opt->input_display && display_now) {
            /* The line uses the start of this frame and prints only on a real change. lid and disc
               are shown only on the frame that changed them, before the lag field. */
            char time[13];
            char inputs[256];
            char *time_text = schway__movie_time(time, (uint64_t)(n - 1u), display_fps_num,
                                                 display_fps_den) != 0u
                                  ? time
                                  : "00:00:00.000";
            if (schway__movie_input_line(inputs, sizeof inputs, &input_snapshot) != 0u) {
                printf("input frame=%lu time=%s %s", (unsigned long)n, time_text, inputs);
                if (display_lid_changed) {
                    printf(" lid=%s", display_lid_open != 0 ? "open" : "closed");
                }
                if (display_disc_changed) {
                    printf(" disc=%lu", (unsigned long)display_disc);
                }
                printf(" lag=%lu\n", (unsigned long)(res.lag != 0u ? 1u : 0u));
            }
        }
#ifdef SCHWAY_RUN_RAISE_AT
        if (n == SCHWAY_RUN_RAISE_AT) {
            (void)raise(SIGTERM);
        }
#endif
        ran = n;
        if (st == SCHWAY_STATUS_OK && (opt->hash_audio || opt->record_movie != NULL ||
                                       opt->replay_movie != NULL)) {
#ifdef SCHWAY_RUN_TEST_HOOKS
            status = hash_audio_frame(inst, &audio_digest, opt->test_audio_failure,
                                      audio_capture);
#else
            status = hash_audio_frame(inst, &audio_digest);
#endif
        }
        if (opt->tty) {
            tty_drain(inst, &tty);
        }
        if (st != SCHWAY_STATUS_OK) {
            fprintf(stderr, "schwaystation-run: schway_run_frame failed: %s\n",
                    schway_status_string(st));
            status = SCHWAY__EXIT_FAILURE;
        }
        /* A fault that stopped the run ends it here, after the frame's text. */
        if (status == SCHWAY__EXIT_OK && res.stop == SCHWAY_STOP_FAULT) {
            faulted = 1;
            status = SCHWAY__EXIT_FAULT;
            break;
        }
        if (status == SCHWAY__EXIT_OK && n == opt->png_frame) {
            status = write_png(inst, opt->png_path);
        }
        if (status == SCHWAY__EXIT_OK && opt->state_frame != 0u && n == opt->state_frame) {
            status = runner_write_state(inst, opt->state_path);
        }
        /* The guest reported through the exit port: the run ends here. The
           text it printed first is flushed below, then the code is reported. */
        int hooked = status == SCHWAY__EXIT_OK && res.stop == SCHWAY_STOP_HOOK;
        if (hooked) {
            exit_code = (uint32_t)(res.exit_code & 0xFFu);
        }
        /* The mailbox is read once per frame, after the frame's text is out, so a HOOK stop in
           the same frame is read too. Done ends the run; fault and a CRC mismatch are status 6. */
        if (status == SCHWAY__EXIT_OK && opt->stop_mailbox) {
            int mb = schway__mailbox_check(inst, stdout);
            if (mb == SCHWAY__MAILBOX_DONE) {
                ended = 1;
                stop_reason = "mailbox";
                break;
            }
            if (mb != SCHWAY__MAILBOX_PENDING) {
                stop_reason = "mailbox";
                status = SCHWAY__EXIT_FIXTURE;
                break;
            }
        }
        if (hooked) {
            ended = 1;
            stop_reason = "hook";
            break;
        }
        /* A stop request ends the run only between whole frames, after the
           frame's outputs are written. */
        if (schway__stop_requested()) {
            ended = 1;
            stop_reason = "signal";
            break;
        }
    }
#ifdef SCHWAY_RUN_TEST_HOOKS
    if (audio_capture != NULL) {
        if (fclose(audio_capture) != 0 && status == SCHWAY__EXIT_OK) {
            fprintf(stderr, "schwaystation-run: cannot close test audio capture\n");
            status = SCHWAY__EXIT_FAILURE;
        }
        audio_capture = NULL;
    }
#endif
    /* The audio digest is finalised once here; the printed line and the movie trailer share it. */
    char audio_hex[65];
    memset(audio_hex, 0, sizeof audio_hex);
    if (opt->hash_audio || opt->record_movie != NULL || opt->replay_movie != NULL) {
        runner_audio_hash_hex(&audio_digest, audio_hex);
    }
    /* No done or fault status by the frame cap is a hang. */
    if (status == SCHWAY__EXIT_OK && opt->stop_mailbox && !ended) {
        printf("hang frames=%lu pc=0x%08lx\n", (unsigned long)ran, (unsigned long)guest_pc(inst));
        if (opt->trace && !trace_aggregate) {
            print_tail(inst);
            trace_printed = 1;
        }
        stop_reason = "hang";
        status = SCHWAY__EXIT_HANG;
    }
    if (tty.len != 0u) {
        tty_emit(&tty);
    }
    /* A run that went on past its first fault (--no-stop-on-fault) still names it. */
    if ((faulted || opt->keep_going) && print_fault(inst) && opt->trace &&
        !trace_aggregate && !trace_printed) {
        print_tail(inst);
        trace_printed = 1;
    }
    if (bios_disc_trace && !trace_aggregate && !trace_printed && !opt->stop_mailbox && !ended &&
        ran == run_frames) {
        print_tail(inst);
        trace_printed = 1;
    }
    /* The histogram is the whole diagnostic: emit it once at run end, whatever stopped the run. */
    if (opt->trace_iohist && schway__trace_io_histogram(inst, stdout) != 0) {
        fprintf(stderr, "schwaystation-run: cannot format the trace histogram\n");
        if (status == SCHWAY__EXIT_OK) {
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    /* The cumulative aggregate is the whole-run diagnostic; emit it once at run end. */
    if (opt->trace_iohist_cumulative &&
        schway__trace_cumulative_write(cumulative, stdout) != 0) {
        fprintf(stderr, "schwaystation-run: cannot format the cumulative trace histogram\n");
        if (status == SCHWAY__EXIT_OK) {
            status = SCHWAY__EXIT_FAILURE;
        }
    }
    schway__trace_cumulative_destroy(cumulative);
    if (status == SCHWAY__EXIT_OK && exit_code != 0u) {
        printf("exit code=0x%02lx\n", (unsigned long)exit_code);
        status = SCHWAY__EXIT_FIXTURE;
    }
    if (opt->exe != NULL) {
        print_unbuilt(inst);
    }
    if (status == SCHWAY__EXIT_OK && opt->replay_movie != NULL) {
        /* Every recorded marker up to the last frame must have been consumed. A full-length
           replay also compares the header total; a prefix skips it because it describes the
           whole recording. */
        if (lag_index < replay.lag_count && replay.lag_frames[lag_index] <= ran) {
            fprintf(stderr, "schwaystation-run: movie %s: lag marker expected %lu found none\n",
                    opt->replay_movie, (unsigned long)replay.lag_frames[lag_index]);
            status = SCHWAY__EXIT_MOVIE;
        } else if (ran == replay.frames && lag_frames != replay.lag_total) {
            fprintf(stderr, "schwaystation-run: movie %s: lag total expected %lu found %lu\n",
                    opt->replay_movie, (unsigned long)replay.lag_total,
                    (unsigned long)lag_frames);
            status = SCHWAY__EXIT_MOVIE;
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->replay_movie != NULL && ran == replay.frames) {
        /* A full-length replay recomputes the trailer's digests. A divergence is named expected
           against found and returns 9; a fault, hang or fixture status never reaches here. */
        char hex[65];
        int digest_status = runner_frame_hash_hex(inst, hex);
        if (digest_status != SCHWAY__EXIT_OK) {
            status = digest_status;
        } else if (strcmp(hex, replay.hash_frame) != 0) {
            fprintf(stderr, "schwaystation-run: movie %s: frame hash expected %s found %s\n",
                    opt->replay_movie, replay.hash_frame, hex);
            status = SCHWAY__EXIT_MOVIE;
        } else if (strcmp(audio_hex, replay.hash_audio) != 0) {
            fprintf(stderr, "schwaystation-run: movie %s: audio hash expected %s found %s\n",
                    opt->replay_movie, replay.hash_audio, audio_hex);
            status = SCHWAY__EXIT_MOVIE;
        } else if (replay.has_state_hash != 0) {
            digest_status = runner_state_hash_hex(inst, &opt->cheats, opt->cheat_count != 0u, hex);
            if (digest_status != SCHWAY__EXIT_OK) {
                status = digest_status;
            } else if (strcmp(hex, replay.hash_state) != 0) {
                fprintf(stderr, "schwaystation-run: movie %s: state hash expected %s found %s\n",
                        opt->replay_movie, replay.hash_state, hex);
                status = SCHWAY__EXIT_MOVIE;
            }
        }
    }
    if (status == SCHWAY__EXIT_OK && opt->hash) {
        status = print_hash(inst, ran);
    }
    if (status == SCHWAY__EXIT_OK && opt->hash_audio) {
        status = print_audio_hash(audio_hex);
    }
    if (status == SCHWAY__EXIT_OK && opt->hash_state) {
        status = print_state_hash(inst, &opt->cheats, opt->cheat_count != 0u);
    }
    if (status == SCHWAY__EXIT_OK && opt->hash_vram) {
        status = print_vram_hash(inst);
    }
    if (status == SCHWAY__EXIT_OK &&
        (opt->inputs != NULL || opt->import_pjm != NULL || opt->import_bk2 != NULL)) {
        printf("lag frames=%lu\n", (unsigned long)lag_frames);
    }
    /* A recorded or replayed session that ran prints exactly one summary: the frame count, the
       emulated end of the last frame and the run's own lag count. A refused or failed run, and a
       recording cut before its first frame, prints nothing here. */
    if (status == SCHWAY__EXIT_OK && ran != 0u &&
        (opt->record_movie != NULL || opt->replay_movie != NULL)) {
        char time[13];
        if (schway__movie_time(time, (uint64_t)ran, display_fps_num, display_fps_den) == 0u) {
            memcpy(time, "00:00:00.000", sizeof time);
        }
        printf("movie frames=%lu time=%s lag=%lu\n", (unsigned long)ran, time,
               (unsigned long)lag_frames);
    }
    if (opt->record_movie != NULL && ran != 0u) {
        /* The body is the consumed prefix of the loaded script: the cursor only advances, and
           apply_frame only consumes events at or before the last completed frame. An idle run
           borrows nothing and writes an empty body, never a synthesised snapshot. */
        movie_header.events.events = input_source->events;
        movie_header.events.count = input_cursor;
        status = runner_record_movie(inst, opt, &movie_header, ran, stop_reason, lag_frames,
                                     audio_hex, status);
    }
    if (status == SCHWAY__EXIT_OK && opt->bench) {
        char report[768];
        struct schway__bench_timing timing;
        memset(&timing, 0, sizeof timing);
        if (opt->timing) {
            schway__bench_derive_timing(ticks_total, ran, host_ns_total, display_fps_num,
                                        display_fps_den, &timing);
        }
        size_t len = schway__bench_format(report, sizeof report, samples, ran,
                                          schway__rss_max_kib(), opt->timing ? &timing : NULL);
        (void)fwrite(report, 1u, len, stdout);
        if (bench_budget_stops != 0u || bench_hook_stops != 0u || bench_fault_stops != 0u) {
            fprintf(stderr,
                    "schwaystation-run: bench stops frame=%u budget=%u hook=%u fault=%u\n",
                    (unsigned)bench_frame_stops, (unsigned)bench_budget_stops,
                    (unsigned)bench_hook_stops, (unsigned)bench_fault_stops);
        }
    }
    status = runner_cards_flush(opt, inst, &card_files, status);
    runner_cards_release(&card_files);
    schway_destroy(inst);
    schway_disc_image_close(disc_image);
    free(samples);
    free(movie_header.lag_frames);
    schway__movie_release(&replay);
    schway__inputs_release(&movie);
    schway__inputs_release(&imported);
    return status;
}

int main(int argc, char **argv)
{
    options opt;
    memset(&opt, 0, sizeof opt);
    int status = parse_options(argc, argv, &opt);
    if (status == SCHWAY__EXIT_OK && opt.library_inventory != NULL) {
        schway__dat_inventory_result result;
        schway__dat_inventory_status inventory_status = schway__dat_inventory_run(
            opt.library_inventory, opt.library_evidence, opt.library_inventory_output, &result);
        if (inventory_status != SCHWAY__DAT_INVENTORY_OK) {
            fprintf(stderr, "schwaystation-run: library inventory: %s\n",
                    schway__dat_inventory_status_string(inventory_status));
            status = SCHWAY__EXIT_FAILURE;
        } else {
            const char *source_pin =
                strcmp(result.source_sha256,
                       "52978215854d307bfb5353052c9ce3c34995310a970d586f0100bb67f7de01a8") == 0 ?
                "12c21cf79f1e20eff6ac68b80875816c717d0a7a" : "unverified";
            printf("source_pin=%s\n", source_pin);
            printf("source_sha256=%s\n", result.source_sha256);
            printf("entries=%llu\n", (unsigned long long)result.entries);
            printf("pass=%llu\n", (unsigned long long)result.pass);
            printf("fail=%llu\n", (unsigned long long)result.fail);
            printf("unknown=%llu\n", (unsigned long long)result.unknown);
            printf("missing_serial=%llu\n", (unsigned long long)result.missing_serial);
            printf("duplicate_serial_entries=%llu\n",
                   (unsigned long long)result.duplicate_serial_entries);
        }
    } else if (status == SCHWAY__EXIT_OK && opt.probe != NULL) {
        schway__probe_metadata_inputs metadata = {
            opt.metadata_ledger, opt.metadata_dat, NULL, NULL
        };
#ifdef SCHWAY_RUN_TEST_HOOKS
        if (opt.test_ledger != NULL) {
            metadata.ledger = opt.test_ledger;
            metadata.dat = opt.test_dat;
            metadata.root = opt.test_root;
            metadata.config = opt.test_config;
        }
        status = schway__probe_print(stdout, opt.probe,
                                     metadata.ledger != NULL ? &metadata : NULL);
#else
        status = schway__probe_print(stdout, opt.probe,
                                     metadata.ledger != NULL ? &metadata : NULL);
#endif
    } else if (status == SCHWAY__EXIT_OK && !opt.printed) {
        schway__stop_install();
        status = run(&opt);
    }
    if (fflush(stdout) != 0) {
        fprintf(stderr, "schwaystation-run: cannot write output\n");
        return SCHWAY__EXIT_FAILURE;
    }
    return status;
}
