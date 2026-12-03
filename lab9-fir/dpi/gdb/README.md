# GDB on the FIR C++ reference model

GDB 8.2 (RHEL 8) on the Columbia servers, 2026-12-02. Logs are not kept in
the repo; rerun to see them.

## A. Unit test: break where the accumulator wraps (`wrap.gdb`)

```
g++ -std=c++11 -g -O0 -I.. ../fir_ref_model.cpp ../test_fir_ref_model.cpp -o test_fir
gdb -q -batch -x wrap.gdb ./test_fir
```

A conditional breakpoint on the accumulate line
(`(int)acc >= 0 && (int)(acc + (unsigned)product) < 0`) stops at the first
signed wrap: `test_overflow_wraps` -> `fir_ref_push` -> `FirRefModel::push`,
third full-scale sample, tap k = 2, acc = 0x7FFE0002 + product 1,073,676,289
-> -1,073,938,429 as int32. `finish` shows the output 32762 (0x7FFA), equal to
acc[30:15] of 3 x 0x7FFF^2 computed by hand. All unit tests pass.

## B. Inside the VCS UVM simulation (`run_gdb_dpi.sh`, `dpi.gdb`)

Builds `uvm/tb_fir_uvm.sv` with the C++ model compiled `-g -O0` and runs
`simv` under GDB. Breakpoints on the DPI-C entry points stop in C++ on calls
from SystemVerilog: the first `fir_ref_set_coeff` (addr 0, data 0x80), the
scoreboard's first `fir_ref_push`, and (conditional on `fir_ref_primed()`)
the first push after 64 samples (0x4000 -> 64). The backtraces show the
VCS-generated callers in `simv.daidir`. The test then completes as usual:
544 outputs checked, 0 mismatches, UVM_ERROR 0.
