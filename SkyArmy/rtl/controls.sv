//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The players take turns. The program reads the first set of controls for both
//  in an upright cabinet, and the second set for player 2 in a cocktail table.
//  Both controllers are wired to both sets: either one works for either player.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p,        // a001 and a002
	output      [7:0] in_sys,      // a003
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 start 1, 7 start 2, 8 coin, 9 pause
wire [15:0] j = joy_0 | joy_1;

assign in_p   = {2'b00, j[5], j[4], j[0], j[1], j[2], j[3]};
// The program looks at one coin switch only (0ea0). The board has no second
// coin slot, coin lockout, service or tilt input.
assign in_sys = {5'b00000, j[7], j[6], j[8]};
assign pause  = j[9];

endmodule
