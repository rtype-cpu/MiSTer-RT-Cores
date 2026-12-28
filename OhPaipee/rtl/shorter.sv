//============================================================================
//  Shorter picture, not on the board: for monitors that hide the ends of a line
//
//  The 512 dots of a line are shown in 15/16 or 7/8 of their time, in the middle
//  of the place where they were. The length of a line, the sync pulses and
//  everything the game sees stay as they are.
//
//  A dot is 4 clocks; here 3 3/4 or 3 1/2: dots of 4 and 3 clocks, spread evenly.
//  A line of them is as long as 480 or 448 dots of the board, so it begins and
//  ends together with one. In the blanking ce_pix is ce.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module shorter
(
	input            clk,
	input            ce,         // dot clock of the board
	input      [9:0] h,
	input      [1:0] mode,       // 0 off, 1 15/16, 2 and 3 7/8. Changes only in the blanking

	output           ce_pix,
	output     [9:0] x           // the dot that is shown, 512 and more: none
);

reg        shown = 0;
reg  [8:0] n = 0;                // dot
reg  [1:0] c = 0;                // clock in the dot
reg  [2:0] part = 0;             // eighths of a clock left over
wire [5:0] len  = {3'd0, part} + (mode[1] ? 6'd28 : 6'd30);
wire       last = ({1'b0, c} == len[5:3] - 3'd1);

always @(posedge clk) begin
	c <= last ? 2'd0 : c + 2'd1;
	if (shown && last) begin
		n    <= n + 9'd1;
		part <= len[2:0];
		if (n == 9'd511) shown <= 0;
	end
	if (ce && mode != 0 && h == (mode[1] ? 10'd31 : 10'd15)) begin shown <= 1; n <= 0; c <= 0; part <= 0; end
end

assign ce_pix = shown ? last : ce;
assign x      = (mode == 0) ? h : shown ? {1'b0, n} : 10'd512;

endmodule
