//============================================================================
//  Fighting Roller board, video timing
//
//  The board has one 24 MHz crystal. A quarter of it is taken as the dot
//  clock, with 384 dots per line and 264 lines: 15.625 kHz and 59.19 Hz.
//  The picture is 256 x 224 on a monitor turned on its side. The counts are
//  the usual ones for this crystal and picture, no measurement was found.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 0,    // 0-263, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd256;
localparam [8:0] H_TOTAL   = 9'd384;
localparam [8:0] V_VISIBLE = 9'd224;
localparam [8:0] V_TOTAL   = 9'd264;

// The position of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd298;
localparam [8:0] HS_LEN    = 9'd30;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd4;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// moving the sync later moves the picture earlier on the screen
// A new position is taken over once per picture, below the picture and after the
// lowest place of the sync, so that no sync pulse is cut short or lost.
localparam [8:0] V_TAKE = 9'd256;
reg [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == V_TAKE) begin h_pos <= h_adj; v_pos <= v_adj; end

wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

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
