//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 256 dots of a line are kept and put out during the next line, in 15/16
//  or 7/8 of their time and in the middle of the place where they were. The
//  length of a line, the line sync and everything the game sees stay as they
//  are. The picture sync comes one line later as well (board.sv), so the
//  picture does not move the other way.
//
//  Copyright (C) 2026 rtype-cpu
//  GPL-2.0-or-later
//============================================================================

module shorter
(
	input             clk,
	input             ce,           // every 8 clocks
	input       [1:0] mode,         // 0 off, 1 15/16, 2 7/8

	input       [8:0] h, v, lines,  // counters; rgb_in is the dot h - 2
	input      [23:0] rgb_in,
	input             hb_in, vb_in,

	output            ce_pix,
	output     [23:0] rgb,          // to be taken with ce_pix
	output            hblank, vblank
);

wire       on = mode != 0;
reg        shown = 0;
reg  [7:0] x = 0;
reg  [2:0] n = 0;

reg [23:0] line[512];
reg [23:0] q;
wire [7:0] x_in = h[7:0] - 8'd2;
always @(posedge clk) begin
	if(ce & ~hb_in) line[{v[0], x_in}] <= rgb_in;
	q <= line[{~v[0], x}];
end

// Dots of 8 and 7 clocks in turn, or of 7. 256 of them take the time of 240 or
// 224 dots, so they begin and end together with one.
wire last  = n == ((mode[1] | x[0]) ? 3'd6 : 3'd7);
wire start = ce && on && h == (mode[1] ? 9'd17 : 9'd9);

always @(posedge clk) begin
	n <= last ? 3'd0 : n + 1'd1;
	if(shown & last) begin
		x <= x + 1'd1;
		if(&x) shown <= 0;
	end
	if(start) begin shown <= 1; x <= 0; n <= 0; end
end

assign ce_pix = shown ? last : ce;
assign rgb    = on ? q : rgb_in;
assign hblank = on ? ~shown : hb_in;
assign vblank = on ? v == 0 || v > lines : vb_in;

endmodule
