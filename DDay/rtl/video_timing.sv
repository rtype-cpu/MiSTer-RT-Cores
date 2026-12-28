//============================================================================
//  D-Day, video timing
//
//  Dot clock 6 MHz (12 MHz crystal / 2), 384 dots per line, 264 lines:
//  15.625 kHz, 59.19 Hz. The picture is 256 x 224 on a monitor turned on its
//  side. Only the crystal is known. The dot clock and the counts are the
//  usual ones for this crystal and picture size, not taken from the board.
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
localparam [8:0] HS_START  = 9'd300;
localparam [8:0] HS_LEN    = 9'd30;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd4;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// Moving the sync later moves the picture earlier on the screen. A new position
// is taken over at the start of a picture, so that no sync pulse is ever cut.
reg [8:0] hs_start = HS_START;
reg [8:0] vs_start = VS_START;
always @(posedge clk) if (ce_pix && h == 0 && v == 0) begin
	hs_start <= HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
	vs_start <= VS_START - {{5{v_adj[3]}}, v_adj};
end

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
