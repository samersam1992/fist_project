// /*=============================================================================
// // axi_lite_regs.v  (CLEAN VERSION)
// // =============================================================================
// // AXI4-Lite slave register interface for the custom_dds_4ch IP.
// // Standard single-process AXI-Lite slave with 32-bit registers.
// //
// # Register Map (byte offsets):
// # 0x000  VERSION            R    0x00010000
// # 0x004  CONTROL            R/W  [0]=global_enable, [7:4]=tx_mux_sel per ch
// # 0x008  STATUS             R    [3:0]=dds_active, [7:4]=adc_overflow
// # 0x00C  SAMPLE_RATE        R    DAC sample rate in Hz (compile-time)
// # 0x010  CH0_FREQ           R/W  32-bit frequency tuning word
// # 0x014  CH0_SCALE          R/W  16-bit scale (1.1.14), [15:0]
// # 0x018  CH0_PHASE          R/W  16-bit init phase, [15:0]
// # 0x01C  CH0_CTRL           R/W  [0]=enable
// # 0x020  CH1_FREQ           R/W
// # 0x024  CH1_SCALE
// # 0x028  CH1_PHASE
// # 0x02C  CH1_CTRL
// # 0x030  CH2_FREQ
// # 0x034  CH2_SCALE
// # 0x038  CH2_PHASE
// # 0x03C  CH2_CTRL
// # 0x040  CH3_FREQ
// # 0x044  CH3_SCALE
// # 0x048  CH3_PHASE
// # 0x04C  CH3_CTRL
// # 0x080  ADC_CTRL           R/W  [0]=capture_start (self-clearing pulse)
// # 0x084  ADC_STATUS         R    [0]=capture_busy, [1]=done_sticky
// # 0x088  ADC_SAMPLE_COUNT   R/W  32-bit, samples per capture
// # =============================================================================
// */
// `timescale 1ns/100ps

// module axi_lite_regs #(
//     parameter NUM_CH = 4,
//     parameter SAMPLE_RATE_HZ = 122880000
// ) (
//     input  logic                      s_axi_aclk,
//     input  logic                      s_axi_aresetn,

//     // AXI-Lite write address channel
//     input  logic [31:0]               s_axi_awaddr,
//     input  logic                      s_axi_awvalid,
//     output logic                      s_axi_awready,

//     // AXI-Lite write data channel
//     input  logic [31:0]               s_axi_wdata,
//     input  logic [3:0]                s_axi_wstrb,
//     input  logic                      s_axi_wvalid,
//     output logic                      s_axi_wready,

//     // AXI-Lite write response channel
//     output logic [1:0]                s_axi_bresp,
//     output logic                      s_axi_bvalid,
//     input  logic                      s_axi_bready,

//     // AXI-Lite read address channel
//     input  logic [31:0]               s_axi_araddr,
//     input  logic                      s_axi_arvalid,
//     output logic                      s_axi_arready,

//     // AXI-Lite read data channel
//     output logic [31:0]               s_axi_rdata,
//     output logic [1:0]                s_axi_rresp,
//     output logic                      s_axi_rvalid,
//     input  logic                      s_axi_rready,

//     // Register outputs (s_axi_aclk domain — parent does CDC to dac_clk)
//     output logic                      global_enable,
//     output logic [NUM_CH-1:0]         tx_mux_sel,
//     output logic [NUM_CH*32-1:0]      ch_freq,      // packed: [32*ch +: 32]
//     output logic [NUM_CH*16-1:0]      ch_scale,     // packed: [16*ch +: 16]
//     output logic [NUM_CH*16-1:0]      ch_phase,     // packed: [16*ch +: 16]
//     output logic [NUM_CH-1:0]         ch_enable,

//     // ADC control
//     output logic                      adc_capture_start,
//     output logic [31:0]               adc_sample_count,
//     input  logic                      adc_capture_busy,
//     input  logic                      adc_capture_done
// );

//     // =========================================================================
//     // Register storage
//     // =========================================================================
//     logic [31:0] reg_control;
//     logic [31:0] reg_ch_freq  [NUM_CH];
//     logic [31:0] reg_ch_scale [NUM_CH];
//     logic [31:0] reg_ch_phase [NUM_CH];
//     logic [31:0] reg_ch_ctrl  [NUM_CH];
//     logic [31:0] reg_adc_count;
//     logic        adc_start_pulse;   // 1-cycle pulse on write to ADC_CTRL[0]
//     logic        adc_done_sticky;   // latched until read

//     localparam [31:0] VERSION_VAL = 32'h0001_0000;

//     // =========================================================================
//     // AXI-Lite write channel (AW + W -> B)
//     // =========================================================================
//     typedef enum logic [1:0] { WR_IDLE, WR_DATA, WR_RESP } wr_state_t;
//     wr_state_t wr_state;
//     logic [31:0] wr_addr;

//     always_ff @(posedge s_axi_aclk) begin
//         if (!s_axi_aresetn) begin
//             wr_state         <= WR_IDLE;
//             s_axi_awready    <= 1'b0;
//             s_axi_wready     <= 1'b0;
//             s_axi_bvalid     <= 1'b0;
//             s_axi_bresp      <= 2'b00;
//             wr_addr          <= '0;
//             adc_start_pulse  <= 1'b0;
//             reg_control      <= '0;
//             reg_adc_count    <= 32'd1024;
//             for (int i = 0; i < NUM_CH; i++) begin
//                 reg_ch_freq[i]  <= '0;
//                 reg_ch_scale[i] <= '0;
//                 reg_ch_phase[i] <= '0;
//                 reg_ch_ctrl[i]  <= '0;
//             end
//         end else begin
//             adc_start_pulse <= 1'b0;  // default: deassert

//             case (wr_state)
//                 WR_IDLE: begin
//                     s_axi_awready <= 1'b1;
//                     s_axi_wready  <= 1'b0;
//                     s_axi_bvalid  <= 1'b0;
//                     if (s_axi_awvalid && s_axi_awready) begin
//                         wr_addr       <= s_axi_awaddr;
//                         s_axi_awready <= 1'b0;
//                         s_axi_wready  <= 1'b1;
//                         wr_state      <= WR_DATA;
//                     end
//                 end

//                 WR_DATA: begin
//                     s_axi_awready <= 1'b0;
//                     s_axi_wready  <= 1'b1;
//                     if (s_axi_wvalid && s_axi_wready) begin
//                         s_axi_wready <= 1'b0;
//                         // Write the register
//                         do_write(wr_addr, s_axi_wdata);
//                         s_axi_bvalid <= 1'b1;
//                         s_axi_bresp  <= 2'b00;  // OKAY
//                         wr_state     <= WR_RESP;
//                     end
//                 end

//                 WR_RESP: begin
//                     s_axi_wready <= 1'b0;
//                     if (s_axi_bready && s_axi_bvalid) begin
//                         s_axi_bvalid <= 1'b0;
//                         wr_state     <= WR_IDLE;
//                     end
//                 end
//             endcase
//         end
//     end

//     // Register write task
//     task do_write(input logic [31:0] addr, input logic [31:0] data);
//         logic [7:0] addr_byte;
//         int ch_idx;
//         int sub_idx;
//         addr_byte = addr[7:0];
//         case (addr_byte)
//             8'h04: reg_control <= data;
//             8'h80: begin
//                 // ADC_CTRL: [0]=capture_start (pulse), other bits reserved
//                 if (data[0]) adc_start_pulse <= 1'b1;
//             end
//             8'h88: reg_adc_count <= data;
//             default: begin
//                 // Channel registers: 0x10..0x4C
//                 // ch_idx = (addr - 0x10) / 0x10
//                 // sub_idx = ((addr - 0x10) % 0x10) / 4
//                 //   0=FREQ, 1=SCALE, 2=PHASE, 3=CTRL
//                 if (addr_byte >= 8'h10 && addr_byte <= 8'h4C) begin
//                     ch_idx  = (addr_byte - 8'h10) / 8'h10;
//                     sub_idx = ((addr_byte - 8'h10) % 8'h10) / 8'h04;
//                     if (ch_idx < NUM_CH) begin
//                         case (sub_idx)
//                             0: reg_ch_freq[ch_idx]  <= data;
//                             1: reg_ch_scale[ch_idx] <= data;
//                             2: reg_ch_phase[ch_idx] <= data;
//                             3: reg_ch_ctrl[ch_idx]  <= data;
//                         endcase
//                     end
//                 end
//             end
//         endcase
//     endtask

//     // =========================================================================
//     // AXI-Lite read channel (AR -> R)
//     // =========================================================================
//     typedef enum logic [1:0] { RD_IDLE, RD_DATA } rd_state_t;
//     rd_state_t rd_state;
//     logic [31:0] rd_addr;
//     logic [31:0] rd_data_reg;

//     always_ff @(posedge s_axi_aclk) begin
//         if (!s_axi_aresetn) begin
//             rd_state        <= RD_IDLE;
//             s_axi_arready   <= 1'b0;
//             s_axi_rvalid    <= 1'b0;
//             s_axi_rresp     <= 2'b00;
//             s_axi_rdata     <= '0;
//             adc_done_sticky <= 1'b0;
//         end else begin
//             // Latch done_sticky on capture_done
//             if (adc_capture_done) adc_done_sticky <= 1'b1;

//             case (rd_state)
//                 RD_IDLE: begin
//                     s_axi_arready <= 1'b1;
//                     s_axi_rvalid  <= 1'b0;
//                     if (s_axi_arvalid && s_axi_arready) begin
//                         rd_addr        <= s_axi_araddr;
//                         s_axi_arready  <= 1'b0;
//                         rd_data_reg    <= do_read(s_axi_araddr);
//                         // Clear done_sticky on ADC_STATUS read
//                         if (s_axi_araddr[7:0] == 8'h84) begin
//                             adc_done_sticky <= 1'b0;
//                         end
//                         rd_state       <= RD_DATA;
//                     end
//                 end

//                 RD_DATA: begin
//                     s_axi_rvalid <= 1'b1;
//                     s_axi_rdata  <= rd_data_reg;
//                     s_axi_rresp  <= 2'b00;
//                     if (s_axi_rready && s_axi_rvalid) begin
//                         s_axi_rvalid <= 1'b0;
//                         rd_state     <= RD_IDLE;
//                     end
//                 end
//             endcase
//         end
//     end

//     // Register read function
//     function logic [31:0] do_read(input logic [31:0] addr);
//         logic [7:0] addr_byte;
//         int ch_idx;
//         int sub_idx;
//         logic [31:0] status_val;
//         addr_byte = addr[7:0];
//         case (addr_byte)
//             8'h00: do_read = VERSION_VAL;
//             8'h04: do_read = reg_control;
//             8'h08: begin
//                 status_val = '0;
//                 status_val[3:0] = ch_enable;  // dds_active
//                 status_val[8]   = adc_capture_busy;
//                 status_val[9]   = adc_done_sticky;
//                 do_read = status_val;
//             end
//             8'h0C: do_read = SAMPLE_RATE_HZ;
//             8'h80: do_read = {31'b0, adc_start_pulse};
//             8'h84: do_read = {30'b0, adc_done_sticky, adc_capture_busy};
//             8'h88: do_read = reg_adc_count;
//             default: begin
//                 if (addr_byte >= 8'h10 && addr_byte <= 8'h4C) begin
//                     ch_idx  = (addr_byte - 8'h10) / 8'h10;
//                     sub_idx = ((addr_byte - 8'h10) % 8'h10) / 8'h04;
//                     if (ch_idx < NUM_CH) begin
//                         case (sub_idx)
//                             0: do_read = reg_ch_freq[ch_idx];
//                             1: do_read = reg_ch_scale[ch_idx];
//                             2: do_read = reg_ch_phase[ch_idx];
//                             3: do_read = reg_ch_ctrl[ch_idx];
//                         endcase
//                     end else begin
//                         do_read = '0;
//                     end
//                 end else begin
//                     do_read = '0;
//                 end
//             end
//         endcase
//     endfunction

//     // =========================================================================
//     // Output assignments (pack into bus)
//     // =========================================================================
//     assign global_enable = reg_control[0];
//     assign tx_mux_sel    = reg_control[7:4];

//     genvar i;
//     generate
//         for (i = 0; i < NUM_CH; i++) begin : gen_pack
//             assign ch_freq [32*i +: 32] = reg_ch_freq[i];
//             assign ch_scale[16*i +: 16] = reg_ch_scale[i][15:0];
//             assign ch_phase[16*i +: 16] = reg_ch_phase[i][15:0];
//             assign ch_enable[i]         = reg_ch_ctrl[i][0];
//         end
//     endgenerate

//     assign adc_capture_start  = adc_start_pulse;
//     assign adc_sample_count   = reg_adc_count;

// endmodule


`timescale 1ns/100ps

module axi_lite_regs #(
    parameter NUM_CH = 4,
    parameter SAMPLE_RATE_HZ = 122880000
) (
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

    output logic                      global_enable,
    output logic [NUM_CH-1:0]         tx_mux_sel,
    output logic [NUM_CH*32-1:0]      ch_freq,
    output logic [NUM_CH*16-1:0]      ch_scale,
    output logic [NUM_CH*16-1:0]      ch_phase,
    output logic [NUM_CH-1:0]         ch_enable,

    output logic                      adc_capture_start,
    output logic [31:0]               adc_sample_count,
    input  logic                      adc_capture_busy,
    input  logic                      adc_capture_done
);

    logic [31:0] reg_control;
    logic [31:0] reg_ch_freq  [NUM_CH];
    logic [31:0] reg_ch_scale [NUM_CH];
    logic [31:0] reg_ch_phase [NUM_CH];
    logic [31:0] reg_ch_ctrl  [NUM_CH];
    logic [31:0] reg_adc_count;
    logic        adc_start_pulse;
    logic        adc_done_sticky;

    localparam [31:0] VERSION_VAL = 32'h0001_0000;

    // --- Write channel ---
    typedef enum logic [1:0] { WR_IDLE, WR_DATA, WR_RESP } wr_state_t;
    wr_state_t wr_state;
    logic [31:0] wr_addr;

    always_ff @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            wr_state        <= WR_IDLE;
            s_axi_awready   <= 1'b0;
            s_axi_wready    <= 1'b0;
            s_axi_bvalid    <= 1'b0;
            s_axi_bresp     <= 2'b00;
            wr_addr         <= '0;
            adc_start_pulse <= 1'b0;
            reg_control     <= '0;
            reg_adc_count   <= 32'd1024;
            for (int i = 0; i < NUM_CH; i++) begin
                reg_ch_freq[i]  <= '0;
                reg_ch_scale[i] <= '0;
                reg_ch_phase[i] <= '0;
                reg_ch_ctrl[i]  <= '0;
            end
        end else begin
            adc_start_pulse <= 1'b0;

            case (wr_state)
                WR_IDLE: begin
                    s_axi_awready <= 1'b1;
                    s_axi_wready  <= 1'b0;
                    s_axi_bvalid  <= 1'b0;
                    if (s_axi_awvalid && s_axi_awready) begin
                        wr_addr       <= s_axi_awaddr;
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b1;
                        wr_state      <= WR_DATA;
                    end
                end

                WR_DATA: begin
                    s_axi_awready <= 1'b0;
                    s_axi_wready  <= 1'b1;
                    if (s_axi_wvalid && s_axi_wready) begin
                        s_axi_wready <= 1'b0;
                        do_write(wr_addr, s_axi_wdata);
                        s_axi_bvalid <= 1'b1;
                        s_axi_bresp  <= 2'b00;
                        wr_state     <= WR_RESP;
                    end
                end

                WR_RESP: begin
                    s_axi_wready <= 1'b0;
                    if (s_axi_bready && s_axi_bvalid) begin
                        s_axi_bvalid <= 1'b0;
                        wr_state     <= WR_IDLE;
                    end
                end
            endcase
        end
    end

    task do_write(input logic [31:0] addr, input logic [31:0] data);
        logic [7:0] addr_byte;
        int ch_idx;
        int sub_idx;
        addr_byte = addr[7:0];
        case (addr_byte)
            8'h04: reg_control <= data;
            8'h80: if (data[0]) adc_start_pulse <= 1'b1;
            8'h88: reg_adc_count <= data;
            default: begin
                if (addr_byte >= 8'h10 && addr_byte <= 8'h4C) begin
                    ch_idx  = (addr_byte - 8'h10) / 8'h10;
                    sub_idx = ((addr_byte - 8'h10) % 8'h10) / 8'h04;
                    if (ch_idx < NUM_CH) begin
                        case (sub_idx)
                            0: reg_ch_freq[ch_idx]  <= data;
                            1: reg_ch_scale[ch_idx] <= data;
                            2: reg_ch_phase[ch_idx] <= data;
                            3: reg_ch_ctrl[ch_idx]  <= data;
                        endcase
                    end
                end
            end
        endcase
    endtask

    // --- Read channel ---
    typedef enum logic [1:0] { RD_IDLE, RD_DATA } rd_state_t;
    rd_state_t rd_state;
    logic [31:0] rd_addr;
    logic [31:0] rd_data_reg;

    always_ff @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            rd_state        <= RD_IDLE;
            s_axi_arready   <= 1'b0;
            s_axi_rvalid    <= 1'b0;
            s_axi_rresp     <= 2'b00;
            s_axi_rdata     <= '0;
            adc_done_sticky <= 1'b0;
        end else begin
            if (adc_capture_done) adc_done_sticky <= 1'b1;

            case (rd_state)
                RD_IDLE: begin
                    s_axi_arready <= 1'b1;
                    s_axi_rvalid  <= 1'b0;
                    if (s_axi_arvalid && s_axi_arready) begin
                        rd_addr       <= s_axi_araddr;
                        s_axi_arready <= 1'b0;
                        rd_data_reg   <= do_read(s_axi_araddr);
                        rd_state      <= RD_DATA;
                    end
                end
                RD_DATA: begin
                    s_axi_rvalid <= 1'b1;
                    s_axi_rdata  <= rd_data_reg;
                    s_axi_rresp  <= 2'b00;
                    if (s_axi_rready && s_axi_rvalid) begin
                        s_axi_rvalid <= 1'b0;
                        if (rd_addr[7:0] == 8'h84) adc_done_sticky <= 1'b0;
                        rd_state <= RD_IDLE;
                    end
                end
            endcase
        end
    end

    function logic [31:0] do_read(input logic [31:0] addr);
        logic [7:0] addr_byte;
        int ch_idx, sub_idx;
        logic [31:0] status_val;
        addr_byte = addr[7:0];
        case (addr_byte)
            8'h00: do_read = VERSION_VAL;
            8'h04: do_read = reg_control;
            8'h08: begin
                status_val = '0;
                status_val[3:0] = ch_enable;
                status_val[8]   = adc_capture_busy;
                status_val[9]   = adc_done_sticky;
                do_read = status_val;
            end
            8'h0C: do_read = SAMPLE_RATE_HZ;
            8'h80: do_read = {31'b0, adc_start_pulse};
            8'h84: do_read = {30'b0, adc_done_sticky, adc_capture_busy};
            8'h88: do_read = reg_adc_count;
            default: begin
                if (addr_byte >= 8'h10 && addr_byte <= 8'h4C) begin
                    ch_idx  = (addr_byte - 8'h10) / 8'h10;
                    sub_idx = ((addr_byte - 8'h10) % 8'h10) / 8'h04;
                    if (ch_idx < NUM_CH) begin
                        case (sub_idx)
                            0: do_read = reg_ch_freq[ch_idx];
                            1: do_read = reg_ch_scale[ch_idx];
                            2: do_read = reg_ch_phase[ch_idx];
                            3: do_read = reg_ch_ctrl[ch_idx];
                        endcase
                    end else do_read = '0;
                end else do_read = '0;
            end
        endcase
    endfunction

    assign global_enable = reg_control[0];
    assign tx_mux_sel    = reg_control[7:4];

    genvar gi;
    generate
        for (gi = 0; gi < NUM_CH; gi++) begin : gen_pack
            assign ch_freq [32*gi +: 32] = reg_ch_freq[gi];
            assign ch_scale[16*gi +: 16] = reg_ch_scale[gi][15:0];
            assign ch_phase[16*gi +: 16] = reg_ch_phase[gi][15:0];
            assign ch_enable[gi]         = reg_ch_ctrl[gi][0];
        end
    endgenerate

    assign adc_capture_start = adc_start_pulse;
    assign adc_sample_count  = reg_adc_count;

endmodule
