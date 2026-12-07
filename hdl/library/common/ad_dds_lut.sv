
`timescale 1ns/100ps

module ad_dds_lut #(
    parameter DISABLE        = 0,
    parameter DDS_DW         = 16,
    parameter PHASE_DW       = 16,
    parameter LUT_ADDR_WIDTH = 15
) (
    input  logic                              clk,
    input  logic                              dac_dds_format,
    input  logic                              dac_data_sync,
    input  logic                              dac_valid,
    input  logic [15:0]                       tone_1_scale,
    input  logic [15:0]                       tone_2_scale,
    input  logic [PHASE_DW-1:0]               tone_1_init_offset,
    input  logic [PHASE_DW-1:0]               tone_2_init_offset,
    input  logic [PHASE_DW-1:0]               tone_1_freq_word,
    input  logic [PHASE_DW-1:0]               tone_2_freq_word,
    output logic        [DDS_DW-1:0]          dac_dds_data

);

    generate
        if (DISABLE == 1) begin : gen_disabled
            assign dac_dds_data   = {DDS_DW{1'b0}};
        end else begin : gen_enabled

            // -----------------------------------------------------------------
            // Tone 1
            // -----------------------------------------------------------------
            logic signed [DDS_DW-1:0] tone1_out;
            logic [PHASE_DW-1:0]      tone1_phase;
            logic [LUT_ADDR_WIDTH-1:0] tone1_sin_addr;
            logic                     tone1_sync_edge;
            logic signed [DDS_DW-1:0] tone1_bram_out;
            logic signed [DDS_DW-1:0] tone1_sin_signed;

            dds_core_lut #(
                .PHASE_DW       (PHASE_DW),
                .AMP_DW         (DDS_DW),
                .LUT_ADDR_WIDTH (LUT_ADDR_WIDTH)    
            ) i_tone1 (
                .clk            (clk),
                .rst_n         (1'b0), 
                .dac_valid      (dac_valid),
                .dac_data_sync  (dac_data_sync),
                .ftw            (tone_1_freq_word),
                .init_offset    (tone_1_init_offset),
                .scale          (tone_1_scale),
                .sin_out        (tone1_out)
               
            );

            // -----------------------------------------------------------------
            // Tone 2
            // -----------------------------------------------------------------
            logic signed [DDS_DW-1:0] tone2_out;
            logic [PHASE_DW-1:0]      tone2_phase;
            logic [LUT_ADDR_WIDTH-1:0] tone2_sin_addr;
            logic                     tone2_sync_edge;
            logic signed [DDS_DW-1:0] tone2_bram_out;
            logic signed [DDS_DW-1:0] tone2_sin_signed;

            dds_core_lut #(
                .PHASE_DW       (PHASE_DW),
                .AMP_DW         (DDS_DW),
                .LUT_ADDR_WIDTH (LUT_ADDR_WIDTH)
            ) i_tone2 (
                .clk            (clk),
                .rst_n          (1'b0),
                .dac_valid      (dac_valid),
                .dac_data_sync  (dac_data_sync),
                .ftw            (tone_2_freq_word),
                .init_offset    (tone_2_init_offset),
                .scale          (tone_2_scale),
                .sin_out        (tone2_out)
              
            );

            // -----------------------------------------------------------------
            // Sum 
            // -----------------------------------------------------------------
            logic signed [DDS_DW:0]     sum_full;
            logic signed [DDS_DW-1:0]   sum_trunc;
            logic        [DDS_DW-1:0]   sum_format;

            always_ff @(posedge clk) begin
                sum_full   <= tone1_out + tone2_out;
                sum_trunc  <= sum_full[DDS_DW-1:0];
                sum_format <= {sum_trunc[DDS_DW-1] ^ dac_dds_format,
                               sum_trunc[DDS_DW-2:0]};
            end

            assign dac_dds_data  = sum_format;
           
        end
    endgenerate

endmodule

