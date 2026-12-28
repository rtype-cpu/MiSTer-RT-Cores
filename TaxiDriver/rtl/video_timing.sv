//============================================================================
//  Graphic Techno Taxi Driver, video timing
//
//  Dot clock 5 MHz (10 MHz crystal / 2), 320 dots per line and 264 lines:
//  15.625 kHz and 59.19 Hz. The dot clock follows from the crystal and the
//  width of the picture, the counts are an assumption: no board was measured.
//  The picture is 256 x 208 on a monitor turned on its side, lines 8 to 215.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            mame_rate, // simulation: exactly 60 Hz as in MAME, 83333.33 dots

	input      [3:0] h_adj,     // signed, moves the picture, 1 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps
	input            h_mid,     // 1: h_adj doesn't count, see short_picture.sv
	input            take,      // take the position now too

	output reg [8:0] h = 0,     // 0-319, picture is 0-255
	output reg [8:0] v = 0,     // 0-263, picture is 8-215

	output           hblank,
	output           vblank,
	output           vbl_start, // the last clock before line 216
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd256;
localparam [8:0] H_TOTAL   = 9'd320;
localparam [8:0] V_FIRST   = 9'd8;
localparam [8:0] V_END     = 9'd216;
localparam [8:0] V_TOTAL   = 9'd264;

// The place of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd266;
localparam [8:0] HS_LEN    = 9'd24;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd3;

assign hblank = h >= H_VISIBLE;
assign vblank = (v < V_FIRST) || (v >= V_END);

// A new position counts from the end of the picture on, where no sync pulse can be
// near. Taken at once it could cut a pulse, double it or leave it out.
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (vbl_start | take) {h_pos, v_pos} <= {h_mid ? 4'd0 : h_adj, v_adj};

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{5{h_pos[3]}}, h_pos};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

// 260 lines and 133, 133, 134 dots
reg  [1:0] third = 0;
wire       short_end = mame_rate && (v == 9'd260) && (h == ((third == 2'd2) ? 9'd133 : 9'd132));
wire       h_end = (h == H_TOTAL - 1'd1);
assign     vbl_start = ce_pix && h_end && (v == V_END - 1'd1);

always @(posedge clk) if (ce_pix) begin
	h <= h + 1'd1;
	if (h_end | short_end) begin
		h <= 0;
		v <= (short_end || v == V_TOTAL - 1'd1) ? 9'd0 : v + 1'd1;
	end
	if (short_end) third <= (third == 2'd2) ? 2'd0 : third + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
