//============================================================================
//  Submarine video timing
//
//  Pixel clock 6.144 MHz (18.432 MHz / 3), 384 pixels per line, 264 lines:
//  16.0 kHz, 60.6 Hz. The picture is 256 x 224 on a monitor turned on its side,
//  lines 16 to 239 of the line counter.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            mame,     // simulation only: 400 x 256, the frame length of MAME

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // 0-383, picture is 0-255
	output reg [8:0] v = 9'd240, // 0-263, picture is 16-239

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

wire [8:0] h_last = mame ? 9'd399 : 9'd383;
wire [8:0] v_last = mame ? 9'd255 : 9'd263;

// Where the sync pulses sit inside the blanking is not known from the board,
// so they are placed to centre the picture.
localparam [8:0] HS_START = 9'd305;
localparam [8:0] HS_LEN   = 9'd30;
localparam [8:0] VS_START = 9'd250;
localparam [8:0] VS_LEN   = 9'd4;

assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// A new position is taken over in the middle of the picture, far from both
// pulses, so that no pulse is cut or doubled.
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd128) begin ha <= h_adj; va <= v_adj; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_start = VS_START - {{5{va[3]}}, va};

always @(posedge clk) if (ce_pix) begin
	if (h == h_last) begin
		h <= 0;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
