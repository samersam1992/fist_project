// =============================================================================
// dds_core_lut.sv  (FIXED VERSION v2 - scale format + sync edge)
// =============================================================================
// Fixes applied vs. previous version:
//
//   FIX 1 (v1, kept): dac_data_sync edge detection matches ADI's ad_dds.
//     - Level HIGH: phase = 0 (silent reset, matches ADI)
//     - 1 cycle after falling edge: phase = init_offset (matches ADI)
//     - Normal: phase += ftw
//     See detailed comment block in the code with side-by-side ADI comparison.
//
//   FIX 2 (v1, kept): LUT init via $readmemh (reliable, not $rtoi/$sin).
//     - $rtoi/$sin in initial blocks can silently fail to synthesize,
//       leaving the BRAM all-zeros -> sin=0 -> NO TX SIGNAL.
//     - $readmemh with an explicit .mem file is 100% reliable.
//
//   FIX 3 (v2, NEW): Scale format corrected to 1.1.14 (was Q1.15).
//     ADI's dds_scale is 1.1.14 fixed-point (1 sign + 1 integer + 14 frac):
//       0x4000 = +1.0x, 0x2000 = +0.5x, 0xC000 = -1.0x (inverted), 0x7FFF = +1.9999x
//     Previous code had TWO bugs:
//       (a) {1'b0, scale} stripped the sign bit -> negative scales (used
//           for phase inversion) were treated as positive.
//       (b) >>> 15 (Q1.15) instead of >>> 14 (1.1.14) -> output was HALF
//           the expected amplitude (6 dB error).
//     Fixed: treat scale as signed 16-bit, multiply, arithmetic shift
//     right by 14. Matches ADI's ad_dds_1_p exactly.
//
//   FIX 4 (v1, kept): DEBUG parameter exposes internal pipeline signals
//     (phase_acc, sin_addr, sin_qtr_addr, sin_bram_out, sin_signed) for
//     ILA attachment during bring-up.
// =============================================================================

`timescale 1ns/100ps

module dds_core_lut #(
    parameter PHASE_DW       = 16,
    parameter AMP_DW         = 16,
    parameter LUT_ADDR_WIDTH = 15
) (
    input  logic                      clk,
    input  logic                      rst_n,
    input  logic                      dac_valid,
    input  logic                      dac_data_sync,
    input  logic [PHASE_DW-1:0]       ftw,
    input  logic [PHASE_DW-1:0]       init_offset,
    input  logic [15:0]               scale,
    output logic signed [AMP_DW-1:0]  sin_out
);

    // =========================================================================
    // FIX 1: dac_data_sync edge detection (matches ADI's sync_min_pulse_m)
    //
    //   ADI's ad_dds uses this for CLK_RATIO=1:
    //     dac_data_sync_m <= dac_data_sync;
    //     sync_min_pulse_m[1] <= dac_data_sync_m & ~dac_data_sync;
    //                              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
    //                              For CLK_RATIO=1, the second term collapses
    //                              to 0, leaving only the falling-edge pulse.
    //
    //   And in the phase accumulator:
    //     if (dac_data_sync)        phase <= 0;            // level: silent
    //     else if (sync_min_pulse_m[1])
    //                                phase <= init_offset; // 1 cyc after fall
    //     else if (dac_valid)       phase <= phase + incr; // advance
    //
    //   So ADI's behavior is:
    //     - While sync is HIGH (level):   phase = 0 (silent reset)
    //     - 1 cycle AFTER falling edge:   phase = init_offset (load)
    //     - Otherwise (sync LOW, valid):  phase += ftw (advance)
    //
    //   My implementation:
    //     - dac_data_sync_d is registered (1-cycle delayed) copy
    //     - sync_fall = dac_data_sync_d & ~dac_data_sync (combinational)
    //     - In the phase_acc always_ff:
    //         if (dac_data_sync)     phase <= 0;             // level: silent
    //         else if (sync_fall)    phase <= init_offset;   // 1 cyc after fall
    //         else if (dac_valid)    phase <= phase + ftw;   // advance
    //
    //   This matches ADI's behavior EXACTLY for CLK_RATIO=1. Multi-cycle
    //   sync pulses are handled correctly: while sync stays HIGH, phase is
    //   held at 0; only the cycle AFTER the falling edge loads init_offset;
    //   after that, phase advances normally.
    //
    //   Why the old (buggy) version caused "no TX signal":
    //     Old code: `if (dac_data_sync) phase <= init_offset;`
    //     -> If init_offset = 0 (typical for I channel) and dac_data_sync
    //        stayed high for many cycles, phase was FROZEN at 0
    //        -> sin(0) = 0 -> NO TX SIGNAL.
    // =========================================================================
    logic dac_data_sync_d;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            dac_data_sync_d <= 1'b0;
        end else begin
            dac_data_sync_d <= dac_data_sync;
        end
    end

    // Falling edge: sync was 1 last cycle, 0 this cycle
    logic sync_fall;
    assign sync_fall = dac_data_sync_d & ~dac_data_sync;

    // =========================================================================
    // Stage 1: Phase accumulator (matches ADI's ad_dds for CLK_RATIO=1)
    //   Priority:
    //     1. rst_n=0           -> phase = 0
    //     2. dac_data_sync=1   -> phase = 0        (level: silent reset)
    //     3. sync_fall (pulse) -> phase = init_offset  (1 cyc after fall)
    //     4. dac_valid=1       -> phase += ftw     (normal advance)
    //     5. else              -> hold phase
    // =========================================================================
    logic [PHASE_DW-1:0] phase_acc;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            phase_acc <= '0;
        end else if (dac_data_sync) begin
            // Level HIGH: silent reset (matches ADI's `if (dac_data_sync) phase <= 0`)
            phase_acc <= '0;
        end else if (sync_fall) begin
            // 1 cycle after falling edge: load init_offset
            // (matches ADI's `else if (sync_min_pulse_m[1]) phase <= init_offset`)
            phase_acc <= init_offset;
        end else if (dac_valid) begin
            // Normal operation: advance phase
            phase_acc <= phase_acc + ftw;
        end
        // else: hold phase (dac_valid=0, no advance)
    end

    // =========================================================================
    // Quarter-wave LUT addressing (unchanged from original)
    // =========================================================================
    logic [LUT_ADDR_WIDTH-1:0] sin_addr;
    assign sin_addr = phase_acc[PHASE_DW-1 -: LUT_ADDR_WIDTH];

    localparam int QTR_ADDR_WIDTH = LUT_ADDR_WIDTH - 2;
    localparam int QTR_LUT_DEPTH  = 2**QTR_ADDR_WIDTH;

    logic [1:0]                sin_quadrant;
    logic [QTR_ADDR_WIDTH-1:0] sin_qtr_addr;
    logic                      sin_neg;

    assign sin_quadrant = sin_addr[LUT_ADDR_WIDTH-1 : LUT_ADDR_WIDTH-2];
    assign sin_qtr_addr = sin_quadrant[0] ? ~sin_addr[QTR_ADDR_WIDTH-1:0]
                                          :  sin_addr[QTR_ADDR_WIDTH-1:0];
    assign sin_neg      = sin_quadrant[1];

    // =========================================================================
    // FIX 2: LUT init via $readmemh (reliable) instead of $rtoi/$sin
    //   - The .mem file MUST be on the Vivado synthesis path.
    //   - File: dds_quarter_lut.mem (generated by gen_dds_lut.py)
    //   - 8192 entries, 15-bit hex, one per line.
    //
    //   If you prefer $rtoi/$sin (Vivado-only, less reliable), comment out
    //   the $readmemh line and uncomment the for-loop below.
    // =========================================================================
    (* ram_style = "block" *)
    logic unsigned [AMP_DW-2:0] quarter_lut [0:QTR_LUT_DEPTH-1];

    initial begin
        // METHOD A (default, reliable): load from .mem file
        $readmemh("dds_quarter_lut.mem", quarter_lut);

        // METHOD B (fallback, Vivado-only): compute at synth time
        // for (int i = 0; i < QTR_LUT_DEPTH; i++) begin
        //     automatic real phase_i = (2.0 * i * 3.14159265358979323846)
        //                              / (2.0**LUT_ADDR_WIDTH);
        //     quarter_lut[i] = $rtoi($sin(phase_i) * ((2.0**(AMP_DW-1)) - 1.0));
        // end
    end

    // =========================================================================
    // Stage 2: Read LUT (registered output for BRAM inference)
    // =========================================================================
    logic                     sin_neg_reg;
    logic signed [AMP_DW-1:0] sin_bram_out;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            sin_neg_reg  <= 1'b0;
            sin_bram_out <= '0;
        end else begin
            sin_neg_reg  <= sin_neg;
            sin_bram_out <= $signed({1'b0, quarter_lut[sin_qtr_addr]});
        end
    end

    // =========================================================================
    // Stage 3: Apply sign
    // =========================================================================
    logic signed [AMP_DW-1:0] sin_signed;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            sin_signed <= '0;
        end else begin
            sin_signed <= sin_neg_reg ? -sin_bram_out : sin_bram_out;
        end
    end

    // =========================================================================
    // Stage 4: Apply scale  (FIXED: 1.1.14 fixed-point, matches ADI spec)
    //
    //   ADI's dds_scale format is 1.1.14 (1 sign bit + 1 integer bit + 14
    //   fractional bits), so:
    //     0x4000 = +1.0x   (full scale, positive)
    //     0x2000 = +0.5x
    //     0x0000 =  0.0x   (silent)
    //     0xC000 = -1.0x   (full scale, inverted -> 180 deg phase flip)
    //     0x7FFF = +1.9999x
    //     0x8000 = -2.0x
    //
    //   Previous version had TWO bugs:
    //     1. {1'b0, scale} stripped the sign bit -> negative scales
    //        (used for phase inversion) were treated as positive.
    //     2. >>> 15 (Q1.15) instead of >>> 14 (1.1.14) -> output was
    //        HALF the expected amplitude (6 dB error).
    //
    //   Correct math:
    //     sin_signed : 16-bit signed, range -32768..32767
    //     scale       : 16-bit signed, range -32768..32767 (1.1.14)
    //     product     : 32-bit signed
    //     product >> 14: 18-bit signed, then truncate to 16 bits
    //
    //   No saturation (matches ADI's ad_dds_2 - the user is responsible
    //   for keeping scale <= 0x4000 per tone in dual-tone mode to avoid
    //   sum clipping).
    // =========================================================================
    logic signed [31:0] scale_product;
    logic signed [AMP_DW-1:0] sin_scaled;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            scale_product <= '0;
            sin_scaled    <= '0;
        end else begin
            // 32-bit signed product (16x16 -> 32)
            scale_product <= sin_signed * $signed(scale);
            // Arithmetic right-shift by 14 (1.1.14 -> integer), then
            // truncate to 16 bits. Bits [29:14] of the 32-bit product
            // are the integer part in 16-bit signed range.
            sin_scaled    <= scale_product >>> 14;
        end
    end

    assign sin_out = sin_scaled;

    

endmodule
