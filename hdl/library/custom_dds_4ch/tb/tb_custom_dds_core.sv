// =============================================================================
// tb_custom_dds_core.sv
// =============================================================================
// Verifies the custom_dds_core used by the custom_dds_4ch IP:
//
//  1. Amplitude: with scale = 0x4000 (signed Q1.14 = 1.0x) the sine must
//     reach ~32767 / ~-32767.
//  2. Frequency: the phase accumulator must advance ONLY on `dac_valid`.
//     With ftw = 2^32 / 16 and a valid strobe every 16 clocks, the output
//     must complete exactly one full cycle per 16 valid pulses.
//
// Run with (Vivado 2022.2):
//   xvlog -sv tb_custom_dds_core.sv ../custom_dds_core.sv
//   xelab  tb_custom_dds_core -s tb_custom_dds_core_sim
//   xsim   tb_custom_dds_core_sim -runall
// =============================================================================

`timescale 1ns/100ps

module tb_custom_dds_core;

    localparam int PHASE_DW       = 32;
    localparam int AMP_DW         = 16;
    localparam int LUT_ADDR_WIDTH = 12;

    localparam int VALID_DIV = 16;                       // valid strobe period (clocks)
    localparam int FTW      = 32'h1000_0000;             // 2^32/16 -> 1/16 circle per valid

    logic                     clk = 1'b0;
    logic                     rst_n = 1'b0;
    logic                     dac_valid = 1'b0;
    logic [PHASE_DW-1:0]      freq_word = FTW;
    logic [15:0]              scale = 16'h4000;   // Q1.14 signed -> 1.0x
    logic [15:0]              phase_offset = 16'h0000;
    logic                     enable = 1'b1;
    logic signed [AMP_DW-1:0] i_out;
    logic signed [AMP_DW-1:0] q_out;

    int peak;
    int trough;
    int valid_cnt;
    int zero_crossings;
    logic signed [AMP_DW-1:0] prev_i;
    int errors;

    custom_dds_core #(
        .PHASE_DW       (PHASE_DW),
        .AMP_DW         (AMP_DW),
        .LUT_ADDR_WIDTH (LUT_ADDR_WIDTH)
    ) dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .freq_word    (freq_word),
        .scale        (scale),
        .phase_offset (phase_offset),
        .enable       (enable),
        .dac_valid    (dac_valid),
        .i_out        (i_out),
        .q_out        (q_out)
    );

    always #5 clk = ~clk;

    // valid strobe every VALID_DIV clocks
    always @(posedge clk) begin
        dac_valid <= (valid_cnt == VALID_DIV - 1);
        valid_cnt <= (valid_cnt == VALID_DIV - 1) ? 0 : valid_cnt + 1;
    end

    always @(posedge clk) begin
        if (rst_n && enable) begin
            if (i_out > peak)    peak    = i_out;
            if (i_out < trough)  trough  = i_out;
            // count upward zero crossings of the I output
            if (prev_i <= 0 && i_out > 0)
                zero_crossings = zero_crossings + 1;
            prev_i <= i_out;
        end
    end

    initial begin
        peak          = -32768;
        trough        =  32767;
        valid_cnt     = 0;
        zero_crossings = 0;
        prev_i        = 0;
        errors        = 0;

        $display("=======================================================================");
        $display(" tb_custom_dds_core : scale=0x%04h (Q1.14, 1.0x), ftw=0x%08h, valid every %0d clk",
                 scale, freq_word, VALID_DIV);
        $display("=======================================================================");

        repeat (5) @(posedge clk);
        rst_n <= 1'b1;

        // let the pipeline settle
        repeat (64) @(posedge clk);
        peak   = -32768;
        trough =  32767;
        zero_crossings = 0;

        // 64 valid pulses -> expect 4 full cycles -> 4 upward zero crossings
        repeat (64 * VALID_DIV) @(posedge clk);

        $display("  peak              = %0d", peak);
        $display("  trough            = %0d", trough);
        $display("  upward zero cross = %0d  (expect 4)", zero_crossings);

        if (peak < 30000) begin
            $display("  [FAIL] peak %0d is far below the expected ~32767", peak);
            errors = errors + 1;
        end else begin
            $display("  [PASS] peak %0d is a full-scale sine", peak);
        end

        if (trough > -30000) begin
            $display("  [FAIL] trough %0d is far above the expected ~-32767", trough);
            errors = errors + 1;
        end else begin
            $display("  [PASS] trough %0d is a full-scale sine", trough);
        end

        if (zero_crossings != 4) begin
            $display("  [FAIL] %0d zero crossings in 64 valid pulses, expected 4", zero_crossings);
            $display("         -> the phase accumulator is not gated by dac_valid");
            errors = errors + 1;
        end else begin
            $display("  [PASS] exactly 4 cycles in 64 valid pulses -> dac_valid gating is correct");
        end

        $display("----------------------------------------------------------------------");
        if (errors == 0)
            $display(" RESULT: PASS");
        else
            $display(" RESULT: FAIL (%0d check(s) failed)", errors);
        $display("=======================================================================");

        $finish;
    end

endmodule
