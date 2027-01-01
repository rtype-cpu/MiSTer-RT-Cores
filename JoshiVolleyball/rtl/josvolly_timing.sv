//============================================================================
//  Joshi Volleyball: beam counters, sync and blanking
//
//  61.0 pictures a second were measured in a video of a real board. 6 MHz dots
//  and 384 dots a line, as on other boards of the time, and 256 lines fit that:
//  15.625 kHz and 61.04 Hz. MAME has a plain 60 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The picture rate was measured in a video of a real board, 61.0 Hz; this differs from MAME,
// which has 60 Hz.
module josvolly_timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,       // simulation: 260 lines, the rest is waited for by the board
	input      [3:0] h_adj,         // signed, 2 dot steps
	input      [3:0] v_adj,         // signed, 1 line steps

	output reg [8:0] h = 0,         // 0-383, the picture memory is read at 0-255, shown DELAY dots later
	output reg [8:0] v = 9'd240,    // 0-255, the picture is 16-239
	output           line_end,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HT = 9'd384, HS = 9'd304, HL = 9'd28, DELAY = 9'd3;
localparam [8:0] VS = 9'd247, VL = 9'd3;
wire [8:0] vt = as_mame ? 9'd260 : 9'd256;

// A new position counts from line 128 on, dot 128: in the middle of the picture, far from both syncs, so every pulse stays whole
reg  [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && h == 9'd128 && v == 9'd128) begin h_now <= h_adj; v_now <= v_adj; end

wire [8:0] hs_start = HS - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_first = VS - {{5{v_now[3]}}, v_now};           // 240 to 255
wire [8:0] vs_line  = v + ((v < 9'd16) ? 9'd256 : 9'd0);      // the sync may go on after line 255

assign line_end = ce_pix && h == HT - 1'd1;

always @(posedge clk) if (ce_pix) begin
	h <= (h == HT - 1'd1) ? 9'd0 : h + 1'd1;
	if (h == HT - 1'd1) v <= (v == vt - 1'd1) ? 9'd0 : v + 1'd1;
	hblank <= !(h >= DELAY - 1'd1 && h < DELAY + 9'd255);
	if (h == 0) vblank <= (v < 9'd16) || (v >= 9'd240);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= (vs_line >= vs_first) && (vs_line < vs_first + VL);
end

endmodule
