//============================================================================
//  Turns MiSTer controls into the input ports (0 = pressed)
//
//  The players take turns. The program reads port 0 for both in an upright
//  cabinet, and port 1 for player 2 in a cocktail table. Both controllers are
//  wired to both ports: either one works for either player.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p,        // ports 00 and 01
	output      [7:0] in_sys,      // port 02
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 start 1, 7 start 2,
// 8 coin 1, 9 pause, 10 coin 2, 11 service coin, 12 test
wire [15:0] j = joy_0 | joy_1;

assign in_p   = ~{2'b00, j[5], j[4], j[0], j[1], j[2], j[3]};
assign in_sys = ~{2'b00, j[12], j[11], j[10], j[8], j[7], j[6]};
assign pause  = j[9];

endmodule
