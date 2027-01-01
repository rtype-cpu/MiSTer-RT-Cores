//============================================================================
//  Joyful Road, video timing
//
//  From the schematics (Centuri manual, video board, sheet 1): dot clock
//  7.5 MHz (15 MHz crystal / 2). D2/D3 count 237 double dots (FC to E8), so
//  a line has 474 dots: 15.823 kHz. C4/D4 and C5 count 262 lines: 60.39 Hz.
//  320 x 240 dots are shown on a monitor turned on its side. The horizontal
//  sync comes 56 dots after the picture (jumpers at 8K as drawn) and lasts
//  32, the vertical sync comes 2 lines after it and lasts 4.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The picture rate is 60.39 Hz, from the counters in the schematics (video board, sheet 1);
// this differs from MAME, which has 57 Hz.
module video_timing
#(
	parameter [8:0] H_TOTAL = 9'd474,
	parameter [8:0] V_TOTAL = 9'd262
)
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,    // signed, moves the picture, 2 pixel steps
	input      [3:0] v_adj,    // signed, 1 line steps, at most +2

	output reg [8:0] h = 0,    // picture is 0-319
	output reg [8:0] v = 0,    // picture is 0-239

	output           hblank,
	output           vblank,
	output           last_dot,
	output           last_line,
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] H_VISIBLE = 9'd320;
localparam [8:0] V_VISIBLE = 9'd240;

localparam [8:0] HS_START  = 9'd376;
localparam [8:0] HS_LEN    = 9'd32;
localparam [8:0] VS_START  = 9'd242;
localparam [8:0] VS_LEN    = 9'd4;
localparam [3:0] V_ADJ_MAX = 4'd2;  // = VS_START - V_VISIBLE: beyond it the sync would begin before the picture has ended

assign hblank    = h >= H_VISIBLE;
assign vblank    = v >= V_VISIBLE;
assign last_dot  = h == H_TOTAL - 1'd1;
assign last_line = v == V_TOTAL - 1'd1;

// moving the sync later moves the picture earlier on the screen
// a new position is taken in the middle of the picture, never during a sync
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 9'd120) begin
	h_pos <= h_adj;
	v_pos <= (!v_adj[3] && v_adj > V_ADJ_MAX) ? V_ADJ_MAX : v_adj;
end
wire [8:0] hs_start = HS_START - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_pos[3]}}, v_pos};

always @(posedge clk) if (ce_pix) begin
	if (last_dot) begin
		h <= 0;
		v <= last_line ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
