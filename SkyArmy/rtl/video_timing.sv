//============================================================================
//  Sky Army video timing
//
//  Pixel clock 6.144 MHz (18.432 MHz / 3), 384 pixels per line, 264 lines:
//  16.0 kHz, 60.6 Hz. The picture is 256 x 240 on a monitor turned on its side,
//  lines 8 to 247 of the line counter.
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
	output reg [8:0] v = 9'd240, // 0-263, picture is 8-247
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd305;
localparam [8:0] HS_LEN   = 9'd30;
localparam [8:0] VS_START = 9'd254;
localparam [8:0] VS_LEN   = 9'd4;

assign line_end = ce_pix && (h == 9'd383);
assign hblank = h[8];
assign vblank = (v < 9'd8) || (v >= 9'd248);

// moving the sync later moves the picture earlier on the screen
// New values count from the middle of the picture on, so that no pulse is cut or lost.
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_end && v == 9'd120) {ha, va} <= {h_adj, v_adj};
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS_START - {{5{va[3]}}, va};
wire [8:0] vs_line  = v - vs_first;       // lines since the start of the pulse
wire       vs_on    = (vs_line < VS_LEN) || (vs_line >= 9'd248 && vs_line < 9'd248 + VS_LEN); // counted past line 263 (512 - 264)

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vs_on;
end

endmodule
