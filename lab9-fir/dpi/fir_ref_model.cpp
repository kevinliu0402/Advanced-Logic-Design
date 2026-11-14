// C++ reference model of the 64-tap FIR core. See fir_ref_model.h.

#include "fir_ref_model.h"

#include <cstdint>

namespace {

constexpr int kTaps = 64;

class FirRefModel {
public:
    void reset() { since_reset_ = 0; }

    void set_coeff(int addr, int16_t value) { coeff_[addr & (kTaps - 1)] = value; }

    uint16_t push(int16_t sample) {
        for (int k = kTaps - 1; k > 0; --k)
            hist_[k] = hist_[k - 1];
        hist_[0] = sample;
        if (since_reset_ < kTaps)
            ++since_reset_;

        // Accumulate in uint32_t: the RTL accumulator wraps at 32 bits, and
        // signed overflow is undefined behaviour in C++.
        uint32_t acc = 0;
        for (int k = 0; k < kTaps; ++k) {
            int32_t product = static_cast<int32_t>(coeff_[k]) * static_cast<int32_t>(hist_[k]);
            acc += static_cast<uint32_t>(product);
        }
        return static_cast<uint16_t>((acc >> 15) & 0xFFFFu);  // acc[30:15]
    }

    bool primed() const { return since_reset_ >= kTaps; }

private:
    int16_t coeff_[kTaps] = {};
    int16_t hist_[kTaps]  = {};   // hist_[0] is the newest sample
    int     since_reset_  = 0;
};

FirRefModel g_model;

}  // namespace

extern "C" {

void fir_ref_reset(void) { g_model.reset(); }

void fir_ref_set_coeff(int addr, int data) {
    g_model.set_coeff(addr, static_cast<int16_t>(data & 0xFFFF));
}

int fir_ref_push(int sample) {
    return g_model.push(static_cast<int16_t>(sample & 0xFFFF));
}

int fir_ref_primed(void) { return g_model.primed() ? 1 : 0; }

}  // extern "C"
