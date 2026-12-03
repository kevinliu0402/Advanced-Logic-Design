// Replays matlab/gen_stim.m's stimulus (stim.txt) into fir_core and writes
// every checked output to rtl_out.txt for matlab/check_rtl.m.
//   P <hex>        priming sample, output not recorded
//   C <addr> <hex> coefficient write
//   S <hex>        sample whose output is recorded
`timescale 1ns/1ps

module tb_fir_matlab;
    logic        clk = 0, rstn = 0;
    logic [15:0] sample_in = '0, coeff_data = '0;
    logic [5:0]  coeff_addr = '0;
    logic        sample_valid = 0, coeff_we = 0;
    wire  [15:0] filter_out;
    wire         sample_ready, output_valid, busy;

    fir_core dut (.*);

    always #5 clk = ~clk;

    int stim, outf, code, n_out = 0;
    string kind;
    logic [15:0] a, d;

    // Send one sample and wait for its output. Returns the output.
    task automatic push(input logic [15:0] s, output logic [15:0] y);
        wait (sample_ready);
        @(posedge clk);
        sample_in    <= s;
        sample_valid <= 1;
        @(posedge clk);
        sample_valid <= 0;
        do @(posedge clk); while (!output_valid);
        y = filter_out;
    endtask

    initial begin
        logic [15:0] y;
        stim = $fopen("stim.txt", "r");
        outf = $fopen("rtl_out.txt", "w");
        if (stim == 0) $fatal(1, "cannot open stim.txt");
        repeat (5) @(posedge clk);
        rstn = 1;
        repeat (2) @(posedge clk);
        while (!$feof(stim)) begin
            code = $fscanf(stim, "%s", kind);
            if (code != 1) break;
            case (kind)
                "C": begin
                    code = $fscanf(stim, "%h %h", a, d);
                    @(posedge clk);
                    coeff_addr <= a[5:0];
                    coeff_data <= d;
                    coeff_we   <= 1;
                    @(posedge clk);
                    coeff_we   <= 0;
                end
                "P": begin
                    code = $fscanf(stim, "%h", d);
                    push(d, y);
                end
                "S": begin
                    code = $fscanf(stim, "%h", d);
                    push(d, y);
                    if ($isunknown(y)) $error("X on filter_out at output %0d", n_out);
                    $fdisplay(outf, "%04h", y);
                    n_out++;
                end
                default: $fatal(1, "bad stim line '%s'", kind);
            endcase
        end
        $fclose(outf);
        $display("tb_fir_matlab: wrote %0d outputs", n_out);
        $finish;
    end
endmodule
