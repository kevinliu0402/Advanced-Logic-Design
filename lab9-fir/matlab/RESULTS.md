# MATLAB fixed-point golden model: FIR core

MATLAB R2024a (base MATLAB, integer arithmetic, no toolboxes) and VCS U-2023.03,
2026-12-02. Run: `MATLAB=/usr/local/bin/matlab ../run_matlab_check.sh`.

`fir_fixed_model.m` models `rtl/fir_core.v` bit for bit: Q1.15 samples and
coefficients, exact 16x16 products, 32-bit wrapping Q2.30 accumulator, output
`acc[30:15]` (truncation). `gen_stim.m` writes the stimulus, `tb/tb_fir_matlab.sv`
replays it into the RTL, `check_rtl.m` compares every output.

| Case | Outputs | Mismatches |
|---|---|---|
| Low-pass (64-tap Hamming windowed sinc, Q1.15), two-tone input | 2048 | 0 |
| Random full-scale taps and samples (accumulator wraps) | 1024 | 0 |
| -1.0 taps vs -1.0 / +max samples | 384 | 0 |
| Alternating-sign taps and samples | 256 | 0 |
| Lab triangular taps, 0.5 impulse | 128 | 0 |
| **Total** | **3840** | **0** |

Low-pass case against a double-precision `filter` of the unquantized taps and
input: max error 4.56e-5 (1.5 LSB), SQNR 83.2 dB.

Negative check: the same model with round-to-nearest instead of truncation
gives 518 mismatches on the random case and 129 on the alternating case, and
`check_rtl` fails, so the comparison is sensitive to the output rounding.
