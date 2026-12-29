//============================================================================
//  Space Cyclone: joystick to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input       [9:0] joy1, joy2,   // right, left, down, up, fire, start 1, start 2, coin, tilt, pause
	input             upright,      // Cabinet switch: both players use the controls of player 1

	output      [7:0] in0,          // port 1, active high
	output      [7:0] in1,          // port 2, active high, bit 0 comes from the board
	output            pause
);

wire [9:0] any = joy1 | joy2;
wire [9:0] p1  = upright ? any : joy1;

assign in0   = {p1[1], p1[0], p1[4], any[7], any[5], any[6], any[8], 1'b0};
assign in1   = upright ? 8'h00 : {joy2[1], joy2[0], joy2[4], 5'd0};
assign pause = any[9];

endmodule
