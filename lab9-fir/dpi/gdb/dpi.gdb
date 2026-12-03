# GDB session B: debug the C++ reference model while VCS runs the UVM
# testbench (tb_fir_uvm.sv calls it through DPI-C). Build simv with -g on the
# C++ side (see run_gdb_dpi.sh), then: gdb -q -batch -x dpi.gdb --args ./simv ...
set pagination off
set breakpoint pending on
break fir_ref_set_coeff
break fir_ref_push
run
echo \n--- first DPI-C call from SystemVerilog: coefficient write ---\n
bt 4
print addr
print/x data
delete 1
continue
echo \n--- first fir_ref_push from the scoreboard ---\n
bt 4
print/x sample
finish
echo \n--- first push after 64 samples since reset (model primed) ---\n
delete
break fir_ref_push if fir_ref_primed() == 1
continue
print/x sample
finish
delete
continue
