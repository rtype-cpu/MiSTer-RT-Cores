//============================================================================
//  Turns MiSTer controls into the input ports of the game
//
//  In an upright cabinet both players share one stick: every connected control
//  works. In a table cabinet player 2 has the second one.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             upright,
	input      [10:0] joy0,         // right, left, down, up, 2 buttons, start 1, start 2, coin, service, pause
	input      [10:0] joy1,

	output      [7:0] in_p1,        // active high
	output      [7:0] in_p2,
	output            service,
	output            pause
);

wire [10:0] any = joy0 | joy1;
wire [10:0] a   = upright ? any : joy0;

// left, right, down, up, start, button 2, button 1, coin
assign in_p1   = {a[1], a[0], a[2], a[3], any[6], a[5], a[4], joy0[8]};
assign in_p2   = {joy1[1], joy1[0], joy1[2], joy1[3], any[7], joy1[5], joy1[4], joy1[8]};
assign service = any[9];
assign pause   = any[10];

endmodule
