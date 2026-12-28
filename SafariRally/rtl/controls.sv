//============================================================================
//  Turns MiSTer controls into the input port of the board (3800, low = pressed)
//
//  There is one set of controls for both players. The program never uses bits
//  3 and 7.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input     [15:0] joy_0,
	input     [15:0] joy_1,
	output     [7:0] inputs,
	output           pause
);

// joy: 0 right, 1 left, 4 accelerate, 5 start 1, 6 start 2, 7 coin, 8 pause
wire [15:0] joy = joy_0 | joy_1;

assign inputs = ~{1'b0, joy[1], joy[0], joy[4], 1'b0, joy[6], joy[5], joy[7]};
assign pause  = joy[8];

endmodule
