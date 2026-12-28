//============================================================================
//  Turns MiSTer controls into the input ports
//
//  Two players with a stick and two buttons each. The board has no start
//  buttons, no tilt input and no coin lockout.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy_0, joy_1,
	input             test,         // menu
	output      [7:0] in_sys, in_p1, in_p2,
	output            pause
);

// 0-3 right, left, down, up, 4 button 1, 5 button 2, 6 coin 1, 7 coin 2, 8 service, 9 pause
wire [15:0] j = joy_0 | joy_1;

assign in_p1  = ~{2'b00, joy_0[3], joy_0[2], joy_0[1], joy_0[0], joy_0[4], joy_0[5]};
assign in_p2  = ~{2'b00, joy_1[3], joy_1[2], joy_1[1], joy_1[0], joy_1[4], joy_1[5]};
assign in_sys = ~{j[7], j[6], 1'b0, j[8] | test, 4'b0000};
assign pause  = j[9];

endmodule
