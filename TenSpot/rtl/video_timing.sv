//============================================================================
//  Galaxian video timing
//
//  Pixel clock 6.144 MHz, 384 pixels per line, 264 lines: 16.0 kHz, 60.6 Hz.
//  The picture is 256 x 224 on a monitor turned on its side, lines 16 to 239.
//  Sync as on the drawing: 296 to 327, lines 256 to 263.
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
	output reg [8:0] v = 9'd240, // 0-263, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS_START = 9'd296;
localparam [8:0] HS_LEN   = 9'd32;
localparam [8:0] VS_START = 9'd256;
localparam [8:0] VS_LEN   = 9'd8;

wire line_end = ce_pix && (h == 9'd383);
assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// moving the sync later moves the picture earlier on the screen
// New values count from the middle of the picture on, so that no pulse is cut or lost.
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_end && v == 9'd120) {ha, va} <= {h_adj, v_adj};
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [9:0] vs_first = {1'b0, VS_START} - {{6{va[3]}}, va};
wire [9:0] vs_line  = ({1'b0, v} >= vs_first) ? {1'b0, v} - vs_first : {1'b0, v} + 10'd264 - vs_first; // lines since the start

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (vs_line < VS_LEN);
end

endmodule
