//============================================================================
//  Space Force, video timing
//
//  Dot clock 6.144 MHz (the crystal), 384 dots per line and 264 lines:
//  16.0 kHz and 60.6 Hz. The counts are those in MAME since October 2026, a
//  guess there too. The picture is 256 x 224.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 0,     // 0-263, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] H_VISIBLE = 9'd256;
localparam [8:0] H_TOTAL   = 9'd384;
localparam [8:0] V_VISIBLE = 9'd224;
localparam [8:0] V_TOTAL   = 9'd264;

// The place of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd300;
localparam [8:0] HS_LEN    = 9'd30;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd4;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// A new position counts from line 250 on: after every possible vertical pulse (the
// last one ends in line 248), outside the horizontal pulse and before the picture.
// So every pulse stays whole. Lines and pictures keep their length.
localparam [8:0] V_TAKE    = 9'd250;
reg [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == V_TAKE) begin h_now <= h_adj; v_now <= v_adj; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_now[3]}}, v_now};

always @(posedge clk) if (ce_pix) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
