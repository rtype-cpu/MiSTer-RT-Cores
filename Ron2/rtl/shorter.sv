//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 256 dots of a line are kept and sent during the next line, in 15/16 or
//  7/8 of their time and in the middle of the place where they were. The length
//  of a line, the sync pulses and everything the game sees stay as they are.
//  The picture sync comes one line later too (ron2_timing.sv), so the picture
//  does not move the other way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
#(parameter MUL = 2)               // a dot is 3 * MUL clocks
(
	input            clk,
	input            ce,         // dot clock of the board
	input      [1:0] mode,       // 0 off, 1 15/16, 2 7/8

	input      [8:0] h, v,       // counters of ron2_timing: the dot at the input is h - 8
	input      [2:0] c,          // colour, good at ce
	input            c_hb, c_vb,

	output           ce_pix,
	output     [2:0] o,          // to be taken with ce_pix
	output           o_hb, o_vb
);

reg        shown = 0, vb = 1;
reg  [7:0] x = 0;
reg  [2:0] n = 0;
wire [2:0] q;
wire [7:0] x_in = h[7:0] - 8'd8;
dpram #(9, 3) line (.clk(clk), .a_addr({v[0], x_in}), .a_din(c), .a_we(ce & ~c_hb), .a_dout(), .b_addr({~v[0], x}), .b_dout(q));

// 5 5/8 or 5 1/4 clocks for each dot in place of 6 (MUL = 2): dots of 6 and 5 clocks, spread evenly. 256 of them take as
// long as 240 or 224 dots of the board, so they begin and end together with one. In the blanking ce_pix is ce.
localparam [6:0] SIX = 45 * MUL, TWELVE = 42 * MUL;   // sixteenths of a clock
reg  [3:0] left = 0;
wire [6:0] now  = left + (mode[1] ? TWELVE : SIX);
wire       last = (n == now[6:4] - 1'd1);
wire       start = ce && (mode != 0) && (h == (mode[1] ? 9'd23 : 9'd15));

always @(posedge clk) begin
	n <= last ? 3'd0 : n + 1'd1;
	if (shown & last) begin
		x    <= x + 1'd1;
		left <= now[3:0];
		if (x == 8'd255) shown <= 0;
	end
	if (start) begin shown <= 1; x <= 0; n <= 0; left <= 0; end
	if (ce && h == 0) vb <= (v < 9'd1) || (v >= 9'd225);
end

assign ce_pix = shown ? last : ce;
assign o      = (mode != 0) ? q : c;
assign o_hb   = (mode != 0) ? ~shown : c_hb;
assign o_vb   = (mode != 0) ? vb : c_vb;

endmodule
