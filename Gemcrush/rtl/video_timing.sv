//============================================================================
//  Gemcrush video timing
//
//  The crystal is 14 MHz, a pixel lasts two clocks of it (7 MHz). Nobody has
//  measured the board. The Taito L boards have the same picture part and 424
//  pixels by 262 lines; with 14 MHz that would be 16.5 kHz and 63 Hz, too much
//  for a 15 kHz monitor. So a line has 446 pixels here: 15.695 kHz, 59.91 Hz.
//  MAME has 60 Hz. Lines 16 to 239 and pixels 0 to 319 are seen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input             clk,         // 56 MHz
	input             as_mame,     // simulation: 256 lines at 60 Hz

	input       [3:0] h_adj,       // signed, moves the picture, 2 pixel steps
	input       [3:0] v_adj,       // signed, 1 line steps

	output            ce_pix,
	output      [8:0] h,           // 0-445
	output reg  [8:0] v = 9'd240,  // 0-261
	output            line_end,
	output            line_early,  // 32 clocks before line_end

	output            hblank,
	output            vblank,
	output reg        hsync = 0,
	output reg        vsync = 0
);

localparam [8:0] HS_START = 9'd354;
localparam [8:0] HS_LEN   = 9'd33;
localparam [8:0] VS_START = 9'd251;
localparam [8:0] VS_LEN   = 9'd3;

// MAME: 56 MHz / 60 / 256 = 3645 5/6 clocks a line
reg [2:0] sixth = 0;
wire [11:0] c_last = ~as_mame ? 12'd3567 : (sixth == 3'd5) ? 12'd3644 : 12'd3645;
wire  [8:0] v_last = as_mame ? 9'd255 : 9'd261;

reg [11:0] c = 0;
assign h = c[11:3];
assign ce_pix = (c[2:0] == 3'd7);
assign line_end = (c == c_last);
assign line_early = (c == c_last - 12'd32);
assign hblank = (h >= 9'd320);
assign vblank = (v < 9'd16) || (v >= 9'd240);

// A new position is taken over in the middle of the picture, far from both
// sync pulses, so a change in the menu never cuts or doubles one.
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_end && v == 9'd100) begin ha <= h_adj; va <= v_adj; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS_START - {{5{va[3]}}, va};
wire [8:0] vs_line  = v - vs_first;
wire       vs_on    = (vs_line < VS_LEN) || (vs_line >= 9'd250 && vs_line < 9'd250 + VS_LEN); // counted past line 261 (512 - 262)

always @(posedge clk) begin
	if (line_end) begin
		c <= 0;
		sixth <= (sixth == 3'd5) ? 3'd0 : sixth + 1'd1;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else c <= c + 1'd1;

	if (ce_pix) begin
		hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
		if (h == hs_start) vsync <= vs_on;
	end
end

endmodule
