//============================================================================
//  Taiyo boards, video timing
//
//  Pixel clock is an eighth of clk, 384 pixels per line, 264 lines. The
//  picture is 288 x 224 on a monitor turned on its side.
//    Chinese Hero  6.144 MHz  16.0 kHz    60.6 Hz
//    Dynamic Ski   6.0 MHz    15.625 kHz  59.2 Hz
//  Only the crystal of Chinese Hero is known. The counts are the usual ones
//  for this crystal and picture size, they are not taken from the board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-287
	output reg [8:0] v = 0,    // 0-263, picture is 0-223

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd288;
localparam [8:0] H_TOTAL   = 9'd384;
localparam [8:0] V_VISIBLE = 9'd224;
localparam [8:0] V_TOTAL   = 9'd264;

// The position of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd316;
localparam [8:0] HS_LEN    = 9'd30;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd4;

assign hblank = h >= H_VISIBLE;
assign vblank = v >= V_VISIBLE;

// moving the sync later moves the picture earlier on the screen; a new position
// is taken at the start of a picture, so that no sync pulse is cut
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 0) begin h_pos <= h_adj; v_pos <= v_adj; end
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

`ifdef VERILATOR
reg        mame_rate = 0, mame_ski = 0;
reg [10:0] extra = 0;
wire       wait_dot = mame_rate & (v == 9'd249) & (h == H_TOTAL - 1'd1) & (extra != (mame_ski ? 11'd160 : 11'd1024));
always @(posedge clk) if (ce_pix) extra <= wait_dot ? extra + 1'd1 : 11'd0;
`else
wire       mame_rate = 0, mame_ski = 0, wait_dot = 0;
`endif
always @(posedge clk) if (ce_pix && !wait_dot) begin
	if (h == H_TOTAL - 1'd1) begin
		h <= 0;
		v <= (v == V_TOTAL - 1'd1) ? 9'd0 : v + ((mame_rate && mame_ski && v == 9'd249) ? 9'd5 : 9'd1);
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
