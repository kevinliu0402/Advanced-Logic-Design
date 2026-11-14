// C++ reference model of the 64-tap FIR core, exported to SystemVerilog
// through DPI-C (see fir_ref_dpi_pkg.sv for the matching imports).
//
//   y[n] = sum_{k=0}^{63} c[k] * x[n-k]
//
// The arithmetic matches rtl/fir_alu.v and rtl/fir_core.v bit for bit:
// 16x16 signed products, a 32-bit wrapping accumulator, and a Q2.30 -> Q1.15
// output taken as acc[30:15].
//
// There is one model instance per simulation, which matches the one DUT the
// testbenches instantiate.

#ifndef FIR_REF_MODEL_H
#define FIR_REF_MODEL_H

#ifdef __cplusplus
extern "C" {
#endif

// Reset seen on the DUT. The RTL resets neither the sample buffer nor the
// coefficient memory, so this only restarts the "buffer filled" count.
void fir_ref_reset(void);

// Coefficient write: c[addr & 63] = data[15:0].
void fir_ref_set_coeff(int addr, int data);

// Accept one sample (data[15:0]) and return the expected filter output in
// bits [15:0].
int fir_ref_push(int sample);

// 1 once 64 samples have been pushed since the last reset. Before that the
// DUT output depends on whatever the unreset sample buffer held.
int fir_ref_primed(void);

#ifdef __cplusplus
}
#endif

#endif  // FIR_REF_MODEL_H
