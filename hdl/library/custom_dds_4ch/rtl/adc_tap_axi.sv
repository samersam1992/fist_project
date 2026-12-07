
module adc_tap_axi #(
    parameter DATA_W  = 16,
    parameter NUM_CH  = 4,
    parameter TDATA_W = NUM_CH * 2 * DATA_W
) (
    input  logic                      clk,
    input  logic                      rst_n,

    // Control
    input  logic                      capture_start,   // 1-cyc pulse
    input  logic [31:0]               sample_count,

    // Input AXI-Stream (tap source — does NOT pass through this module)
    input  logic                      s_axis_tvalid,
    input  logic [TDATA_W-1:0]        s_axis_tdata,
    input  logic                      s_axis_tlast,

    // Output AXI-Stream (snapshot to ADC DMA)
    output logic                      m_axis_tvalid,
    output logic [TDATA_W-1:0]        m_axis_tdata,
    input  logic                      m_axis_tready,
    output logic                      m_axis_tlast,

    // Status
    output logic                      capture_busy,
    output logic                      capture_done    // 1-cyc pulse
);

    typedef enum logic [1:0] {IDLE, CAPTURE, DONE} state_t;
    state_t state;
    logic [31:0] sample_counter;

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
                    end
                end

                CAPTURE: begin
                    // Only capture when input is valid
                    if (s_axis_tvalid) begin
                        m_axis_tvalid <= 1'b1;
                        m_axis_tdata  <= s_axis_tdata;
                        if (m_axis_tready) begin
                            sample_counter <= sample_counter + 1;
                            if (sample_counter == sample_count - 1) begin
                                m_axis_tlast <= 1'b1;
                                state        <= DONE;
                            end
                        end
                    end else begin
                        m_axis_tvalid <= 1'b0;
                    end
                end

                DONE: begin
                    m_axis_tvalid <= 1'b0;
                    m_axis_tlast  <= 1'b0;
                    capture_busy  <= 1'b0;
                    capture_done  <= 1'b1;
                    state         <= IDLE;
                end
            endcase
        end
    end

endmodule
