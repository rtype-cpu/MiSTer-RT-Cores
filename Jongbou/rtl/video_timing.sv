//============================================================================
//  Jongbou picture timing: 384 dots of 6 MHz a line, 264 lines, so 15.625 kHz
//  and 59.19 Hz. 256 x 224 are shown. This is what MAME uses for the whole
//  Alpha Denshi 68000 family; nobody has measured this board.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [8:0] h = 0,    // picture is 0-255
	output reg [8:0] v = 9'd239,   // picture is 16-239
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HT = 9'd384, HS_LEN = 9'd28, HS_START = 9'd302;
localparam [8:0] VT = 9'd264, VS_LEN = 9'd4,  VS_START = 9'd254;

assign line_end = ce_pix && (h == HT - 9'd1);
assign hblank = h[8];
assign vblank = (v < 9'd16) || (v >= 9'd240);

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
wire [8:0] vs_first = VS_START - {{5{v_adj[3]}}, v_adj};
wire [8:0] vs_line  = (v < 9'd16) ? v + VT - vs_first : v - vs_first;  // lines since the start of the pulse
wire       vs_on    = (vs_line < VS_LEN);

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		v <= (v == VT - 9'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vs_on;
end

endmodule
