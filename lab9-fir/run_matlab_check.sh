#!/bin/bash
# MATLAB golden-model check of the FIR RTL:
#   1. matlab/gen_stim.m writes the stimulus (stim.txt, cases.mat)
#   2. VCS runs tb/tb_fir_matlab.sv on it and writes rtl_out.txt
#   3. matlab/check_rtl.m compares the RTL outputs with fir_fixed_model.m
# A good run prints "MATLAB CHECK PASS".
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${TMPDIR:-/tmp}/kl3755_matlab/fir"
MATLAB="${MATLAB:-matlab}"
rm -rf "$OUT"; mkdir -p "$OUT"; cd "$OUT"

"$MATLAB" -batch "addpath('${ROOT}/matlab'); gen_stim('$OUT')"
vcs -sverilog -full64 -timescale=1ns/1ps \
    "${ROOT}"/rtl/{fir_core,fir_alu,cmem,reg_file,fir_icg,fir_pmu}.v \
    "${ROOT}/tb/tb_fir_matlab.sv" -o simv > vcs.log
./simv | tee sim.log
"$MATLAB" -batch "addpath('${ROOT}/matlab'); if ~check_rtl('$OUT'), exit(1); end" | tee check.log
grep -q "MATLAB CHECK PASS" check.log
