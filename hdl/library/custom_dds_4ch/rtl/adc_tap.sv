// // =============================================================================
// // adc_tap.v
// // =============================================================================
// // Taps 4 ADC channels (each I+Q) and packs them into an AXI-Stream master
// // interface for connection to an AXI DMA engine (e.g., ADI's axi_dmac).
// //
// // Data format per clock cycle:
// //   TDATA[15:0]   = CH0_I
// //   TDATA[31:16]  = CH0_Q
// //   TDATA[47:32]  = CH1_I
// //   TDATA[63:48]  = CH1_Q
// //   TDATA[79:64]  = CH2_I
// //   TDATA[95:80]  = CH2_Q
// //   TDATA[111:96] = CH3_I
// //   TDATA[127:112]= CH3_Q
// //
// // The capture is started by a 1-cycle pulse on capture_start. The IP
// // then sends `sample_count` beats of TDATA and deasserts TVALID.
// // =============================================================================

// `timescale 1ns/100ps

// module adc_tap #(
//     parameter DATA_W = 16,
//     parameter NUM_CH = 4,          // 4 ADC channels, each I+Q = 8 samples
//     parameter TDATA_W = NUM_CH * 2 * DATA_W  // 128 bits
// ) (
//     input  logic                      clk,
//     input  logic                      rst_n,

//     // Control (from AXI-Lite, already in clk domain)
//     input  logic                      capture_start,   // 1-cyc pulse
//     input  logic [31:0]               sample_count,    // samples to capture

//     // ADC inputs (from axi_adrv9001_rx, in clk domain)
//     input  logic [DATA_W-1:0]         adc0_i,  adc0_q,
//     input  logic [DATA_W-1:0]         adc1_i,  adc1_q,
//     input  logic [DATA_W-1:0]         adc2_i,  adc2_q,
//     input  logic [DATA_W-1:0]         adc3_i,  adc3_q,

//     // AXI-Stream master (to axi_dmac)
//     output logic                      m_axis_tvalid,
//     output logic [TDATA_W-1:0]        m_axis_tdata,
//     input  logic                      m_axis_tready,
//     output logic                      m_axis_tlast,

//     // Status
//     output logic                      capture_busy,
//     output logic                      capture_done    // 1-cyc pulse on completion
// );

//     // =========================================================================
//     // Capture state machine
//     // =========================================================================
//     typedef enum logic [1:0] {
//         IDLE  = 2'b00,
//         CAPTURE = 2'b01,
//         DONE  = 2'b10
//     } state_t;

//     state_t state;
//     logic [31:0] sample_counter;

//     always_ff @(posedge clk) begin
//         if (!rst_n) begin
//             state          <= IDLE;
//             sample_counter <= '0;
//             capture_busy   <= 1'b0;
//             capture_done   <= 1'b0;
//             m_axis_tvalid  <= 1'b0;
//             m_axis_tlast   <= 1'b0;
//         end else begin
//             capture_done <= 1'b0;  // default: deassert

//             case (state)
//                 IDLE: begin
//                     capture_busy  <= 1'b0;
//                     m_axis_tvalid <= 1'b0;
//                     m_axis_tlast  <= 1'b0;
//                     if (capture_start && sample_count > 0) begin
//                         state          <= CAPTURE;
//                         sample_counter <= '0;
//                         capture_busy   <= 1'b1;
//                         m_axis_tvalid  <= 1'b1;
//                     end
//                 end

//                 CAPTURE: begin
//                     m_axis_tvalid <= 1'b1;
//                     if (m_axis_tready) begin
//                         sample_counter <= sample_counter + 1;
//                         if (sample_counter == sample_count - 1) begin
//                             // Last sample
//                             m_axis_tlast <= 1'b1;
//                             state        <= DONE;
//                         end
//                     end
//                 end

//                 DONE: begin
//                     m_axis_tvalid <= 1'b0;
//                     m_axis_tlast  <= 1'b0;
//                     capture_busy  <= 1'b0;
//                     capture_done  <= 1'b1;
//                     state         <= IDLE;
//                 end

//                 default: state <= IDLE;
//             endcase
//         end
//     end

//     // =========================================================================
//     // Pack 4 channels × (I,Q) into TDATA
//     // =========================================================================
//     always_ff @(posedge clk) begin
//         if (!rst_n) begin
//             m_axis_tdata <= '0;
//         end else begin
//             m_axis_tdata <= {
//                 adc3_q, adc3_i,
//                 adc2_q, adc2_i,
//                 adc1_q, adc1_i,
//                 adc0_q, adc0_i
//             };
//         end
//     end

// endmodule

`timescale 1ns/100ps

module adc_tap #(
    parameter DATA_W = 16,
    parameter NUM_CH = 4,
    parameter TDATA_W = NUM_CH * 2 * DATA_W
) (
    input  logic                      clk,
    input  logic                      rst_n,
    input  logic                      capture_start,
    input  logic [31:0]               sample_count,
    input  logic [DATA_W-1:0]         adc0_i,  adc0_q,
    input  logic [DATA_W-1:0]         adc1_i,  adc1_q,
    input  logic [DATA_W-1:0]         adc2_i,  adc2_q,
    input  logic [DATA_W-1:0]         adc3_i,  adc3_q,
    output logic                      m_axis_tvalid,
    output logic [TDATA_W-1:0]        m_axis_tdata,
    input  logic                      m_axis_tready,
    output logic                      m_axis_tlast,
    output logic                      capture_busy,
    output logic                      capture_done
);

    typedef enum logic [1:0] { IDLE, CAPTURE, DONE } state_t;
    state_t state;
    logic [31:0] sample_counter;
    logic [TDATA_W-1:0] packed_adc;

    always_comb begin
        packed_adc = {
            adc3_q, adc3_i,
            adc2_q, adc2_i,
            adc1_q, adc1_i,
            adc0_q, adc0_i
        };
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state          <= IDLE;
            sample_counter <= '0;
            capture_busy   <= 1'b0;
            capture_done   <= 1'b0;
            m_axis_tvalid  <= 1'b0;
            m_axis_tlast   <= 1'b0;
            m_axis_tdata   <= '0;
        end else begin
            capture_done <= 1'b0;

            case (state)
                IDLE: begin
                    capture_busy  <= 1'b0;
                    m_axis_tvalid <= 1'b0;
                    m_axis_tlast  <= 1'b0;
                    if (capture_start && sample_count > 0) begin
                        state          <= CAPTURE;
                        sample_counter <= '0;
                        capture_busy   <= 1'b1;
                        m_axis_tvalid  <= 1'b1;
                        m_axis_tdata   <= packed_adc;
                    end
                end

                CAPTURE: begin
                    if (m_axis_tvalid && m_axis_tready) begin
                        if (sample_counter == sample_count - 1) begin
                            m_axis_tvalid <= 1'b0;
                            m_axis_tlast  <= 1'b0;
                            state         <= DONE;
                        end else begin
                            sample_counter <= sample_counter + 1;
                            m_axis_tlast   <= (sample_counter + 1 == sample_count - 1);
                            m_axis_tdata   <= packed_adc;
                        end
                    end
                end

                DONE: begin
                    m_axis_tvalid <= 1'b0;
                    m_axis_tlast  <= 1'b0;
                    capture_busy  <= 1'b0;
                    capture_done  <= 1'b1;
                    state         <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule