//============================================================================
//  Turns MiSTer controls into the board's input ports, all active high
//
//  Cocktail: each player has a stick and a button. Upright (added): the
//  players take turns, so every connected controller works for both.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input            upright,
	input      [8:0] joy_0,    // right, left, down, up, fire, start 1, start 2, coin, pause
	input      [8:0] joy_1,

	output     [7:0] in9801,
	output     [7:0] in9802,
	output     [7:0] in9805,
	output     [7:0] in9806,
	output           pause
);

wire [8:0] any = joy_0 | joy_1;
wire [8:0] one = upright ? any : joy_0;
wire [8:0] two = upright ? any : joy_1;

assign in9801 = {5'd0, one[4], 1'b0, any[7]};
assign in9802 = {3'd0, any[6], any[5], two[4], 2'd0};
assign in9805 = {6'd0, one[0], one[1]};
assign in9806 = {6'd0, two[0], two[1]};
assign pause  = any[8];

endmodule
