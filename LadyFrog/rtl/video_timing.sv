//============================================================================
//  Lady Frog video timing
//
//  The board was measured at 15.68 kHz and 60 Hz. A line of 3060 clocks of
//  48 MHz and 262 lines give 15.686 kHz and 59.87 Hz, which is also what MAME
//  uses. The 18 MHz crystal of the video part gives 6 MHz pixels: 256 of them
//  fill a normal part of the line. (MAME has 8 MHz pixels, the picture would
//  cover only half of the line.) Lines 16 to 239 are seen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input             clk,         // 48 MHz

	input       [3:0] h_adj,       // signed, moves the picture, 2 pixel steps
	input       [3:0] v_adj,       // signed, 1 line steps

	output            ce_pix,
	output            ce_out,      // half a pixel later: the outputs change here and stand still around ce_pix
	output      [8:0] h,           // 0-382, picture is 0-255
	output reg  [8:0] v = 9'd240,  // 0-261, picture is 16-239
	output            line_end,
	output            line_early,  // 48 clocks before line_end

	output            hblank,
	output            vblank,
	output reg        hsync = 0,
	output reg        vsync = 0
);

localparam [8:0] HS_START = 9'd300;
localparam [8:0] HS_LEN   = 9'd28;
localparam [8:0] VS_START = 9'd252;
localparam [8:0] VS_LEN   = 9'd3;

reg [11:0] c = 0;
assign h = c[11:3];
assign ce_pix = (c[2:0] == 3'd7);
assign ce_out = (c[2:0] == 3'd3);
assign line_end = (c == 12'd3059);
assign line_early = (c == 12'd3011);
assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// A new position is taken over in the middle of the picture only, far from every
// sync pulse, so that none is ever cut or left out
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (line_end && v == 9'd128) begin h_pos <= h_adj; v_pos <= v_adj; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_first = VS_START - {{5{v_pos[3]}}, v_pos};
wire [8:0] vs_line  = v - vs_first;
wire       vs_on    = (vs_line < VS_LEN) || (vs_line >= 9'd250 && vs_line < 9'd250 + VS_LEN); // counted past line 261 (512 - 262)

always @(posedge clk) begin
	if (line_end) begin
		c <= 0;
		v <= (v == 9'd261) ? 9'd0 : v + 1'd1;
	end
	else c <= c + 1'd1;

	if (ce_pix) begin
		hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
		if (h == hs_start) vsync <= vs_on;
	end
end

endmodule
