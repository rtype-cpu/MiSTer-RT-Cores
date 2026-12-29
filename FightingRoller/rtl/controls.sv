//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The players take turns, so every connected control works for both. Only the
//  coins differ: controller 1 uses coin slot A, controller 2 slot B.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [10:0] joy_0,        // right, left, down, up, jump, punch, start 1, start 2, coin, service, pause
	input      [10:0] joy_1,
	input       [7:0] dsw3,         // 0 test mode, 1 and 2 two switches of unknown use

	output      [7:0] in_system,
	output      [7:0] in_p1,
	output      [7:0] in_p2,
	output            pause
);

wire [10:0] joy = joy_0 | joy_1;

assign pause     = joy[10];
assign in_system = {dsw3[2], dsw3[0], joy[7], joy[6], dsw3[1], joy[9], joy_1[8], joy_0[8]};
assign in_p1     = {2'd0, joy[5:4], joy[2], joy[3], joy[0], joy[1]};
assign in_p2     = in_p1;

endmodule
