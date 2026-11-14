#!/bin/bash
# Compile and run this repo's FIR SVA testbench.
#   ./run_sva.sh            VCS (default)
#   ./run_sva.sh verilator  Verilator 5.x
# An assertion failure stops the sim. A good run prints "SVA PASS fir".
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${TMPDIR:-/tmp}/kl3755_sva/fir"
rm -rf "$OUT"
mkdir -p "$OUT"

SRCS=(
    "${ROOT}/dpi/fir_ref_dpi_pkg.sv"
    "${ROOT}/rtl/fir_core.v"
    "${ROOT}/rtl/fir_alu.v"
    "${ROOT}/rtl/cmem.v"
    "${ROOT}/rtl/reg_file.v"
    "${ROOT}/rtl/fir_icg.v"
    "${ROOT}/rtl/fir_pmu.v"
    "${ROOT}/sva/fir_core_sva.sv"
    "${ROOT}/sva/tb_fir_core_sva.sv"
)
# C++ reference model, called from the testbench through DPI-C. Both
# simulators build it with make, which cannot handle spaces in paths, so
# compile a copy from the build directory.
mkdir -p "$OUT/dpi"
cp "${ROOT}/dpi/fir_ref_model.cpp" "${ROOT}/dpi/fir_ref_model.h" "$OUT/dpi/"
CSRCS=("$OUT/dpi/fir_ref_model.cpp")

cd "$OUT"
case "${1:-vcs}" in
    vcs)
        vcs -sverilog -full64 \
            -timescale=1ns/1ps \
            -assert enable_hier \
            "${SRCS[@]}" "${CSRCS[@]}" \
            -CFLAGS "-std=c++11 -I$OUT/dpi" \
            -o simv
        ./simv -assert finish_maxfail=1
        ;;
    verilator)
        verilator --binary --assert --timing \
            -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD -Wno-TICKCOUNT \
            --Mdir obj --top-module tb_fir_core_sva \
            -CFLAGS "-I$OUT/dpi" \
            "${SRCS[@]}" "${CSRCS[@]}"
        ./obj/Vtb_fir_core_sva
        ;;
    *)
        echo "usage: $0 [vcs|verilator]" >&2
        exit 2
        ;;
esac
