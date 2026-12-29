//============================================================================
//  Turns MiSTer controls into the input ports of the boards
//
//  An upright cabinet has one set of controls for both players. A cocktail
//  table has two, the second one is controller 2.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input            clk,
	input            ce_pix,
	input            halted,       // the board is paused
	input            spaceint,     // Space Intruder
	input      [7:0] dsw,          // Space Intruder: bit 7 cocktail, others: bit 2
	input     [15:0] joy_0,
	input     [15:0] joy_1,

	output           cocktail,
	output     [7:0] in0,
	output     [7:0] in1,
	output           coin,
	output           pause
);

// joy: 0 right, 1 left, 4 fire, 5 start 1, 6 start 2, 7 coin, 8 pause
assign cocktail = spaceint ? dsw[7] : dsw[2];

wire [15:0] both = joy_0 | joy_1;
wire [15:0] p1 = cocktail ? joy_0 : both;
wire [15:0] p2 = cocktail ? joy_1 : both;
assign pause = both[8];

// The coin switch starts a one-shot of about 28 ms (74LS123).
reg [17:0] shot = 0;
reg        coin_old = 0;
always @(posedge clk) if (ce_pix) begin
	coin_old <= both[7];
	if (both[7] && !coin_old) shot <= 18'd137625;
	else if (shot != 0 && !halted) shot <= shot - 1'd1;
end
assign coin = spaceint ? both[7] : (shot != 0);

assign in0 = spaceint ? {p2[4], p2[1], p2[0], p1[4], p1[1], p1[0], both[6], both[5]}
                      : {1'b1, p1[0], p1[1], p1[4], 1'b1, both[5], both[6], coin};
assign in1 = spaceint ? {4'd0, dsw[3:0]}
                      : {dsw[7], p2[0], p2[1], p2[4], dsw[3], 1'b0, dsw[1:0]};

endmodule
