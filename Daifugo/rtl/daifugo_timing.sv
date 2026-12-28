//============================================================================
//  Dai-Fugo: beam counters, sync and blanking
//
//  The program sets its HD46505 to 47 x 8 dots and 32 x 8 + 10 lines, of these
//  34 x 8 dots and 28 x 8 lines visible, vertical sync at line 240. With dots
//  of 6 MHz that is 15.957 kHz and 59.99 Hz. These numbers never change, so
//  they are fixed here and the sync is steady from the first moment on.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module daifugo_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-375, the memory is read at 0-271 and shown 8 dots later
	output reg [8:0] v = 9'd240,// 0-265, picture is 0-223
	output           line_start,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// The program asks for a sync of 16 dots (2.7 us) from character 38 on. A screen wants 4.7 us, so it is 28 dots long here
localparam [8:0] HT = 9'd376, HS = 9'd312, HL = 9'd28;
localparam [8:0] VT = 9'd266, VS = 9'd240, VL = 9'd3;

// A new position is taken at the end of the picture only, far from every sync: no sync is ever cut or doubled by a change
reg  [3:0] h_now = 0, v_now = 0;
wire [8:0] hs_start = HS - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_start = VS - {{5{v_now[3]}}, v_now};

assign line_start = ce_pix && h == HT - 1'd1;
always @(posedge clk) if (line_start && v == 9'd223) begin h_now <= h_adj; v_now <= v_adj; end

always @(posedge clk) if (ce_pix) begin
	h <= (h == HT - 1'd1) ? 9'd0 : h + 1'd1;
	if (h == HT - 1'd1) v <= (v == VT - 1'd1) ? 9'd0 : v + 1'd1;
	hblank <= !(h >= 9'd7 && h < 9'd279);
	if (h == 0) vblank <= (v >= 9'd224);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VL);
end

endmodule
