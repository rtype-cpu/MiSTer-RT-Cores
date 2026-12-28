//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The players take turns. In an upright cabinet both use the first set of
//  controls, in a cocktail table player 2 has the second set. Both sticks are
//  wired to both sets: either one works for either player.
//  The start buttons and the two buttons of player 1 are the same switches.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in0,         // 1400
	output      [7:0] in1,         // 1480
	output      [7:0] in2,         // 1500
	output      [2:0] coin,        // to coins.sv, which puts them on bit 7 of 1500
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 service, 11 pause, 12 test
wire [15:0] j = joy_0 | joy_1;
wire        b1 = j[4] | j[6];
wire        b2 = j[5] | j[7];

assign in0   = {4'b0000, j[2], j[3], j[1], j[0]};
assign in1   = {2'b00, b1, b2, j[2], j[3], j[1], j[0]};
// The board has one coin input. The service button is wired to it as well. Bit 6
// is a line of the missing sound processor, bit 0 is for a test program (this
// one never looks at it).
assign in2   = {1'b0, 1'b1, 2'b00, b2, b1, 1'b0, j[12]};
assign coin  = j[10:8];
assign pause = j[11];

endmodule
