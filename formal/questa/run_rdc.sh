#!/bin/bash
# Questa RDC (reset-domain crossing) on the async FIFO, RTL only.
# Needs Questa 2022.3+ (qverify) and MGLS_LICENSE_FILE.
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)"
QV_BIN="$(dirname "$(readlink -f "$(command -v qverify)")")"
MT="$QV_BIN/../share/modeltech/linux_x86_64"   # vlog matching qverify
OUT="${TMPDIR:-/tmp}/kl3755_questa/fifo_rdc"
rm -rf "$OUT"; mkdir -p "$OUT"; cd "$OUT"
"$MT"/vlib work > /dev/null
"$MT"/vlog -sv "$R"/fifo.v "$R"/fifomem.v "$R"/wptr_full.v "$R"/rptr_empty.v \
    "$R"/sync_w2r.v "$R"/sync_r2w.v > vlog.log
cat > rdc.do <<'DO'
netlist clock clk1 -group WCLK
netlist clock clk2 -group RCLK
netlist reset wrst_n -active_low -async
netlist reset rrst_n -active_low -async
netlist port domain winc wdata wfull -clock clk1
netlist port domain rinc rdata rempty -clock clk2
resetcheck run -d fifo
resetcheck generate report resetcheck_detail.rpt
exit
DO
qverify -c -od qv_out -do rdc.do > qverify.log 2>&1 || true
grep -E "^# (Fatal|Error)" qverify.log | head -5 || true
ls qv_out
