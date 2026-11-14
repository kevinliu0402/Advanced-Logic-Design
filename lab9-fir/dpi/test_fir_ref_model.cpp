// Unit tests for the C++ FIR reference model, independent of any simulator.
//   c++ -std=c++17 -Wall -Wextra -O2 fir_ref_model.cpp test_fir_ref_model.cpp -o test && ./test

#include "fir_ref_model.h"

#include <cstdint>
#include <cstdio>
#include <random>

static int g_failures = 0;

#define EXPECT_EQ(actual, expected, what)                                         \
    do {                                                                          \
        long long a_ = (actual), e_ = (expected);                                 \
        if (a_ != e_) {                                                           \
            std::printf("FAIL %s: got %lld expected %lld\n", (what), a_, e_);    \
            ++g_failures;                                                         \
        }                                                                         \
    } while (0)

static void load_triangle() {
    for (int i = 0; i < 64; ++i)
        fir_ref_set_coeff(i, (i < 32) ? (i + 1) * 128 : (64 - i) * 128);
}

// Impulse of 0.5 (0x4000) through the triangular window: output k is c[k]/2.
static void test_impulse_response() {
    fir_ref_reset();
    load_triangle();
    for (int i = 0; i < 64; ++i)
        fir_ref_push(0);
    EXPECT_EQ(fir_ref_primed(), 1, "primed after 64 samples");
    for (int k = 0; k < 64; ++k) {
        int y = fir_ref_push(k == 0 ? 0x4000 : 0);
        int c = (k < 32) ? (k + 1) * 128 : (64 - k) * 128;
        EXPECT_EQ(y, c / 2, "impulse response tap");
    }
    EXPECT_EQ(fir_ref_push(0), 0, "impulse has left the window");
}

// Full-scale taps and samples: the 32-bit accumulator wraps, the Q1.15 slice
// with it. 64 * 0x7FFF^2 = 68,715,282,496 -> mod 2^32 -> bits [30:15].
static void test_overflow_wraps() {
    fir_ref_reset();
    for (int i = 0; i < 64; ++i)
        fir_ref_set_coeff(i, 0x7FFF);
    int y = 0;
    for (int i = 0; i < 64; ++i)
        y = fir_ref_push(0x7FFF);
    uint32_t acc = static_cast<uint32_t>(64ULL * 0x7FFF * 0x7FFF);
    EXPECT_EQ(y, (acc >> 15) & 0xFFFF, "full-scale accumulator wrap");
}

// Most negative values: (-32768) * (-32768) = +2^30 per tap.
static void test_most_negative() {
    fir_ref_reset();
    for (int i = 0; i < 64; ++i)
        fir_ref_set_coeff(i, i == 5 ? 0x8000 : 0);
    for (int i = 0; i < 64; ++i)
        fir_ref_push(0);
    fir_ref_push(0x8000);
    int y = 0;
    for (int i = 0; i < 5; ++i)
        y = fir_ref_push(0);
    EXPECT_EQ(y, ((1u << 30) >> 15) & 0xFFFF, "-1.0 * -1.0 on tap 5");
}

// Reset restarts the primed count but keeps coefficients and history,
// like the RTL (neither memory is reset).
static void test_reset_semantics() {
    fir_ref_reset();
    load_triangle();
    for (int i = 0; i < 64; ++i)
        fir_ref_push(0x0100);
    int before = fir_ref_push(0x0100);
    fir_ref_reset();
    EXPECT_EQ(fir_ref_primed(), 0, "not primed after reset");
    int after = fir_ref_push(0x0100);
    EXPECT_EQ(after, before, "coefficients and history survive reset");
    for (int i = 0; i < 62; ++i)
        fir_ref_push(0);
    EXPECT_EQ(fir_ref_primed(), 0, "63 samples since reset is not primed");
    fir_ref_push(0);
    EXPECT_EQ(fir_ref_primed(), 1, "64 samples since reset is primed");
}

// Random traffic against a direct 64-bit computation with explicit wrap.
static void test_random_against_int64() {
    std::mt19937 rng(4823);
    int16_t c[64], x[64] = {};
    fir_ref_reset();
    for (int i = 0; i < 64; ++i) {
        c[i] = static_cast<int16_t>(rng());
        fir_ref_set_coeff(i, static_cast<uint16_t>(c[i]));
    }
    for (int n = 0; n < 5000; ++n) {
        for (int k = 63; k > 0; --k)
            x[k] = x[k - 1];
        x[0] = static_cast<int16_t>(rng());
        int y = fir_ref_push(static_cast<uint16_t>(x[0]));
        long long sum = 0;
        for (int k = 0; k < 64; ++k)
            sum += static_cast<long long>(c[k]) * x[k];
        uint32_t acc = static_cast<uint32_t>(static_cast<unsigned long long>(sum));
        EXPECT_EQ(y, (acc >> 15) & 0xFFFF, "random sample vs int64 reference");
        if (g_failures > 10)
            return;
    }
}

int main() {
    test_impulse_response();
    test_overflow_wraps();
    test_most_negative();
    test_reset_semantics();
    test_random_against_int64();
    if (g_failures == 0)
        std::printf("PASS fir_ref_model: all unit tests\n");
    return g_failures == 0 ? 0 : 1;
}
