//============================================================================
//  Tank Busters, video timing
//
//  Dot clock 7.159 MHz (14.31818 MHz crystal / 2), 456 dots per line and 262
//  lines: 15.70 kHz and 59.92 Hz. The crystal and the 320 x 240 picture are
//  known, the number of dots and lines outside the picture is not.
//  The picture is on a monitor turned on its side.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            mame_rate, // simulation: a bit shorter, exactly 60 Hz as in MAME

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-455, picture is 0-319
	output reg [8:0] v = 0,     // 0-261, picture is 0-239

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd320;
localparam [8:0] H_TOTAL   = 9'd456;
localparam [8:0] V_VISIBLE = 9'd240;
localparam [8:0] V_TOTAL   = 9'd262;

// The place of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd359;
localparam [8:0] HS_LEN    = 9'd34;
localparam [8:0] VS_START  = 9'd248;
localparam [8:0] VS_LEN    = 9'd3;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// moving the sync later moves the picture earlier on the screen. A new place
// counts from the next picture on, so that no pulse is cut or left out.
reg  [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 0) begin
	h_now <= h_adj;
	v_now <= v_adj;
end
wire [8:0] hs_start = HS_START - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_now[3]}}, v_now};

// 119,472 dots, MAME has 119,318.18: 154 less, and 153 in 2 pictures of 11
reg  [3:0] eleven = 0;
wire       skip = mame_rate && (v == 9'd250) && (h == 9'd100);

always @(posedge clk) if (ce_pix) begin
	if (skip) begin
		h      <= (eleven == 4'd4 || eleven == 4'd9) ? 9'd254 : 9'd255;
		eleven <= (eleven == 4'd10) ? 4'd0 : eleven + 1'd1;
	end
	else if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
