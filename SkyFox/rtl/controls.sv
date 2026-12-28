//============================================================================
//  Turns MiSTer controls into the input port of the board
//
//  The board has one set of controls. The players take turns, so every
//  connected controller works. Both coin slots do the same: each is an NMI of the main Z80.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [10:0] joy_0,        // right, left, down, up, button 1, button 2, start 1, start 2, coin 1, pause, coin 2
	input      [10:0] joy_1,

	output      [7:0] in_joy,       // low = pressed
	output            coin,
	output            pause
);

wire [10:0] joy = joy_0 | joy_1;
assign in_joy = ~{joy[7], joy[6], joy[4], joy[5], joy[1], joy[0], joy[2], joy[3]};
assign coin   = joy[8] | joy[10];
assign pause  = joy[9];

endmodule
