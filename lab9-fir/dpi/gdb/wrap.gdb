# GDB session A: stop the C++ FIR model at the exact tap where the 32-bit
# accumulator first wraps past +2^31 (signed view), and inspect it.
# Run: g++ -std=c++11 -g -O0 -I.. ../fir_ref_model.cpp ../test_fir_ref_model.cpp -o test_fir
#      gdb -q -batch -x wrap.gdb ./test_fir
set pagination off
set print pretty on
break fir_ref_model.cpp:29 if (int)acc >= 0 && (int)(acc + (unsigned)product) < 0
run
echo \n--- first signed wrap of the accumulator ---\n
bt 3
info locals
print/x acc
print (int)acc
print product
print (int)(acc + (unsigned)product)
print this->coeff_[k]
print this->hist_[k]
print this->since_reset_
delete
echo \n--- let the call finish: returned output = acc[30:15] ---\n
finish
continue
