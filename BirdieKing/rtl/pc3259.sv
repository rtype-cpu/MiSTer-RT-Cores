//============================================================================
//  PC3259: finds the first place where a ball touches something
//
//  The program writes to MSK 6 times to watch player 1's ball and 3 times for
//  player 2's. The first pixel in the picture where that ball is on a colour
//  that counts latches the position of the background tile that is being
//  fetched, one tile ahead of the one on the screen.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// Collisions are found only in the visible picture, from the schematics of Birdie King II;
// this differs from MAME.
module pc3259
(
	input            clk,
	input            reset,
	input            ce_pix,
	input            visible,     // 0 while the board is paused

	input            msk_wr,
	input            clr_wr,
	input            ball1,
	input            ball2,
	input            colour_hit,
	input      [4:0] h_tile,
	input      [4:0] v_tile,

	input      [1:0] sel,
	output     [3:0] dout
);

reg  [3:0] count;
reg [15:0] pos;
reg        found;

wire hit = visible & colour_hit & ((count == 4'd6) ? ball1 : (count == 4'd3) ? ball2 : 1'b0);

always @(posedge clk) begin
	if (msk_wr && !(&count)) count <= count + 1'd1;
	if (ce_pix & hit & ~found) begin
		found <= 1;
		pos   <= {4'd0, (count == 4'd6) ? 2'b11 : 2'b01, v_tile, h_tile};
	end
	if (reset | clr_wr) begin
		count <= 0;
		pos   <= 0;
		found <= 0;
	end
end

assign dout = pos[{sel, 2'b00} +: 4];

endmodule
