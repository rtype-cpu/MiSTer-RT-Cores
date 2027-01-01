//============================================================================
//  Birdie King moving objects: two balls (8 x 16) and the crow (16 x 32)
//
//  Each has an X and a Y counter that the program loads directly. X counts the
//  visible pixels, 256 per line, Y the visible lines. A row of the picture is
//  loaded when X gets to its end. Nothing reloads the counters at the start of
//  a frame: the program does it in every vertical blanking. While the board is
//  paused, Y gets the 32 lines that a picture lacks to a full turn (pause_fix).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The crow sits 5 pixels further right and 15 lines higher, from the schematics of Birdie King
// II; this differs from MAME.
module ball
(
	input            clk,
	input            ce_pix,
	input            visible,
	input            line_end,
	input            pause_fix,

	input            x_wr,
	input            y_wr,
	input      [7:0] din,

	output     [3:0] row,
	input      [7:0] rom,
	output           pixel
);

reg [7:0] x, y, sh;
assign row   = y[3:0];
assign pixel = sh[0];

always @(posedge clk) begin
	if (ce_pix & visible)  x <= x + 1'd1;
	if (ce_pix & line_end) y <= y + 1'd1;
	if (pause_fix) y <= y + 8'd32;
	if (x_wr) x <= din;
	if (y_wr) y <= din;

	if (ce_pix) begin
		if (!visible)      sh <= 0;
		else if (&y[7:4])  sh <= (&x) ? rom : {1'b0, sh[7:1]};
	end
end

endmodule


module crow
(
	input            clk,
	input            ce_pix,
	input            visible,
	input            line_end,
	input            pause_fix,

	input            x_wr,
	input            y_wr,
	input      [7:0] din,
	input            inv,         // 1: count down, picture turned by 180 degrees

	output     [6:0] rom_addr,
	input      [7:0] rom,
	output     [1:0] pixel
);

reg [7:0] x, y;
reg [3:0] lo, hi;

assign rom_addr = {x[3:2], y[4:0]};
assign pixel    = inv ? {hi[0], lo[0]} : {hi[3], lo[3]};

wire in_rows = inv ? (y[7:5] == 3'b000) : (y[7:5] == 3'b111);
wire load    = (&x[7:4]) && (x[1:0] == {2{~inv}});

always @(posedge clk) begin
	if (ce_pix & visible)  x <= inv ? x - 1'd1 : x + 1'd1;
	if (ce_pix & line_end) y <= inv ? y - 1'd1 : y + 1'd1;
	if (pause_fix) y <= inv ? y - 8'd32 : y + 8'd32;
	if (x_wr) x <= din;
	if (y_wr) y <= din;

	if (ce_pix) begin
		if (!visible)     {hi, lo} <= 0;
		else if (in_rows) begin
			if (load)     {hi, lo} <= rom;
			else if (inv) {hi, lo} <= {1'b0, hi[3:1], 1'b0, lo[3:1]};
			else          {hi, lo} <= {hi[2:0], 1'b0, lo[2:0], 1'b0};
		end
	end
end

endmodule
