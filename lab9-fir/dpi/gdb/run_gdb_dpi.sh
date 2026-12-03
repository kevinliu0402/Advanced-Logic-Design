#!/bin/bash
# Build the FIR UVM testbench with the C++ model compiled -g -O0 and run it
# under GDB with dpi.gdb. Needs VCS and gdb.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"
OUT="${TMPDIR:-/tmp}/kl3755_gdb/fir"; rm -rf "$OUT"; mkdir -p "$OUT/dpi"
cp "$ROOT"/dpi/fir_ref_model.{cpp,h} "$OUT/dpi/"; cd "$OUT"
vcs -sverilog -full64 -ntb_opts uvm-1.2 -timescale=1ns/1ps -assert enable_hier \
    "$ROOT/dpi/fir_ref_dpi_pkg.sv" "$ROOT"/rtl/{fir_core,fir_alu,cmem,reg_file,fir_icg,fir_pmu}.v \
    "$ROOT/sva/fir_core_sva.sv" "$ROOT/uvm/tb_fir_uvm.sv" "$OUT/dpi/fir_ref_model.cpp" \
    -CFLAGS "-std=c++11 -g -O0 -I$OUT/dpi" -o simv > vcs.log 2>&1
gdb -q -batch -x "$HERE/dpi.gdb" --args ./simv -no_save +UVM_VERBOSITY=UVM_LOW 2>&1 | tee session_b.log
