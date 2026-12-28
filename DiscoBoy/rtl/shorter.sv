//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 384 dots of a line are shown in 15/16 or 7/8 of their time, in the middle
//  of the place where they were. The length of a line, the sync pulses and
//  everything the game sees stay as they are.
//
//  A dot is 6 clocks; here 5 5/8 or 5 1/4: dots of 6 and 5 clocks, spread evenly.
//  A line of them is as long as 360 or 336 dots of the board, so it begins and
//  ends together with one. In the blanking ce_pix is ce.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input            clk,
	input            ce,         // dot clock of the board
	input      [9:0] h,
	input      [1:0] mode,       // 0 off, 1 15/16, 2 and 3 7/8. Changes only between two lines

	output           ce_pix,
	output     [9:0] x,          // the dot that is shown
	output           hblank
);

reg        shown = 0;
reg  [8:0] n = 0;                // dot
reg  [2:0] c = 0;                // clock in the dot
reg  [2:0] part = 0;             // eighths of a clock left over
wire [5:0] len  = {3'd0, part} + (mode[1] ? 6'd42 : 6'd45);
wire       last = (c == len[5:3] - 3'd1);

always @(posedge clk) begin
	c <= last ? 3'd0 : c + 3'd1;
	if (shown && last) begin
		n    <= n + 9'd1;
		part <= len[2:0];
		if (n == 9'd383) shown <= 0;
	end
	if (ce && mode != 0 && h == (mode[1] ? 10'd23 : 10'd11)) begin shown <= 1; n <= 0; c <= 0; part <= 0; end
end

assign ce_pix = shown ? last : ce;
assign x      = (mode == 0) ? h : shown ? {1'b0, n} : 10'd384;
assign hblank = (x >= 10'd384);

endmodule
