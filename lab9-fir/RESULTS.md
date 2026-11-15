# FIR core: pipelined MAC, clock gating, MAC power domain

Run on the Columbia micro servers (Synopsys DC U-2022.12-SP7, PrimeTime U-2022.12-SP5,
`class.db`, 30 ns clock, same constraints as the original lab 9 script).
Switching activity comes from the same lab testbench (`tb/tb_fir_core.v`)
run in Icarus Verilog for every version, read into PrimeTime as an RTL VCD.

## Timing, area, power

| Version | Setup slack @ 30 ns | Area (um^2) | Avg power | ALU power |
|---|---|---|---|---|
| Original (single-cycle MAC) | -1.067 ns, violated | 33,825 | 50.8 uW | 22.4 uW |
| Pipelined MAC, no clock gate | +0.001 ns, met | 33,852 | 38.2 uW | 9.8 uW |
| Pipelined MAC + ALU clock gate | +0.003 ns, met | 33,860 | 29.9 uW | 9.7 uW |

- The old critical path was sample-buffer read -> 16x16 multiply -> 32-bit
  add -> accumulator. The new one ends at the product register
  (`u_fir_alu/product_q_reg`). Latency per sample goes from 68 to 69 cycles.
- Power numbers are PrimeTime estimates from RTL-level activity, so they show
  the trend, not sign-off values. PrimeTime does not model the PD_MAC power
  switch (no UPF in the PrimeTime run), so leakage savings from power gating
  are not included.
- Reports: `results/` (baseline and no-clock-gate variant) and
  `results/pipelined_cg/`. `./run_ppa.sh` re-runs synthesis, STA and power.

## Verification

- `./run_sva.sh verilator`: all assertions pass; the golden model matches
  531/531 outputs. Covers hit: back-to-back samples, pointer wrap, negative
  output, accumulator overflow, PD_MAC shutdown, sample accepted while
  PD_MAC was off.
- New SVA (section 8 of `sva/fir_core_sva.sv`): isolation before switch-off,
  full wake time before isolation release, no MAC activity unless PD_MAC is
  ready, PD_MAC stays on while computing, the clock gate covers every
  accumulator update.
- Mutation check: 5 injected bugs (early isolation release, switch-off without
  isolation, clock gate missing a term, ready ignoring the wake-up, COMPUTE
  ending a cycle early) are each caught by the intended assertion.
- `tb/tb_fir_core.v` (original lab testbench): all 5 tests pass.
- `COV=1 ./run_uvm.sh` on VCS: UVM PASS, 463 outputs checked. DUT coverage:
  line 100%, condition 98.6%, toggle 99.4%, FSM transitions 83.3%,
  branch 96.4%, assertions 100% (`results/fir_uvm_coverage.txt`). The FSM
  transitions not hit are the reset arcs (WAKE -> OFF, STORE -> IDLE).
- `./run_lint.sh`: Verilator `-Wall` clean.

## C++ reference model (DPI-C) and coverage closure

- `dpi/fir_ref_model.cpp`: the FIR as a C++ model (16x16 signed products,
  32-bit wrapping accumulator, acc[30:15] output), exported through DPI-C
  (`dpi/fir_ref_dpi_pkg.sv`).
- `dpi/test_fir_ref_model.cpp`: standalone unit tests (impulse response,
  full-scale wrap, -1.0 x -1.0, reset semantics, 5,000 random samples against
  a direct 64-bit sum). Pass with `-Wall -Wextra -Werror` and the address and
  undefined-behaviour sanitizers:
  `c++ -std=c++17 -Wall -Wextra dpi/fir_ref_model.cpp dpi/test_fir_ref_model.cpp -o t && ./t`
- `./run_sva.sh verilator`: every output is now compared against both the
  SystemVerilog golden model in `sva/fir_core_sva.sv` and the C++ model. 540
  outputs, all match both. A deliberately broken copy of the C++ model (output
  slice off by one bit) is caught on the first compared output.
- The UVM scoreboard uses the C++ model as its reference, with the
  SystemVerilog model as a cross-check that must agree on every sample.
- Coverage closure, aimed at the holes in the VCS run above:
  - FSM: a directed phase resets the core while it waits in STORE for PD_MAC
    to wake (fir_core STORE -> IDLE, fir_pmu WAKE -> OFF). In the SVA bench
    both arcs are now hit (checked by `cov_reset_in_store` /
    `cov_reset_in_wake`).
  - Functional: new `cg_reset` covergroup (which states a reset
    interrupted), and a negated-triangle tap load so every address,
    including 0 and 63, gets a negative coefficient. The UVM test now fails
    unless every covergroup is at 100%.
  - Code coverage is measured on the DUT only. The bound SVA checker sits
    under `dut` but is verification code, so `-cm_hier` excludes it.
    `-cm_noconst` drops the clock gate's scan-only `test_en`, which is tied
    to 0. The two datapath `case` statements (fir_core, fir_pmu) decode all
    four values of a 2-bit state, so their implicit default branch cannot be
    reached; each now has an empty `default` inside
    `// VCS coverage off/on`. Those are the only exclusions.
- `COV=1 ./run_uvm.sh` on VCS U-2023.03-SP2-1: UVM PASS, 544 outputs checked
  against the C++ model, 0 mismatches, 0 C++/SystemVerilog model
  disagreements. Coverage closed: line, condition, toggle, FSM, branch,
  assertion and covergroup coverage all 100%, 0 items not covered
  (`results/fir_uvm_coverage.txt`; was condition 98.6%, toggle 99.4%,
  FSM 83.3%, branch 96.4%, covergroups 98.15%).
- `./run_sva.sh vcs` and `./run_sva.sh verilator`: SVA PASS, 540 outputs
  match both models.
- JasperGold re-run after the `default` change: same result as before,
  36 proven, all covers reached (`formal/jasper/fir_results.txt`, 192 s).
