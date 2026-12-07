// =============================================================================
// tx_mux.v
// =============================================================================
// Per-channel TX mux: selects between DMA-provided samples and DDS-generated
// samples. One mux per I/Q pair.
//
// sel = 0: DMA path (from axi_adrv9001_tx DMA)
// sel = 1: DDS path (from custom_dds_core)
// =============================================================================

`timescale 1ns/100ps

module tx_mux #(
    parameter DATA_W = 16
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  sel,           // 0=DMA, 1=DDS
    input  logic [DATA_W-1:0]     dma_i,
    input  logic [DATA_W-1:0]     dma_q,
    input  logic [DATA_W-1:0]     dds_i,
    input  logic [DATA_W-1:0]     dds_q,
    output logic [DATA_W-1:0]     mux_i,
    output logic [DATA_W-1:0]     mux_q
);

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            mux_i <= '0;
            mux_q <= '0;
        end else begin
            if (sel) begin
                mux_i <= dds_i;
                mux_q <= dds_q;
            end else begin
                mux_i <= dma_i;
                mux_q <= dma_q;
            end
        end
    end

endmodule
