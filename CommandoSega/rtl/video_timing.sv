//============================================================================
//  Commando (Sega): beam counters, sync and blanking
//
//  From the schematic of the board (Konami, sheet "Locomotion CPU & logic"):
//  18.432 MHz / 3 = 6.144 MHz dot clock, 12 groups of 32 dots in a line,
//  264 lines. The line counter goes on 32 dots before the picture begins, so
//  the objects of the last group are worked out with the new line already.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,

	input      [3:0] h_adj,          // signed, 2 dot steps
	input      [3:0] v_adj,          // signed, 1 line steps

	output reg [8:0] h = 0,          // 0-255 tiles are read, 256-383 objects
	output reg [8:0] v = 9'h1F0,     // 0F8-1FF, picture is 110-1EF (16-239)
	output           vbl_start,      // the clock before the last picture line ends
	output reg       vbl = 1,        // of the board

	output reg       hblank = 1,     // for a picture two dots behind "h"
	output reg       vblank = 1,
	output reg       hsync = 0,
	output reg       vsync = 0
);

// The sync pulse of the board begins at dot 288 and is 64 dots wide. Here it
// has the usual width and leaves the picture in the middle.
localparam [8:0] HS = 9'd312, HL = 9'd32;
localparam [8:0] VS = 9'd0,   VL = 9'd8;        // in lines from 0F8

wire       line_step = ce_pix && h == 9'd351;
assign     vbl_start = line_step && v == 9'h1EF;

// A new position is reached in steps of one for each picture, taken in its middle:
// no pulse is cut, and no line is shorter than 382 dots
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) if (ce_pix && v == 9'h180 && h == 9'd0) begin
	if (ha != $signed(h_adj)) ha <= (ha < $signed(h_adj)) ? ha + 4'sd1 : ha - 4'sd1;
	if (va != $signed(v_adj)) va <= (va < $signed(v_adj)) ? va + 4'sd1 : va - 4'sd1;
end

wire [8:0] hs_start = HS - {{4{ha[3]}}, ha, 1'b0};
wire [8:0] line     = v - 9'h0F8;               // 0-263, sync of the board is 0-7
wire [9:0] vd       = {1'b0, line} + {{6{va[3]}}, va};
wire [9:0] vm       = vd[9] ? vd + 10'd264 : (vd >= 10'd264) ? vd - 10'd264 : vd;

always @(posedge clk) if (ce_pix) begin
	h <= (h == 9'd383) ? 9'd0 : h + 1'd1;
	if (line_step) begin
		v <= (v == 9'h1FF) ? 9'h0F8 : v + 1'd1;
		if (v == 9'h1EF) vbl <= 1;
		if (v == 9'h10F) vbl <= 0;
	end
	hblank <= !(h >= 9'd9 && h < 9'd265);
	if (h == 9'd1) vblank <= vbl;
	hsync  <= (h >= hs_start) && (h < hs_start + HL);
	if (h == hs_start) vsync <= (vm >= {1'b0, VS}) && (vm < {1'b0, VS + VL});
end

endmodule
