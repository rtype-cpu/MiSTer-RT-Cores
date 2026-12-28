//============================================================================
//  Quiz Punch: beam counters, sync and blanking
//
//  Measured on a board (MAME source): 15.2526 kHz and 59.3148 Hz, dots 8 MHz.
//  The nearest whole numbers are 525 dots x 257 lines: 15.2381 kHz, 59.292 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module quizpun_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,     // signed, 4 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps
	input            turn_in,
	input      [1:0] shorter,   // 0 off, 1 and 2: the picture comes one line later from a buffer, see shorter.sv
	output reg [1:0] mode = 0,  // taken over in line 241, where the picture is dark with and without it
	output reg       turn = 0,  // taken over at the end of the picture, as both positions are

	output reg [9:0] h = 0,     // 0-524. The memory of the picture is read at 0-383, shown 17 dots later
	output reg [8:0] v = 9'd240,// 0-256, picture is 16-239
	output           line_end,
	output           frame_end, // after the last dot of line 239

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [9:0] HT = 10'd525, HS = 10'd440, HL = 10'd38;
localparam [8:0] VT = 9'd257,  VS = 9'd248,  VL = 9'd3;

reg  [3:0] ha = 0, va = 0;
wire [9:0] hs_start = HS - {{4{ha[3]}}, ha, 2'b00};
wire [8:0] vs_start = VS - {{5{va[3]}}, va} + {8'd0, mode != 0};   // 241-257
wire [8:0] vs_line  = (v >= 9'd240) ? v - vs_start : v + VT - vs_start;

assign line_end  = ce_pix && h == HT - 1'd1;
assign frame_end = line_end && v == 9'd239;

always @(posedge clk) if (ce_pix) begin
	h <= line_end ? 10'd0 : h + 1'd1;
	if (line_end) v <= (v == VT - 1'd1) ? 9'd0 : v + 1'd1;
	hblank <= !(h >= 10'd16 && h < 10'd400);
	if (h == 0) vblank <= (v < 9'd16) || (v >= 9'd240);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_line < VL;
	if (frame_end) begin ha <= h_adj; va <= v_adj; turn <= turn_in; end
	if (h == 10'd2 && v == 9'd241) mode <= (shorter == 2'd3) ? 2'd2 : shorter;
end

endmodule
