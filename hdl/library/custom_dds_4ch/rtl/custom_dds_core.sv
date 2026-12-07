
`timescale 1ns/100ps

module custom_dds_core #(
    parameter PHASE_DW       = 32,
    parameter AMP_DW         = 16,
    parameter LUT_ADDR_WIDTH = 12
) (
    input  logic                      clk,
    input  logic                      rst_n,
    input  logic [PHASE_DW-1:0]       freq_word,
    input  logic [15:0]               scale,
    input  logic [15:0]               phase_offset,
    input  logic                      enable,
    // TX sample strobe. The phase accumulator advances only when this is
    // asserted, so the DDS runs at the TX *sample* rate, exactly like ADI's
    // internal ad_dds (which is clocked by dac_data_out_req).
    // Tie to 1'b1 to free-run at the dac_clk rate instead - but then
    // f_out = freq_word/2^32 * f_dac_clk and the tone comes out
    // (f_dac_clk / f_sample) times higher than requested.
    input  logic                      dac_valid,
    output logic signed [AMP_DW-1:0]  i_out,
    output logic signed [AMP_DW-1:0]  q_out
);

    // Phase accumulators with initial phase load
    logic [PHASE_DW-1:0] phase_acc_i, phase_acc_q;
    logic                phase_loaded;

    logic [PHASE_DW-1:0] init_phase_i_32;
    logic [PHASE_DW-1:0] init_phase_q_32;

    assign init_phase_i_32 = {phase_offset, {(PHASE_DW-16){1'b0}}};
    assign init_phase_q_32 = init_phase_i_32 + (1 << (PHASE_DW - 2));  // +90°

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            phase_acc_i  <= '0;
            phase_acc_q  <= '0;
            phase_loaded <= 1'b0;
        end else if (!enable) begin
            phase_loaded <= 1'b0;
        end else if (!phase_loaded) begin
            phase_acc_i  <= init_phase_i_32;
            phase_acc_q  <= init_phase_q_32;
            phase_loaded <= 1'b1;
        end else if (dac_valid) begin
            phase_acc_i <= phase_acc_i + freq_word;
            phase_acc_q <= phase_acc_q + freq_word;
        end
    end

    // LUT addressing
    localparam int QTR_ADDR_WIDTH = LUT_ADDR_WIDTH - 2;
    localparam int QTR_LUT_DEPTH  = 2**QTR_ADDR_WIDTH;

    logic [LUT_ADDR_WIDTH-1:0] i_addr, q_addr;
    logic [1:0]                i_quadrant, q_quadrant;
    logic [QTR_ADDR_WIDTH-1:0] i_qtr_addr, q_qtr_addr;
    logic                      i_neg, q_neg;

    assign i_addr     = phase_acc_i[PHASE_DW-1 -: LUT_ADDR_WIDTH];
    assign i_quadrant = i_addr[LUT_ADDR_WIDTH-1 : LUT_ADDR_WIDTH-2];
    assign i_qtr_addr = i_quadrant[0] ? ~i_addr[QTR_ADDR_WIDTH-1:0]
                                      :  i_addr[QTR_ADDR_WIDTH-1:0];
    assign i_neg      = i_quadrant[1];

    assign q_addr     = phase_acc_q[PHASE_DW-1 -: LUT_ADDR_WIDTH];
    assign q_quadrant = q_addr[LUT_ADDR_WIDTH-1 : LUT_ADDR_WIDTH-2];
    assign q_qtr_addr = q_quadrant[0] ? ~q_addr[QTR_ADDR_WIDTH-1:0]
                                      :  q_addr[QTR_ADDR_WIDTH-1:0];
    assign q_neg      = q_quadrant[1];

    // Quarter-wave LUT
    (* ram_style = "block" *)
    logic unsigned [AMP_DW-2:0] quarter_lut [0:QTR_LUT_DEPTH-1];

    initial begin
        for (int i = 0; i < QTR_LUT_DEPTH; i++) begin
            automatic real phase_i = (2.0 * i * 3.14159265358979323846)
                                     / (2.0**LUT_ADDR_WIDTH);
            quarter_lut[i] = $rtoi($sin(phase_i) * ((2.0**(AMP_DW-1)) - 1.0));
        end
    end

    logic                     i_neg_r, q_neg_r;
    logic signed [AMP_DW-1:0] i_lut_out, q_lut_out;

    always_ff @(posedge clk) begin
        i_neg_r   <= i_neg;
        q_neg_r   <= q_neg;
        i_lut_out <= $signed({1'b0, quarter_lut[i_qtr_addr]});
        q_lut_out <= $signed({1'b0, quarter_lut[q_qtr_addr]});
    end

    logic signed [AMP_DW-1:0] i_signed, q_signed;
    logic signed [31:0]       i_prod, q_prod;
    logic signed [AMP_DW-1:0] i_scaled, q_scaled;

    always_ff @(posedge clk) begin
        i_signed <= i_neg_r ? -i_lut_out : i_lut_out;
        q_signed <= q_neg_r ? -q_lut_out : q_lut_out;
        i_prod   <= i_signed * $signed(scale);
        q_prod   <= q_signed * $signed(scale);
        i_scaled <= i_prod >>> 14;
        q_scaled <= q_prod >>> 14;
    end

    always_ff @(posedge clk) begin
        if (!rst_n || !enable) begin
            i_out <= '0;
            q_out <= '0;
        end else begin
            i_out <= i_scaled;
            q_out <= q_scaled;
        end
    end

endmodule
