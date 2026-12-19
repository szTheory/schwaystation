/* The runner's bench statistics and stop flag, one case per argv[1]:
   percentile, bytes, format or stop. */
#include <signal.h>
#include <stdint.h>
#include <string.h>

#include "../../runner/bench.h"
#include "../../runner/sha256.h"
#include "../../runner/stop.h"
#include "../../runner/tty.h"
#include "../check.h"

static const uint32_t all_ppm[] = {500000u, 900000u, 990000u, 999000u, 999900u, 999990u, 1000000u};

/* 300,000 samples, static rather than on the stack. */
#define BIG 300000u
static uint32_t big[BIG];

/* Sorts n samples and checks the seven reported values against want. */
static void expect_stats(const char *what, uint32_t *us, uint32_t n, const uint32_t want[7])
{
    uint32_t got[7];
    schway__bench_stats(us, n, got);
    for (int i = 0; i < 7; i++) {
        if (got[i] != want[i]) {
            fprintf(stderr, "%s: value %d is %lu, expected %lu\n", what, i, (unsigned long)got[i],
                    (unsigned long)want[i]);
            check_failures++;
        }
    }
}

/* Nearest rank is ceil(n * p), clamped to 1..n, and every reported value is
   a sample at that rank of the sorted input, never an interpolation. */
static void percentile(void)
{
    for (size_t i = 0; i < sizeof all_ppm / sizeof all_ppm[0]; i++) {
        CHECK_EQ_U64(schway__bench_rank(1u, all_ppm[i]), 1u);
    }
    CHECK_EQ_U64(schway__bench_rank(2u, 500000u), 1u);
    CHECK_EQ_U64(schway__bench_rank(2u, 900000u), 2u);
    CHECK_EQ_U64(schway__bench_rank(100u, 990000u), 99u);
    CHECK_EQ_U64(schway__bench_rank(100u, 999000u), 100u);
    CHECK_EQ_U64(schway__bench_rank(BIG, 999990u), 299997u);
    CHECK_EQ_U64(schway__bench_rank(BIG, 500000u), 150000u);
    CHECK_EQ_U64(schway__bench_rank(BIG, 1000000u), BIG);
    CHECK_EQ_U64(schway__bench_rank(7u, 500000u), 4u);
    CHECK_EQ_U64(schway__bench_rank(0xffffffffu, 999990u), 4294924346u);
    CHECK_EQ_U64(schway__bench_us(1999u), 1u);
    CHECK_EQ_U64(schway__bench_us(0xffffffffffffffffu), 0xffffffffu);

    /* One sample: every percentile is that sample. */
    uint32_t one[1] = {7u};
    const uint32_t want_one[7] = {7u, 7u, 7u, 7u, 7u, 7u, 7u};
    expect_stats("one sample", one, 1u, want_one);

    /* Two samples, given in descending order. */
    uint32_t two[2] = {5u, 3u};
    const uint32_t want_two[7] = {3u, 5u, 5u, 5u, 5u, 5u, 5u};
    expect_stats("two samples", two, 2u, want_two);

    /* 100 samples 100 down to 1: the p-th percentile is p itself. */
    uint32_t hundred[100];
    for (uint32_t i = 0; i < 100u; i++) {
        hundred[i] = 100u - i;
    }
    const uint32_t want_hundred[7] = {50u, 90u, 99u, 100u, 100u, 100u, 100u};
    expect_stats("100 descending", hundred, 100u, want_hundred);

    /* 300,000 equal samples. */
    for (uint32_t i = 0; i < BIG; i++) {
        big[i] = 42u;
    }
    const uint32_t want_equal[7] = {42u, 42u, 42u, 42u, 42u, 42u, 42u};
    expect_stats("300000 equal", big, BIG, want_equal);

    /* 300,000 samples BIG down to 1: each percentile is its rank. */
    for (uint32_t i = 0; i < BIG; i++) {
        big[i] = BIG - i;
    }
    const uint32_t want_big[7] = {150000u, 270000u, 297000u, 299700u, 299970u, 299997u, BIG};
    expect_stats("300000 descending", big, BIG, want_big);
}

/* The sample buffer's size is exact up to the cap and 0 above it, never a
   wrapped product: on 32 bits, 2^30 frames would wrap to 0 bytes. */
static void bytes(void)
{
    CHECK_EQ_U64(schway__bench_bytes(0u), 0u);
    CHECK_EQ_U64(schway__bench_bytes(1u), 4u);
    CHECK_EQ_U64(schway__bench_bytes(BIG), 1200000u);
    CHECK_EQ_U64(schway__bench_bytes(SCHWAY__BENCH_MAX_FRAMES), 0xfffffffcu);
    CHECK_EQ_U64(schway__bench_bytes(SCHWAY__BENCH_MAX_FRAMES + 1u), 0u);
    CHECK_EQ_U64(schway__bench_bytes(0xffffffffu), 0u);
}

/* The report is nine "key value" lines in a fixed order, from sorted
   samples. */
static void format(void)
{
    uint32_t us[4] = {40u, 10u, 30u, 20u};
    char buf[512];
    const char *want = "frames 4\n"
                       "p50_us 20\n"
                       "p90_us 40\n"
                       "p99_us 40\n"
                       "p99.9_us 40\n"
                       "p99.99_us 40\n"
                       "p99.999_us 40\n"
                       "max_us 40\n"
                       "max_rss_kib 123\n";
    size_t len = schway__bench_format(buf, sizeof buf, us, 4u, 123u, NULL);
    CHECK_EQ_U64(len, strlen(want));
    CHECK(len == strlen(want) && strcmp(buf, want) == 0);
    if (len != strlen(want) || strcmp(buf, want) != 0) {
        fprintf(stderr, "want:\n%sgot:\n%.*s", want, (int)len, buf);
    }
    CHECK_EQ_U64(us[0], 10u);
    CHECK_EQ_U64(schway__bench_format(buf, 20u, us, 4u, 123u, NULL), 0u);

    /* A non-NULL timing block appends exactly four lines after the nine. */
    struct schway__bench_timing timing;
    memset(&timing, 0, sizeof timing);
    timing.ticks_total = 16986120u;
    timing.ticks_per_frame = 566204u;
    timing.emulated_us_per_frame = 16718u;
    timing.speed_permille = 1000u;
    const char *want_timed = "frames 4\n"
                             "p50_us 20\n"
                             "p90_us 40\n"
                             "p99_us 40\n"
                             "p99.9_us 40\n"
                             "p99.99_us 40\n"
                             "p99.999_us 40\n"
                             "max_us 40\n"
                             "max_rss_kib 123\n"
                             "ticks_total 16986120\n"
                             "ticks_per_frame 566204\n"
                             "emulated_us_per_frame 16718\n"
                             "speed_permille 1000\n";
    len = schway__bench_format(buf, sizeof buf, us, 4u, 123u, &timing);
    CHECK_EQ_U64(len, strlen(want_timed));
    CHECK(len == strlen(want_timed) && strcmp(buf, want_timed) == 0);
    if (len != strlen(want_timed) || strcmp(buf, want_timed) != 0) {
        fprintf(stderr, "want:\n%sgot:\n%.*s", want_timed, (int)len, buf);
    }
}

/* The timing block derives emulated time from the core's rational and speed
   from measured host time, in integers, with zeros when a factor is absent. */
static void timing(void)
{
    struct schway__bench_timing t;

    /* NTSC 53693175/897619: 30 frames at console speed. */
    schway__bench_derive_timing(16986120u, 30u, 501526000u, 53693175u, 897619u, &t);
    CHECK_EQ_U64(t.ticks_total, 16986120u);
    CHECK_EQ_U64(t.ticks_per_frame, 566204u);
    CHECK_EQ_U64(t.emulated_us_per_frame, 16718u);
    CHECK_EQ_U64(t.speed_permille, 1000u);

    /* PAL 53203425/1069484: the rational gives 20102 microseconds. */
    schway__bench_derive_timing(20424720u, 30u, 603053000u, 53203425u, 1069484u, &t);
    CHECK_EQ_U64(t.ticks_total, 20424720u);
    CHECK_EQ_U64(t.ticks_per_frame, 680824u);
    CHECK_EQ_U64(t.emulated_us_per_frame, 20102u);
    CHECK_EQ_U64(t.speed_permille, 1000u);

    /* Doubling the measured host time halves the speed. */
    schway__bench_derive_timing(16986120u, 30u, 1003052000u, 53693175u, 897619u, &t);
    CHECK_EQ_U64(t.speed_permille, 500u);

    /* Zero host time has no denominator, so speed is zero, not a divide. */
    schway__bench_derive_timing(16986120u, 30u, 0u, 53693175u, 897619u, &t);
    CHECK_EQ_U64(t.speed_permille, 0u);

    /* Rounding to nearest: one tick over three frames averages to zero. */
    schway__bench_derive_timing(1u, 3u, 1000000u, 53693175u, 897619u, &t);
    CHECK_EQ_U64(t.ticks_per_frame, 0u);

    /* Zero frames or a zero rational reports an all-zero block. */
    schway__bench_derive_timing(100u, 0u, 1000000u, 53693175u, 897619u, &t);
    CHECK_EQ_U64(t.ticks_total, 0u);
    CHECK_EQ_U64(t.ticks_per_frame, 0u);
    CHECK_EQ_U64(t.emulated_us_per_frame, 0u);
    CHECK_EQ_U64(t.speed_permille, 0u);
    schway__bench_derive_timing(100u, 30u, 1000000u, 0u, 897619u, &t);
    CHECK_EQ_U64(t.ticks_total, 0u);
    CHECK_EQ_U64(t.emulated_us_per_frame, 0u);
    schway__bench_derive_timing(100u, 30u, 1000000u, 53693175u, 0u, &t);
    CHECK_EQ_U64(t.ticks_total, 0u);
    CHECK_EQ_U64(t.speed_permille, 0u);
}

/* A fresh process has no stop request; SIGINT records one. */
static void stop(void)
{
    CHECK_EQ_U64(schway__stop_requested(), 0u);
    schway__stop_install();
    CHECK_EQ_U64(schway__stop_requested(), 0u);
    CHECK_EQ_U64(raise(SIGINT), 0u);
    CHECK_EQ_U64(schway__stop_requested(), 1u);
}

static void tty_sanitize(void)
{
    CHECK_EQ_HEX(schway__runner_tty_byte(0x1Bu), '?');
    CHECK_EQ_HEX(schway__runner_tty_byte('\r'), '?');
    CHECK_EQ_HEX(schway__runner_tty_byte('\t'), '\t');
    CHECK_EQ_HEX(schway__runner_tty_byte('A'), 'A');
    CHECK_EQ_HEX(schway__runner_tty_byte(0x7Fu), '?');
    CHECK_EQ_HEX(schway__runner_tty_byte(0x80u), '?');
}

/* A streamed hash must not depend on whether serialized PCM arrives as one
   buffer or in per-frame chunks. Samples use explicit little-endian bytes. */
static void audio_hash(void)
{
    const int16_t pairs[] = {0x1234, -2, 0, INT16_MIN, INT16_MAX, -1};
    uint8_t bytes[sizeof pairs];
    for (size_t i = 0u; i < sizeof pairs / sizeof pairs[0]; i++) {
        uint16_t sample = (uint16_t)pairs[i];
        bytes[2u * i] = (uint8_t)sample;
        bytes[2u * i + 1u] = (uint8_t)(sample >> 8);
    }

    schway__sha256 whole;
    schway__sha256 chunks;
    uint8_t whole_digest[32];
    uint8_t chunks_digest[32];
    char whole_hex[65];
    schway__sha256_init(&whole);
    schway__sha256_update(&whole, bytes, sizeof bytes);
    schway__sha256_final(&whole, whole_digest);
    schway__sha256_hex(whole_digest, whole_hex);

    schway__sha256_init(&chunks);
    schway__sha256_update(&chunks, bytes, 3u);
    schway__sha256_update(&chunks, bytes + 3u, 5u);
    schway__sha256_update(&chunks, bytes + 8u, sizeof bytes - 8u);
    schway__sha256_final(&chunks, chunks_digest);
    CHECK(memcmp(whole_digest, chunks_digest, sizeof whole_digest) == 0);
    CHECK(strcmp(whole_hex, "31012b12fab553fe513bac93a604a48b6276e5e0720ef9298c6dba359002fc26") == 0);

    schway__sha256 empty;
    uint8_t empty_digest[32];
    char empty_hex[65];
    schway__sha256_init(&empty);
    schway__sha256_update(&empty, NULL, 0u);
    schway__sha256_final(&empty, empty_digest);
    schway__sha256_hex(empty_digest, empty_hex);
    CHECK(strcmp(empty_hex, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") == 0);
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: schwaystation-test-bench percentile|bytes|format|timing|stop|tty_sanitize|audio_hash\n");
        return 2;
    }
    if (strcmp(argv[1], "percentile") == 0) {
        percentile();
    } else if (strcmp(argv[1], "bytes") == 0) {
        bytes();
    } else if (strcmp(argv[1], "format") == 0) {
        format();
    } else if (strcmp(argv[1], "timing") == 0) {
        timing();
    } else if (strcmp(argv[1], "stop") == 0) {
        stop();
    } else if (strcmp(argv[1], "tty_sanitize") == 0) {
        tty_sanitize();
    } else if (strcmp(argv[1], "audio_hash") == 0) {
        audio_hash();
    } else {
        fprintf(stderr, "unknown case %s\n", argv[1]);
        return 2;
    }
    CHECK_DONE();
}
