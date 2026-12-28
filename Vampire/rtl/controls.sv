//============================================================================
//  Vampire: joystick to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	// right, left, down, up, button 1, button 2, start 1, start 2, coin 1, coin 2, pause
	input      [10:0] joy1, joy2,
	input             upright,      // Cabinet switch: both pads are player 1

	output      [7:0] in1,          // 07F0, active high
	output      [7:0] in2,          // 07F1, active high
	output            pause
);

wire [10:0] any = joy1 | joy2;
wire [10:0] p1  = upright ? any : joy1;
wire [10:0] p2  = upright ? 11'd0 : joy2;

// button 1, button 2, up, down, right, left
assign in1   = {p1[4], p1[5], p1[3], p1[2], p1[0], p1[1], any[8], any[9]};
assign in2   = {p2[4], p2[5], p2[3], p2[2], p2[0], p2[1], any[6], any[7]};
assign pause = any[10];

endmodule
