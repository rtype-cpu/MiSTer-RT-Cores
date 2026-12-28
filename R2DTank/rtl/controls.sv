//============================================================================
//  Turns MiSTer controls into the input ports
//
//  At an upright cabinet both players use the same stick, so both MiSTer
//  controls work for both. At a table the second control is player 2.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [11:0] joy0, joy1, // right, left, down, up, fire, start 1, start 2, coin 1, coin 2, service, pause
	input             table_cab,

	output      [6:0] in0,
	output      [7:0] in1,
	output            pause
);

wire [11:0] both = joy0 | joy1;
wire [11:0] p1   = table_cab ? joy0 : both;
wire [11:0] p2   = table_cab ? joy1 : 12'd0;

assign in0   = {both[6], both[5], p2[4], p1[4], both[9], both[8], both[7]};
assign in1   = {p1[2], p1[3], p2[3], p2[2], p1[0], p1[1], p2[1], p2[0]};
assign pause = both[10];

endmodule
