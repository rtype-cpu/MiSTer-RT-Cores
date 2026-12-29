//============================================================================
//  TVX board: joystick to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input       [9:0] joy1, joy2,   // right, left, down, up, button, start 1, start 2, coin, service, pause
	input             upright,      // Cabinet switch: both players use the controls of player 1

	output      [7:0] in1, in2,     // ports 5000 and 5800, active high
	output            pause
);

wire [9:0] any = joy1 | joy2;
wire [9:0] p1  = upright ? any : joy1;
wire [9:0] p2  = upright ? 10'd0 : joy2;

assign in1   = {any[7], any[8], 1'b0, p1[4], p1[2], p1[3], p1[1], p1[0]};
assign in2   = {any[5], any[6], 1'b0, p2[4], p2[2], p2[3], p2[1], p2[0]};
assign pause = any[9];

endmodule
