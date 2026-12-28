//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 384 dots of a line are kept and sent during the next line, in 15/16 or
//  7/8 of their time and in the middle of the place where they were. The length
//  of a line, the line sync and everything the game sees stay as they are.
//  The picture sync comes one line later too (timing.sv), so the picture does
//  not move the other way.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input             clk,
	input             ce,         // 8 MHz, dot clock of the board
	input       [1:0] mode,       // 0 off, 1 15/16, 2 7/8. Changes in line 241

	input       [9:0] h,          // counters of timing.sv: the dot at the input is h - 17
	input       [8:0] v,
	input      [23:0] c,          // colour, good at ce
	input             c_hb, c_vb,

	output            ce_pix,
	output     [23:0] o,          // to be taken with ce_pix
	output            o_hb, o_vb
);

wire [14:0] c15 = {c[23:19], c[15:11], c[7:3]};
wire [14:0] q;
wire  [9:0] hd = h - 10'd17;
reg   [8:0] x = 0;
reg  [14:0] line[0:1023];
reg  [14:0] line_q;
always @(posedge clk) begin
	if (ce & ~c_hb) line[{v[0], hd[8:0]}] <= c15;
	line_q <= line[{~v[0], x}];
end

// 5 5/8 or 5 1/4 clocks for each dot in place of 6: dots of 6 and 5 clocks, spread evenly. 384 of them take as long as 360 or
// 336 dots of the board, so they begin and end together with one. In the blanking ce_pix is ce.
reg        shown = 0, hb = 1, vb = 1;
reg  [2:0] n = 0;
reg  [2:0] left = 0;                                       // eighths of a clock
wire [5:0] now  = {3'd0, left} + (mode[1] ? 6'd42 : 6'd45);
wire       last = n == now[5:3] - 1'd1;
wire       start = ce && mode != 0 && h == (mode[1] ? 10'd39 : 10'd27);
reg [14:0] rgb = 0;

always @(posedge clk) begin
	n <= last ? 3'd0 : n + 1'd1;
	if (shown & last) begin
		x    <= x + 1'd1;
		left <= now[2:0];
		if (x == 9'd383) shown <= 0;
	end
	if (start) begin shown <= 1; x <= 0; n <= 0; left <= 0; end
	if (ce_pix) begin rgb <= line_q; hb <= ~shown; end
	if (ce && h == 0) vb <= v < 9'd17 || v >= 9'd241;
end

assign q      = rgb;
assign ce_pix = shown ? last : ce;
assign o      = (mode != 0) ? {q[14:10], q[14:12], q[9:5], q[9:7], q[4:0], q[4:2]} : c;
assign o_hb   = (mode != 0) ? hb : c_hb;
assign o_vb   = (mode != 0) ? vb : c_vb;

endmodule
