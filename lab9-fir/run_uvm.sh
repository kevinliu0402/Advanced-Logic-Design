#!/bin/bash
# Compile and run this repo's FIR UVM testbench with VCS.
# The SVA bind is compiled too. A good run prints "UVM PASS fir".
# COV=1 ./run_uvm.sh also collects line/cond/FSM/toggle/branch coverage on
# the DUT only and writes a URG text report (urg/dashboard.txt, urg/modinfo.txt).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${TMPDIR:-/tmp}/kl3755_uvm/fir"
rm -rf "$OUT"
mkdir -p "$OUT"

# C++ reference model, called from the scoreboard through DPI-C. VCS builds
# it with make, which cannot handle spaces in paths, so compile a copy.
mkdir -p "$OUT/dpi"
cp "${ROOT}/dpi/fir_ref_model.cpp" "${ROOT}/dpi/fir_ref_model.h" "$OUT/dpi/"

cd "$OUT"
COV_OPTS=()
SIM_COV=()
if [ "${COV:-0}" = "1" ]; then
    # DUT only: the bound SVA checker sits under dut but is verification
    # code, so it is excluded. -cm_noconst drops signals tied to a constant
    # (the clock gate's scan-only test_en) from condition and toggle coverage.
    printf '+tree tb_fir_uvm.dut\n-module fir_core_sva\n' > cov_hier.cfg
    COV_OPTS=(-cm line+cond+fsm+tgl+branch -cm_hier cov_hier.cfg -cm_noconst)
    SIM_COV=(-cm line+cond+fsm+tgl+branch)
fi
vcs -sverilog -full64 ${COV_OPTS[@]+"${COV_OPTS[@]}"} \
    -ntb_opts uvm-1.2 \
    -timescale=1ns/1ps \
    -assert enable_hier \
    "${ROOT}/dpi/fir_ref_dpi_pkg.sv" \
    "${ROOT}/rtl/fir_core.v" \
    "${ROOT}/rtl/fir_alu.v" \
    "${ROOT}/rtl/cmem.v" \
    "${ROOT}/rtl/reg_file.v" \
    "${ROOT}/rtl/fir_icg.v" \
    "${ROOT}/rtl/fir_pmu.v" \
    "${ROOT}/sva/fir_core_sva.sv" \
    "${ROOT}/uvm/tb_fir_uvm.sv" \
    "$OUT/dpi/fir_ref_model.cpp" \
    -CFLAGS "-std=c++11 -I$OUT/dpi" \
    -o simv
./simv +UVM_VERBOSITY=UVM_LOW -assert finish_maxfail=1 ${SIM_COV[@]+"${SIM_COV[@]}"} | tee sim.log
grep -q "UVM PASS fir" sim.log
grep -q "UVM_ERROR :    0" sim.log
grep -q "UVM_FATAL :    0" sim.log

if [ "${COV:-0}" = "1" ]; then
    urg -dir simv.vdb -format text -report urg > urg.log 2>&1
    echo "Coverage report: $OUT/urg"
    sed -n '1,40p' urg/dashboard.txt
fi
