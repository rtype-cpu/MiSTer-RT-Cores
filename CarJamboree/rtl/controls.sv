//============================================================================
//  Turns MiSTer controls into the board's input ports
//
//  The players take turns. In a cocktail cabinet each one has a stick, in an
//  upright cabinet both use the same one, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             cocktail,
	input      [10:0] joy_0,   // right, left, down, up, speed, start 1, 2, coin 1, 2, service, pause
	input      [10:0] joy_1,

	output      [7:0] in1,
	output      [7:0] in2,
	output            pause
);

wire [10:0] any = joy_0 | joy_1;
wire [10:0] one = cocktail ? joy_0 : any;
wire [10:0] two = cocktail ? joy_1 : 11'd0;

assign in1 = {one[0], one[1], one[2], one[3], one[4], any[9], any[8], any[7]};
assign in2 = {two[0], two[1], two[2], two[3], two[4], any[6], any[5], 1'b0};
assign pause = any[10];

endmodule
