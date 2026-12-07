//  =============================================================================
// // custom_dds_4ch.v  (PARALLEL-BUS VERSION — correct for adrv9001_dual)
// // =============================================================================

`timescale 1ns/100ps

module custom_dds_4ch #(
    parameter NUM_CH = 4,
    parameter DATA_W = 16,
    parameter SAMPLE_RATE_HZ = 122880000,
    parameter TDATA_W = NUM_CH * 2 * DATA_W
) (
    // === TX clocks: one per TX channel ===
    //   Every TX channel of an adrv9001_dual lives in its own clock domain:
    //     ch0 = axi_adrv9001_1/dac_1_clk  (chip1 TX1)
    //     ch1 = axi_adrv9001_1/dac_2_clk  (chip1 TX2)
    //     ch2 = axi_adrv9001_2/dac_1_clk  (chip2 TX1)
    //     ch3 = axi_adrv9001_2/dac_2_clk  (chip2 TX2)
    //   The DDS for a channel MUST run in that channel's clock domain,
    //   otherwise the 16-bit DDS output crosses a clock boundary on its way
    //   into axi_adrv9001 and the tone is corrupted by metastability.
    input  logic                      dac_clk0,
    input  logic                      dac_clk1,
    input  logic                      dac_clk2,
    input  logic                      dac_clk3,

    // === TX sample strobes: one per TX channel ===
    //   These are the axi_adrv9001 TX sample-request strobes:
    //     ch0 = axi_adrv9001_1/dac_1_valid_i0   (chip1 TX1)
    //     ch1 = axi_adrv9001_1/dac_2_valid_i0   (chip1 TX2)
    //     ch2 = axi_adrv9001_2/dac_1_valid_i0   (chip2 TX1)
    //     ch3 = axi_adrv9001_2/dac_2_valid_i0   (chip2 TX2)
    //   The DDS phase advances once per strobe, so the tone frequency and the
    //   sample rate are consistent (f_out = ftw/2^32 * f_sample), exactly
    //   like ADI's internal ad_dds.
    input  logic                      dac_valid0,
    input  logic                      dac_valid1,
    input  logic                      dac_valid2,
    input  logic                      dac_valid3,

    input  logic                      s_axi_aclk,
    input  logic                      s_axi_aresetn,

    input  logic [31:0]               s_axi_awaddr,
    input  logic                      s_axi_awvalid,
    output logic                      s_axi_awready,
    input  logic [31:0]               s_axi_wdata,
    input  logic [3:0]                s_axi_wstrb,
    input  logic                      s_axi_wvalid,
    output logic                      s_axi_wready,
    output logic [1:0]                s_axi_bresp,
    output logic                      s_axi_bvalid,
    input  logic                      s_axi_bready,
    input  logic [31:0]               s_axi_araddr,
    input  logic                      s_axi_arvalid,
    output logic                      s_axi_arready,
    output logic [31:0]               s_axi_rdata,
    output logic [1:0]                s_axi_rresp,
    output logic                      s_axi_rvalid,
    input  logic                      s_axi_rready,

    // TX DMA inputs (two channels per path)
    input  logic [DATA_W-1:0]         dma_tx0_i0, dma_tx0_q0,
    input  logic [DATA_W-1:0]         dma_tx0_i1, dma_tx0_q1,
    input  logic [DATA_W-1:0]         dma_tx1_i0, dma_tx1_q0,
    input  logic [DATA_W-1:0]         dma_tx2_i0, dma_tx2_q0,
    input  logic [DATA_W-1:0]         dma_tx2_i1, dma_tx2_q1,
    input  logic [DATA_W-1:0]         dma_tx3_i0, dma_tx3_q0,
    //input  logic [DATA_W-1:0]         dma_tx3_i1, dma_tx3_q1,

    // TX outputs (both channels driven)
    output logic [DATA_W-1:0]         mux_tx0_i0, mux_tx0_q0,
    output logic [DATA_W-1:0]         mux_tx0_i1, mux_tx0_q1,
    output logic [DATA_W-1:0]         mux_tx1_i0, mux_tx1_q0,
   // output logic [DATA_W-1:0]         mux_tx1_i1, mux_tx1_q1,
    output logic [DATA_W-1:0]         mux_tx2_i0, mux_tx2_q0,
    output logic [DATA_W-1:0]         mux_tx2_i1, mux_tx2_q1,
    output logic [DATA_W-1:0]         mux_tx3_i0, mux_tx3_q0
    //output logic [DATA_W-1:0]         mux_tx3_i1, mux_tx3_q1,

);

    logic                      global_enable_axi;
    logic [NUM_CH-1:0]         tx_mux_sel_axi;
    logic [NUM_CH*32-1:0]      ch_freq_axi;
    logic [NUM_CH*16-1:0]      ch_scale_axi;
    logic [NUM_CH*16-1:0]      ch_phase_axi;
    logic [NUM_CH-1:0]         ch_enable_axi;
    logic                      adc_capture_start_axi;
    logic [31:0]               adc_sample_count_axi;
    logic                      adc_capture_busy_axi;
    logic                      adc_capture_done_axi;

    axi_lite_regs #(
        .NUM_CH(NUM_CH),
        .SAMPLE_RATE_HZ(SAMPLE_RATE_HZ)
    ) i_regs (
        .s_axi_aclk          (s_axi_aclk),
        .s_axi_aresetn       (s_axi_aresetn),
        .s_axi_awaddr        (s_axi_awaddr),
        .s_axi_awvalid       (s_axi_awvalid),
        .s_axi_awready       (s_axi_awready),
        .s_axi_wdata         (s_axi_wdata),
        .s_axi_wstrb         (s_axi_wstrb),
        .s_axi_wvalid        (s_axi_wvalid),
        .s_axi_wready        (s_axi_wready),
        .s_axi_bresp         (s_axi_bresp),
        .s_axi_bvalid        (s_axi_bvalid),
        .s_axi_bready        (s_axi_bready),
        .s_axi_araddr        (s_axi_araddr),
        .s_axi_arvalid       (s_axi_arvalid),
        .s_axi_arready       (s_axi_arready),
        .s_axi_rdata         (s_axi_rdata),
        .s_axi_rresp         (s_axi_rresp),
        .s_axi_rvalid        (s_axi_rvalid),
        .s_axi_rready        (s_axi_rready),
        .global_enable       (global_enable_axi),
        .tx_mux_sel          (tx_mux_sel_axi),
        .ch_freq             (ch_freq_axi),
        .ch_scale            (ch_scale_axi),
        .ch_phase            (ch_phase_axi),
        .ch_enable           (ch_enable_axi),
        .adc_capture_start   (adc_capture_start_axi),
        .adc_sample_count    (adc_sample_count_axi),
        .adc_capture_busy    (adc_capture_busy_axi),
        .adc_capture_done    (adc_capture_done_axi)
    );

    // =========================================================================
    // 2. Per-channel clock / strobe aliases
    //    Pure net aliases (no logic), so Vivado routes each one as a real
    //    clock on that channel's domain.
    // =========================================================================
    wire ch_clk   [NUM_CH];
    wire ch_valid [NUM_CH];

    assign ch_clk[0]   = dac_clk0;
    assign ch_clk[1]   = dac_clk1;
    assign ch_clk[2]   = dac_clk2;
    assign ch_clk[3]   = dac_clk3;

    assign ch_valid[0] = dac_valid0;
    assign ch_valid[1] = dac_valid1;
    assign ch_valid[2] = dac_valid2;
    assign ch_valid[3] = dac_valid3;

    // =========================================================================
    // 3. CDC: s_axi_aclk -> per-channel TX clock domain
    // =========================================================================
    logic [NUM_CH-1:0]         global_enable_dac;
    logic [NUM_CH-1:0]         tx_mux_sel_dac;
    logic [NUM_CH-1:0]         ch_enable_dac;
    logic [31:0]               ch_freq_dac  [NUM_CH];
    logic [15:0]               ch_scale_dac [NUM_CH];
    logic [15:0]               ch_phase_dac [NUM_CH];
    logic                      adc_capture_start_dac;
    logic [31:0]               adc_sample_count_dac;

    genvar gc, gb;
    generate
        for (gc = 0; gc < NUM_CH; gc = gc + 1) begin : gen_cdc_ctrl
            cdc_bit i_cdc_gen (.clk_dst(ch_clk[gc]), .bit_src(global_enable_axi), .bit_dst(global_enable_dac[gc]));
            cdc_bit i_cdc_mux (.clk_dst(ch_clk[gc]), .bit_src(tx_mux_sel_axi[gc]), .bit_dst(tx_mux_sel_dac[gc]));
            cdc_bit i_cdc_en  (.clk_dst(ch_clk[gc]), .bit_src(ch_enable_axi[gc]),  .bit_dst(ch_enable_dac[gc]));
        end
    endgenerate

    generate
        for (gc = 0; gc < NUM_CH; gc = gc + 1) begin : gen_cdc_config
            for (gb = 0; gb < 32; gb = gb + 1) begin : gen_cdc_freq
                cdc_bit i_cdc (.clk_dst(ch_clk[gc]), .bit_src(ch_freq_axi[32*gc + gb]),  .bit_dst(ch_freq_dac[gc][gb]));
            end
            for (gb = 0; gb < 16; gb = gb + 1) begin : gen_cdc_scale
                cdc_bit i_cdc (.clk_dst(ch_clk[gc]), .bit_src(ch_scale_axi[16*gc + gb]), .bit_dst(ch_scale_dac[gc][gb]));
            end
            for (gb = 0; gb < 16; gb = gb + 1) begin : gen_cdc_phase
                cdc_bit i_cdc (.clk_dst(ch_clk[gc]), .bit_src(ch_phase_axi[16*gc + gb]), .bit_dst(ch_phase_dac[gc][gb]));
            end
        end
    endgenerate

    // ADC capture path runs in channel 0's clock domain.
    cdc_pulse i_cdc_adc_start (
        .clk_src(s_axi_aclk), .clk_dst(ch_clk[0]),
        .pulse_src(adc_capture_start_axi), .pulse_dst(adc_capture_start_dac)
    );
    for (gb = 0; gb < 32; gb = gb + 1) begin : gen_cdc_count
        cdc_bit i_cdc (.clk_dst(ch_clk[0]), .bit_src(adc_sample_count_axi[gb]), .bit_dst(adc_sample_count_dac[gb]));
    end

    // =========================================================================
    // 4. DDS cores - one per channel, each in its own TX clock domain
    // =========================================================================
    logic signed [DATA_W-1:0] dds_i [NUM_CH];
    logic signed [DATA_W-1:0] dds_q [NUM_CH];

    genvar gd;
    generate
        for (gd = 0; gd < NUM_CH; gd = gd + 1) begin : gen_dds
            custom_dds_core #(
                .PHASE_DW       (32),
                .AMP_DW         (DATA_W),
                .LUT_ADDR_WIDTH (12)
            ) i_dds_core (
                .clk            (ch_clk[gd]),
                .rst_n          (1'b1),
                .dac_valid      (ch_valid[gd]),
                .freq_word      (ch_freq_dac[gd]),
                .scale          (ch_scale_dac[gd]),
                .phase_offset   (ch_phase_dac[gd]),
                .enable         (ch_enable_dac[gd] & global_enable_dac[gd]),
                .i_out          (dds_i[gd]),
                .q_out          (dds_q[gd])
            );
        end
    endgenerate

    // TX mux: drive BOTH channels of each path (combinational)
    assign mux_tx0_i0 = tx_mux_sel_dac[0] ? dds_i[0] : dma_tx0_i0;
    assign mux_tx0_q0 = tx_mux_sel_dac[0] ? dds_q[0] : dma_tx0_q0;
    assign mux_tx0_i1 = tx_mux_sel_dac[0] ? dds_i[0] : dma_tx0_i1;
    assign mux_tx0_q1 = tx_mux_sel_dac[0] ? dds_q[0] : dma_tx0_q1;

    assign mux_tx1_i0 = tx_mux_sel_dac[1] ? dds_i[1] : dma_tx1_i0;
    assign mux_tx1_q0 = tx_mux_sel_dac[1] ? dds_q[1] : dma_tx1_q0;
  //  assign mux_tx1_i1 = tx_mux_sel_dac[1] ? dds_i[1] : dma_tx1_i1;
 //   assign mux_tx1_q1 = tx_mux_sel_dac[1] ? dds_q[1] : dma_tx1_q1;

    assign mux_tx2_i0 = tx_mux_sel_dac[2] ? dds_i[2] : dma_tx2_i0;
    assign mux_tx2_q0 = tx_mux_sel_dac[2] ? dds_q[2] : dma_tx2_q0;
    assign mux_tx2_i1 = tx_mux_sel_dac[2] ? dds_i[2] : dma_tx2_i1;
    assign mux_tx2_q1 = tx_mux_sel_dac[2] ? dds_q[2] : dma_tx2_q1;

    assign mux_tx3_i0 = tx_mux_sel_dac[3] ? dds_i[3] : dma_tx3_i0;
    assign mux_tx3_q0 = tx_mux_sel_dac[3] ? dds_q[3] : dma_tx3_q0;
  //  assign mux_tx3_i1 = tx_mux_sel_dac[3] ? dds_i[3] : dma_tx3_i1;
 //   assign mux_tx3_q1 = tx_mux_sel_dac[3] ? dds_q[3] : dma_tx3_q1;


endmodule

// --- CDC primitives ---
module cdc_bit (
    input  logic clk_dst,
    input  logic bit_src,
    output logic bit_dst
);
    (* ASYNC_REG = "TRUE" *) logic sync1;
    (* ASYNC_REG = "TRUE" *) logic bit_dst_r;

    always_ff @(posedge clk_dst) begin
        sync1     <= bit_src;
        bit_dst_r <= sync1;
    end
    assign bit_dst = bit_dst_r;
endmodule

module cdc_pulse (
    input  logic clk_src,
    input  logic clk_dst,
    input  logic pulse_src,
    output logic pulse_dst
);
    logic toggle_src = 1'b0;
    (* ASYNC_REG = "TRUE" *) logic toggle_dst_sync1;
    (* ASYNC_REG = "TRUE" *) logic toggle_dst_sync2;
    (* ASYNC_REG = "TRUE" *) logic toggle_dst_prev;

    always_ff @(posedge clk_src) begin
        if (pulse_src) toggle_src <= ~toggle_src;
    end
    always_ff @(posedge clk_dst) begin
        toggle_dst_sync1 <= toggle_src;
        toggle_dst_sync2 <= toggle_dst_sync1;
        toggle_dst_prev  <= toggle_dst_sync2;
    end
    assign pulse_dst = toggle_dst_sync2 ^ toggle_dst_prev;
endmodule

