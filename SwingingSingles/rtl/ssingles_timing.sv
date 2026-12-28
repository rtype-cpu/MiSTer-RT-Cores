//============================================================================
//  Swinging Singles: beam counters, sync and blanking
//
//  The program sets the 6845 to 53 characters of 8 dots and 256 lines. With the
//  7 MHz dot clock that is 16.51 kHz and 64.5 Hz, too fast for a 15 kHz monitor.
//  Here a line has 56 characters: 15.625 kHz and 61.04 Hz, same 256 lines.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ssingles_timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,   // simulation: 53 characters in a line, as on the board and in MAME

	input      [3:0] h_adj,     // signed, 4 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-447, picture is 0-287
	output reg [7:0] v = 8'd224,// 0-255, picture is 0-223
	output           line_start,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd346, HL = 9'd32;                  // 4.57 us, 4 characters as the program sets it
localparam [7:0] VS = 8'd236, VL = 8'd4;

// a new position is taken in the middle of the picture, where no sync can be
reg [3:0] ha = 0, va = 0;

wire [8:0] hs_start = HS - {{3{ha[3]}}, ha, 2'b00};
wire [7:0] vs_first = VS - {{4{va[3]}}, va};
wire       vs_now   = v >= vs_first && v < vs_first + VL;

wire [8:0] last = as_mame ? 9'd423 : 9'd447;
assign line_start = ce_pix && h == last;

// One dot after the counter, together with the picture
always @(posedge clk) if (ce_pix) begin
	h <= (h == last) ? 9'd0 : h + 1'd1;
	if (h == last) v <= v + 1'd1;
	if (h == 9'd128 && v == 8'd112) {ha, va} <= {h_adj, v_adj};
	hblank <= h >= 9'd288;
	if (h == 0) vblank <= v >= 8'd224;
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_now;
end

endmodule
