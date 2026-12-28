//============================================================================
//  Turns MiSTer controls into the game's input ports
//
//
//  Players take turns, so every connected control works for both: the
//  program reads the second player's port only on a cocktail table.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [11:0] joy_0,        // right, left, down, up, button 1, 2, start 1, start 2, coin, coin 2, service, pause
	input      [11:0] joy_1,

	output      [4:0] in_system,
	output      [7:0] in_p1,
	output      [7:0] in_p2,
	output            pause
);

wire [11:0] joy = joy_0 | joy_1;
assign pause     = joy[11];
assign in_system = {joy[10], joy[9], joy[8], joy[7], joy[6]};
assign in_p1     = {2'd0, joy[5], joy[4], joy[1], joy[0], joy[2], joy[3]};
assign in_p2     = in_p1;

endmodule
