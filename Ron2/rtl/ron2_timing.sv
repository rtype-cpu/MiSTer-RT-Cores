//============================================================================
//  Futari Mahjong Ron II: beam counters, sync and blanking
//
//  Two PROMs next to the counters run through 24 states of the 15.468 MHz
//  crystal for each character of 8 dots, so a dot is 3 clocks. 41 characters
//  and 262 lines make 15.720 kHz and exactly 60.000 Hz with a crystal of
//  15.46848 MHz. That is why this crystal has this value; the counters
//  themselves were not measured.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module ron2_timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,   // simulation: 320 x 264, the picture ends at line 240

	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps
	input      [1:0] shorter,   // 0 off, 1 and 2: the picture comes one line later from a buffer, see shorter.sv
	output reg [1:0] mode = 0,  // the same, when it is taken over

	output reg [8:0] h = 0,     // 0-327, memory of the picture is read at 0-255, shown 8 dots later
	output reg [8:0] v = 9'd224,// 0-261, picture is 0-223
	output           picture_end,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd288, HL = 9'd24;
localparam [8:0] VS = 9'd240, VL = 9'd4;

wire [8:0] h_last   = as_mame ? 9'd319 : 9'd327;
wire [8:0] v_last   = as_mame ? 9'd263 : 9'd261;

// A new position counts from line 230 on, where no sync pulse can be under way. Taken over at once it could cut one in two
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd230) begin {h_pos, v_pos} <= {h_adj, v_adj}; mode <= (shorter == 2'd3) ? 2'd2 : shorter; end
wire [8:0] hs_start = HS - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_first = VS - {{5{v_pos[3]}}, v_pos} + (mode != 0);

wire line_end = ce_pix && h == h_last;
assign picture_end = line_end && v == (as_mame ? 9'd239 : 9'd223);

always @(posedge clk) if (ce_pix) begin
	h <= (h == h_last) ? 9'd0 : h + 1'd1;
	if (h == h_last) v <= (v == v_last) ? 9'd0 : v + 1'd1;
	hblank <= !(h >= 9'd7 && h < 9'd263);
	if (h == 0) vblank <= (v >= 9'd224);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= (v >= vs_first) && (v < vs_first + VL);
end

endmodule
