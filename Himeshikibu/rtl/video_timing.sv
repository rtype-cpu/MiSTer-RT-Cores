//============================================================================
//  Himeshikibu / Android, video timing
//
//  6 MHz dots (12 MHz crystal of the video board / 2), 384 dots per line, 264
//  lines: 15.625 kHz and 59.19 Hz. The picture is 256 x 192 on a monitor turned
//  on its side. Only the crystal and the picture size are known, the counts are
//  the usual ones for this crystal, see README.
//
//  The picture starts at 0, 0.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 0,    // 0-263, picture is 0-191

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] HS_START = 9'd294, HS_LEN = 9'd28;
localparam [8:0] VS_START = 9'd222, VS_LEN = 9'd3;

assign hblank = h[8];
assign vblank = v >= 9'd192;

// moving the sync later moves the picture earlier on the screen
// (taken over in the middle of the picture, so that no sync pulse is cut)
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && v == 9'd96 && h == 0) begin ha <= h_adj; va <= v_adj; end
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_start = VS_START - {{5{va[3]}}, va};
reg  [1:0] vs_cnt = 0;

always @(posedge clk) if (ce_pix) begin
	if (h == 9'd383) begin
		h <= 0;
		v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) begin
		if (v == vs_start) begin vsync <= 1; vs_cnt <= VS_LEN[1:0] - 1'd1; end
		else if (vs_cnt != 0) vs_cnt <= vs_cnt - 1'd1;
		else vsync <= 0;
	end
end

endmodule
