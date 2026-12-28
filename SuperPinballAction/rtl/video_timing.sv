//============================================================================
//  Super Pinball Action picture timing
//
//  The game loads the board's counters itself (90080-900F0, two's complement):
//  512 dots of 720 per line, 224 lines of 262. Across: 68 dots, a sync of 70
//  and 70 more. Down: 13 lines, a sync of 10 and 15 more. At 11.328 MHz this is
//  15.733 kHz and 60.05 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 4 dot steps
	input      [3:0] v_adj,    // signed, 1 line steps

	output reg [9:0] h = 0,    // picture is 0-511
	output reg [8:0] v = 9'd240,
	output           line_end,

	output           hblank,
	output           vblank,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [9:0] HT = 10'd720, HS_LEN = 10'd70, HS_START = 10'd580;
localparam [8:0] VT = 9'd262,  VS_LEN = 9'd10,  VS_START = 9'd253;

assign line_end = ce_pix && (h == HT - 10'd1);
assign hblank = (h >= 10'd512);
assign vblank = (v < 9'd16) || (v >= 9'd240);

// Moving the sync later moves the picture earlier on the screen. A new setting
// is taken in the middle of the picture, so no sync pulse is cut or lost.
reg  [3:0] ha = 0, va = 0;
wire [9:0] hs_start = HS_START - {{4{ha[3]}}, ha, 2'b00};
wire [8:0] vs_first = VS_START - {{5{va[3]}}, va};
wire [8:0] vs_line  = (v < 9'd16) ? v + VT - vs_first : v - vs_first;  // lines since the start of the pulse
wire       vs_on    = (vs_line < VS_LEN);

always @(posedge clk) if (ce_pix) begin
	if (line_end) begin
		h <= 0;
		if (v == 9'd128) {ha, va} <= {h_adj, v_adj};
		v <= (v == VT - 9'd1) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= vs_on;
end

endmodule
