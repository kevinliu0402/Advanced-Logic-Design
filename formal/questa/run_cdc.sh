#!/bin/bash
# Questa CDC on the async FIFO (RTL only, no SVA). Writes the CDC summary
# to $OUT/qv_out/cdc_detail.rpt. Needs Questa 2022.3+ and MGLS_LICENSE_FILE.
set -euo pipefail
R="$(cd "$(dirname "$0")/../.." && pwd)"
QV_BIN="$(dirname "$(readlink -f "$(command -v qverify)")")"
MT="$QV_BIN/../share/modeltech/linux_x86_64"   # vlog matching qverify
# MUTANT=nosync : write pointer reaches the read side with no flops
# MUTANT=oneflop: write pointer goes through a single flop
# Both must be reported as violations; the real RTL must have none.
MUTANT="${MUTANT:-none}"
OUT="${TMPDIR:-/tmp}/kl3755_questa/fifo_cdc_$MUTANT"
rm -rf "$OUT"; mkdir -p "$OUT"; cd "$OUT"
SYNC_W2R="$R/sync_w2r.v"
case "$MUTANT" in
    none) ;;
    nosync)
        SYNC_W2R=sync_w2r_mut.v
        sed -e 's/output reg \[ADDRSIZE:0\] rptr_sync/output [ADDRSIZE:0] rptr_sync/' \
            -e '/always @/,/end$/d' -e '/^ *end$/d' \
            -e 's/^endmodule/    assign rptr_sync = wptr;\nendmodule/' "$R/sync_w2r.v" > "$SYNC_W2R" ;;
    oneflop)
        SYNC_W2R=sync_w2r_mut.v
        sed -e 's/rptr_sync <= sync1;/rptr_sync <= wptr;/' "$R/sync_w2r.v" > "$SYNC_W2R" ;;
    *) echo "unknown MUTANT $MUTANT"; exit 2 ;;
esac

"$MT"/vlib work > /dev/null
"$MT"/vlog -sv "$R"/fifo.v "$R"/fifomem.v "$R"/wptr_full.v "$R"/rptr_empty.v \
    "$SYNC_W2R" "$R"/sync_r2w.v > vlog.log

cat > cdc.do <<'DO'
# Two unrelated clocks; each port belongs to the side that uses it.
netlist clock clk1 -group WCLK
netlist clock clk2 -group RCLK
netlist reset wrst_n -active_low -async
netlist reset rrst_n -active_low -async
netlist port domain winc wdata wfull -clock clk1
netlist port domain rinc rdata rempty -clock clk2
cdc run -d fifo
cdc generate report cdc_detail.rpt
exit
DO
qverify -c -od qv_out -do cdc.do > qverify.log 2>&1 || true
grep -iE "fatal|error " qverify.log | head -5 || true
echo "== MUTANT=$MUTANT =="
sed -n '/^Violations (/,/^Proven (/p' qv_out/cdc.rpt
