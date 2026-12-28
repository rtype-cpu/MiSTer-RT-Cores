//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 512 dots of a line are kept and sent during the next line, in 15/16 or
//  7/8 of their time and in the middle of the place where they were. The length
//  of a line, the sync pulses and everything the game sees stay as they are.
//  The picture sync comes one line later too (video.sv), so the picture does
//  not move the other way.
//
//  clk2 is twice clk, from the same PLL: a dot has 8 of its clocks, or 8 and 7
//  in turn, or 7.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input             clk, clk2,
	input             ce,           // dot clock of the board (clk)
	input       [1:0] mode,         // 0 off, 1 15/16, 2 or 3 7/8; changes at the start of a frame
	input       [9:0] h,            // counters of video.sv: the dot at the input is h - 3
	input       [8:0] gv,
	input       [8:0] c,            // colour, 3 bits for each of red, green and blue
	input             c_hb, c_vb,

	output            ce_pix,       // clk2, one clock
	output      [8:0] o,            // to be taken with ce_pix
	output            o_hb, o_vb
);

// one clock of clk2 for each dot of the board, half a clock of clk after it has changed
reg  tg = 0, go = 0, vb = 1;
always @(posedge clk) if (ce) begin
	tg <= ~tg;
	go <= mode != 0 && h == (mode[1] ? 10'd33 : 10'd17);
	if (h == 0) vb <= gv < 9'd1 || gv >= 9'd241;
end
reg  tg_d = 0;
always @(posedge clk2) tg_d <= tg;
wire dot = tg ^ tg_d;

reg        shown = 0;
reg  [8:0] x = 0;
reg  [2:0] n = 0;
reg        half = 0;
wire [8:0] q;
wire [8:0] x_in = 9'(h - 10'd3);
dpram #(10, 9) line (.clk(clk2), .a_addr({gv[0], x_in}), .a_din(c), .a_we(dot & ~c_hb), .a_dout(), .b_addr({~gv[0], x}), .b_dout(q));

// 512 dots take as long as 480 or 448 dots of the board, so they begin and end together with one
wire last = n == (~mode[1] & ~half ? 3'd7 : 3'd6);
always @(posedge clk2) begin
	n <= last ? 3'd0 : n + 1'd1;
	if (shown & last) begin
		x <= x + 1'd1; half <= ~half;
		if (&x) shown <= 0;
	end
	if (dot & go) begin shown <= 1; x <= 0; n <= 0; half <= 0; end
end

assign ce_pix = shown ? last : dot;
assign o      = mode != 0 ? q : c;
assign o_hb   = mode != 0 ? ~shown : c_hb;
assign o_vb   = mode != 0 ? vb : c_vb;

endmodule
