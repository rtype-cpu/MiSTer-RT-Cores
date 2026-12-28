//============================================================================
//  Gomoku Narabe Renju: joystick to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [10:0] joy1, joy2,   // right, left, down, up, stone, start 1, start 2, coin 1, coin 2, service, pause
	input             upright,      // Cabinet switch: both players use either stick

	output      [7:0] in0,          // active high
	output      [7:0] in1,
	output            pause
);

wire [10:0] any = joy1 | joy2;
wire [10:0] p1  = upright ? any : joy1;
wire [10:0] p2  = upright ? any : joy2;

assign in0   = {p2[0], p2[1], p2[2], p2[3], p1[0], p1[1], p1[2], p1[3]};
assign in1   = {any[8], any[7], any[9], upright, any[6], any[5], p2[4], p1[4]};
assign pause = any[10];

endmodule
