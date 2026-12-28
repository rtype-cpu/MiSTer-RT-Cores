//============================================================================
//  El Fin Del Tiempo: beam counters, sync and blanking
//
//  The star field of the board is that of Galaxian, so its counters are taken
//  from there too: crystal 18.432 MHz / 3 = 6.144 MHz dot clock, 384 dots x
//  264 lines, sync 32 dots and 8 lines wide. That makes 16.000 kHz and 60.61 Hz.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,   // simulation: 1024 dots more in each picture, exactly 60 Hz as in MAME

	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 9'd240,// 0-263, picture is 16-239
	output           line_start,

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd304, HL = 9'd32;
localparam [8:0] VS = 9'd256, VL = 9'd8;

// A new position is taken over in the middle of the picture, far from both
// syncs, so that no sync pulse is ever cut or doubled
reg  [3:0] h_now = 0, v_now = 0;
always @(posedge clk) if (ce_pix && v == 9'd120 && h == 9'd128) {h_now, v_now} <= {h_adj, v_adj};

wire [8:0] hs_start = HS - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_first = VS - {{5{v_now[3]}}, v_now};
wire [8:0] vs_last  = vs_first + VL;                       // may lie behind the last line
wire       vs_now   = (v >= vs_first && v < vs_last) || (vs_last > 9'd264 && v < vs_last - 9'd264);

reg [10:0] extra = 0;
wire       hold = as_mame && v == 9'd250 && h == 9'd350 && !extra[10];

assign line_start = ce_pix && !hold && h == 9'd383;

// One dot after the counter, together with the picture
always @(posedge clk) if (ce_pix) begin
	extra <= hold ? extra + 1'd1 : 11'd0;
	if (!hold) begin
		h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
		if (h == 9'd383) v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	end
	hblank <= h[8];
	if (h == 0) vblank <= (v < 9'd16) || (v >= 9'd240);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_now;
end

endmodule
