//============================================================================
//  Beam counters, sync and blanking of the Donkey Kong video board
//
//  61.44 MHz / 10 = 6.144 MHz dots, 384 dots x 264 lines: 16.000 kHz, 60.61 Hz.
//  The picture is lines 16 to 239. Each line is drawn into a line memory while
//  its number counts and shown while the next one counts.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383
	output reg [8:0] v = 9'd240,// 0-263
	output           line_start,// the next clock is dot 0 of a line

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd308, HL = 9'd29;
localparam [8:0] VS = 9'd252, VL = 9'd4;

// a new position counts from the next frame, so that no pulse is ever cut
reg [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && !h && v == 9'd16) begin ha <= h_adj; va <= v_adj; end

// moving the sync later moves the picture earlier on the screen
wire [8:0] hs_start = HS - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS - {{5{va[3]}}, va};
wire       vs_now   = v >= vs_first && v < vs_first + VL;   // 245 to 263, never past the last line

assign line_start = ce_pix && h == 9'd383;

always @(posedge clk) if (ce_pix) begin
	h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
	if (h == 9'd383) v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	hblank <= h[8];
	if (h == 9'd0) vblank <= v < 9'd17 || v >= 9'd241;
	hsync <= h >= hs_start && h < hs_start + HL;
	if (h == hs_start) vsync <= vs_now;
end

endmodule
