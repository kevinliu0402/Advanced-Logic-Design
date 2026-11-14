// SystemVerilog side of the C++ FIR reference model (dpi/fir_ref_model.cpp).
// int on both sides; the 16-bit values travel in the low bits.

package fir_ref_dpi_pkg;
    import "DPI-C" function void fir_ref_reset();
    import "DPI-C" function void fir_ref_set_coeff(input int addr, input int data);
    import "DPI-C" function int  fir_ref_push(input int sample);
    import "DPI-C" function int  fir_ref_primed();
endpackage
