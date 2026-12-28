//============================================================================
//  Turns MiSTer controls into the input ports of each game
//
//  The players take turns. In a cocktail cabinet each one has a stick, in an
//  upright cabinet both use the same one, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             fspider,
	input             cocktail,
	input      [12:0] joy_0,   // right, left, down, up, button 1, 2, start 1, 2, coin 1, service, tilt, pause, coin 2
	input      [12:0] joy_1,

	output      [7:0] in_play,
	output      [7:0] in_system,
	output            pause
);

wire [12:0] any = joy_0 | joy_1;
wire [12:0] one = cocktail ? joy_0 : any;
wire [12:0] two = cocktail ? joy_1 : 13'd0;

assign in_play = fspider ? {two[5], two[4], two[0], two[1], one[5], one[4], one[0], one[1]}
                         : {two[1], two[0], two[2], two[3], one[1], one[0], one[2], one[3]};
assign in_system = {any[10], 1'b0, any[7], any[6], any[12], any[8], 1'b0, any[9]};
assign pause = any[11];

endmodule
