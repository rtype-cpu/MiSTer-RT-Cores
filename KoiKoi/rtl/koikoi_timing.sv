//============================================================================
//  Koi Koi: beam counters, sync and blanking
//
//  No drawing of the board is known. Its crystal is 15.468 MHz, dots are a
//  third of that. Bank Panic, made by Sanritsu with the same crystal, was
//  measured at 15.61 kHz and 60.99 Hz: 330 dots x 256 lines, used here too.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module koikoi_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-329, memory of the picture is read at 0-255, shown 8 dots later
	output reg [7:0] v = 8'd240,// 0-255, picture is 16-239
	output           line_start,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HT = 9'd330, HS = 9'd282, HL = 9'd24;
localparam [7:0] VS = 8'd252, VL = 8'd4;

// New positions are taken over in the middle of the picture, far from both syncs: every pulse stays whole
reg  [3:0] h_pos = 0, v_pos = 0;
always @(posedge clk) if (ce_pix && h == 0 && v == 8'd128) {h_pos, v_pos} <= {h_adj, v_adj};

wire [8:0] hs_start = HS - {{4{h_pos[3]}}, h_pos, 1'b0};
wire [7:0] vs_first = VS - {{4{v_pos[3]}}, v_pos};
wire [7:0] vs_line  = v - vs_first;                        // counts through line 255 to 0

assign line_start = ce_pix && h == HT - 1'd1;

always @(posedge clk) if (ce_pix) begin
	h <= (h == HT - 1'd1) ? 9'd0 : h + 1'd1;
	if (h == HT - 1'd1) v <= v + 1'd1;
	hblank <= !(h >= 9'd7 && h < 9'd263);
	if (h == 0) vblank <= (v < 8'd16) || (v >= 8'd240);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_line < VL;
end

endmodule
