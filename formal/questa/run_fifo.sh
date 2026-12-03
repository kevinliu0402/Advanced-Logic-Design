#!/bin/bash
# Questa PropCheck (qverify) on the async FIFO: the same bound SVA that
# JasperGold proves (../jasper/fifo.tcl). Usage: ./run_fifo.sh [equal|wfast|rfast]
# Run on a machine with Questa 2022.3+ and MGLS_LICENSE_FILE set.
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)"
TAG="${1:-equal}"
case "$TAG" in
    equal) P1=10; P2=10 ;;
    wfast) P1=10; P2=30 ;;     # clk1 (write) 3x faster
    rfast) P1=30; P2=10 ;;     # clk2 (read) 3x faster
    *) echo "unknown ratio $TAG"; exit 2 ;;
esac
# Use the vlog/vlib shipped with qverify: an older ModelSim vlog on PATH
# writes libraries qverify cannot read (vopt-13342).
QV_BIN="$(dirname "$(readlink -f "$(command -v qverify)")")"
MT="$QV_BIN/../share/modeltech/linux_x86_64"
OUT="${TMPDIR:-/tmp}/kl3755_questa/fifo_$TAG"
rm -rf "$OUT"; mkdir -p "$OUT"; cd "$OUT"

"$MT"/vlib work > /dev/null
"$MT"/vlog -sv -mfcu -cuname fifo_bind +define+FORMAL \
    "$R"/fifo.v "$R"/fifomem.v "$R"/wptr_full.v "$R"/rptr_empty.v \
    "$R"/sync_w2r.v "$R"/sync_r2w.v \
    "$R"/sva/fifo_sva.sv "$R"/sva/fifo_formal.sv > vlog.log

cat > fifo.do <<DO
netlist clock clk1 -period $P1
netlist clock clk2 -period $P2
netlist reset wrst_n -active_low
netlist reset rrst_n -active_low
netlist cutpoint u_fifo_formal.pick
formal compile -d fifo -cuname fifo_bind
formal verify -timeout ${TIMEOUT:-30m}
exit
DO
qverify -c -od qv_out -do fifo.do > qverify.log 2>&1 || true
echo "== $TAG (clk1 $P1, clk2 $P2) =="
grep -iE "error|license" qverify.log | head -5 || true
sed -n '/Property Summary/,/^$/p;/Assertions/,/Total/p' qv_out/formal_verify.rpt 2>/dev/null | head -60 || true
