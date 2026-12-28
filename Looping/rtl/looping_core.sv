// SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
//  Looping / Sky Bumper board set
//============================================================================

module looping_core
#(parameter MAME_MODE = 0)            // 1 = no wait states, MAME's sprite rules
(
    input  logic        clk,          // 49.152 MHz
    input  logic        reset,
    input  logic        pause,

    input  logic        rom_we,       // download image, see the MRA files
    input  logic [16:0] rom_a,
    input  logic  [7:0] rom_d,

    input  logic  [7:0] p1, p2, dsw,
    input  logic        flip,         // turn the picture by 180 degrees
    input  logic  [3:0] h_adj, v_adj, // sync position, signed

    output logic        ce_pix,
    output logic  [7:0] r, g, b,
    output logic        hs, vs, hb, vb,

    output logic signed [15:0] audio
);

logic  [7:0] ay_a, ay_b, ay_c, sen0;
logic signed [7:0] speech;
logic        speech_smp, ay_on, speech_on, balloon_on, synth_on;

//-------------------------------------------------------------------- clocks
// 49.152 MHz * 125/2048 = 3 MHz, * 125/3072 = 2 MHz, * 5/384 = 640 kHz
// The COP420 has an RC oscillator, 150k and 47 pF. The RC tables in its data
// sheet scale to about 28 us per instruction, +-20 %. The answers of the chip
// blink in step with its clock, and around 28 us the blinking beats with the
// questions of the program, so that "US, set 4" resets itself more often.
// 3 MHz * 11/48 / 16 gives 23.3 us, the middle of the quiet range.
logic  [2:0] pdiv;
logic [11:0] a3;
logic [12:0] a2;
logic  [9:0] as;
logic  [5:0] cdiv;
logic        ce_3m, ce_2m, ce_sp, ce_cop;
// Pause starts and ends at line 128. A picture is a whole number of clocks of
// each processor, so they go on in step with the picture and its interrupt.
logic        mid, halt;
always_ff @(posedge clk) begin
    if (mid)   halt <= pause;
    if (reset) halt <= 1'b0;
end
always_ff @(posedge clk) begin
    pdiv   <= pdiv + 3'd1;
    ce_pix <= pdiv == 3'd0;
    ce_3m  <= 1'b0;
    ce_2m  <= 1'b0;
    ce_sp  <= 1'b0;
    ce_cop <= 1'b0;
    if (!halt) begin
        a3 <= a3 + 12'd125;
        if (a3 >= 12'd2048 - 12'd125) begin
            a3 <= a3 + 12'd125 - 12'd2048;
            ce_3m  <= 1'b1;
            if (MAME_MODE) begin                 // 750 kHz
                cdiv   <= cdiv + 6'd1;
                ce_cop <= &cdiv[1:0];
            end
            else begin                           // 687.5 kHz
                cdiv   <= cdiv >= 6'd37 ? cdiv - 6'd37 : cdiv + 6'd11;
                ce_cop <= cdiv >= 6'd37;
            end
        end
        a2 <= a2 + 13'd125;
        if (a2 >= 13'd3072 - 13'd125) begin
            a2 <= a2 + 13'd125 - 13'd3072;
            ce_2m <= 1'b1;
        end
        as <= as + 10'd5;
        if (as >= 10'd384 - 10'd5) begin
            as <= as + 10'd5 - 10'd384;
            ce_sp <= 1'b1;
        end
    end
    if (reset && rom_we) begin a3 <= '0; a2 <= '0; as <= '0; cdiv <= '0; end
end

//----------------------------------------------------------------- downloads
// 00000 main 32K, 08000 sound 14K, 0B800 COP420 1K, 0C000 graphics 4K,
// 0D000 colour PROM
wire we_main = rom_we && rom_a[16:15] == 2'd0;
wire we_snd  = rom_we && rom_a[16:14] == 3'b010 && rom_a[13:11] != 3'b111;
wire we_cop  = rom_we && rom_a[16:10] == 7'b0101110;
wire we_gfx  = rom_we && rom_a[16:12] == 5'h0c;
wire we_prom = rom_we && rom_a[16:5] == 12'h680;

//-------------------------------------------------------------------- boards
logic [9:0] vram_a;
logic [7:0] vram_q, obj_q, latch;
logic [6:0] obj_a;
logic       cpu_blank, vbl_irq, flip_x_l, flip_y_l, snd_wr, wdog;
logic [7:0] rst_cnt;
logic       rst;
always_ff @(posedge clk) begin
    if (reset || wdog)     rst_cnt <= '1;
    else if (rst_cnt != 0) rst_cnt <= rst_cnt - 8'd1;
    rst <= rst_cnt != 0;
end

looping_main #(.NO_WAITS(MAME_MODE)) main
(
    .clk, .ce_3m, .ce_cop, .reset(rst),
    .rom_we(we_main), .cop_we(we_cop), .rom_a(rom_a[14:0]), .rom_d,
    .p1, .p2, .dsw,
    .vid_vram_a(vram_a), .vid_vram_q(vram_q), .vid_obj_a(obj_a), .vid_obj_q(obj_q),
    .cpu_blank, .vbl_irq(vbl_irq && !halt), .flip_x_l, .flip_y_l,
    .snd_latch(latch), .snd_wr, .wdog_reset(wdog)
);

// The latches are 1 for the normal picture: the counters of the board run
// backwards then, and the picture tube is mounted the other way round.
looping_video #(.MAME_MODE(MAME_MODE)) video
(
    .clk, .ce_pix, .reset(1'b0),
    .flip_x(~flip_x_l ^ flip), .flip_y(~flip_y_l ^ flip), .latch_y(flip_y_l),
    .h_adj, .v_adj,
    .vram_a, .vram_q, .obj_a, .obj_q,
    .rom_we(we_gfx), .prom_we(we_prom), .rom_a(rom_a[11:0]), .rom_d,
    .r, .g, .b, .hs, .vs, .hb, .vb, .cpu_blank, .vbl_irq, .mid
);

looping_sound #(.NO_WAITS(MAME_MODE)) sound
(
    .clk, .ce_2m, .ce_speech(ce_sp), .reset(rst),
    .rom_we(we_snd), .rom_a(rom_a[13:0]), .rom_d,
    .latch, .latch_wr(snd_wr),
    .ay_a, .ay_b, .ay_c, .speech, .speech_smp, .ay_on, .speech_on, .balloon_on, .synth_on, .sen0
);

looping_mix mix
(
    .clk, .ce_2m, .reset(rst),
    .ay_a, .ay_b, .ay_c, .speech, .ay_on, .speech_on, .balloon_on, .synth_on, .sen0,
    .out(audio)
);

endmodule
