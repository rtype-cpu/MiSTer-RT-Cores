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
	output      [5:0] in_p,        // e000 bits 5-0
	output      [1:0] in_start,    // e000 bits 7-6
	output            coin,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 fire, 5 army, 6 start 1, 7 start 2, 8 coin, 9 pause
wire [15:0] j = joy_0 | joy_1;

assign in_p     = ~{j[4], j[5], j[1], j[0], j[2], j[3]};
assign in_start = ~{j[7], j[6]};
// The board has one coin switch. It is wired to the NMI, so a press of any
// length is one coin. There is no second slot, lockout, service or tilt input.
assign coin     = j[8];
assign pause    = j[9];

endmodule
