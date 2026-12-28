//============================================================================
//  Joinem board: beam counters, sync and blanking
//
//  After the schematic of Jack the Giantkiller, the board this one is made
//  from: crystal 18 MHz / 3 = 6 MHz dots, 384 dots x 264 lines, that is
//  15.625 kHz and 59.19 Hz. Sync starts 48 dots after the picture and is 32
//  dots wide, 16 lines after the picture and 8 lines high.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module timing
(
	input            clk,
	input            ce_pix,
	input            tall,      // Uncle Poo: 240 lines instead of 224

	input      [3:0] h_adj,     // signed, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 9'd240,// 0-263, picture is 16-239 or 8-247
	output           line_start,
	output           picture_end,
	output           irq_line,  // rising edge of the counter bit for 32 lines, 4 in each picture

	output reg       hblank = 1,
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

localparam [8:0] HS = 9'd304, HL = 9'd32;
localparam [8:0] VS = 9'd256, VL = 9'd8;

wire [8:0] top    = tall ? 9'd8   : 9'd16;
wire [8:0] bottom = tall ? 9'd248 : 9'd240;

// a new position counts from the middle of a picture on, so no pulse is ever cut
reg  [3:0] ha = 0, va = 0;
always @(posedge clk) if (line_start && v == 9'd100) {ha, va} <= {h_adj, v_adj};
wire [8:0] hs_start = HS - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] vs_first = VS - {{5{va[3]}}, va};
wire [8:0] vs_last  = vs_first + VL;                       // may lie behind the last line
wire       vs_now   = (v >= vs_first && v < vs_last) || (vs_last > 9'd264 && v < vs_last - 9'd264);

assign line_start  = ce_pix && h == 9'd383;
assign picture_end = line_start && v == bottom - 1'd1;
assign irq_line    = line_start && !v[8] && v[5:0] == 6'd31;

// One dot after the counter, together with the picture
always @(posedge clk) if (ce_pix) begin
	h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
	if (h == 9'd383) v <= (v == 9'd263) ? 9'd0 : v + 1'd1;
	hblank <= h[8];
	if (h == 0) vblank <= (v < top) || (v >= bottom);
	hsync <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= vs_now;
end

endmodule
