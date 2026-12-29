//============================================================================
//  Turns MiSTer controls into the two input ports
//
//  The players take turns. The program reads the second set of controls for
//  player 2 in an upright cabinet and the first set in a cocktail table, so
//  both controllers are wired to both sets: either one works for either player.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in0,         // f040
	output      [7:0] in1,         // f060
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 torpedo, 5 bomb, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 pause
wire [15:0] j = joy_0 | joy_1;
wire  [5:0] move = {j[5], j[4], j[3], j[2], j[0], j[1]};

// MAME calls bit 7 of f040 unused, but the program counts coins on it (008d)
// just as on bit 6. The board has no coin lockout and no service or tilt input.
assign in0 = {~j[9], ~j[8], move};
assign in1 = {j[6], j[7], move};
assign pause = j[10];

endmodule
