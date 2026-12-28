//============================================================================
//  Turns MiSTer controls into the two input ports, active low
//
//  A table cabinet of Space Force has a second set of controls for player 2.
//  All others have one set for both: there every connected control works (added).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             table_cab,    // second set of controls is wired
	input      [11:0] joy1,         // right, left, down, up, button 1, 2, start 1, 2, coin 1, 2, service, pause
	input      [11:0] joy2,

	output      [7:0] in_p1,        // port 7001
	output      [7:0] in_p2,        // port 7002, bit 6 is made by the board
	output            pause
);

wire [11:0] any = joy1 | joy2;
wire [11:0] one = table_cab ? joy1 : any;

assign in_p1 = ~{one[1], any[6], any[7], one[5], any[9], any[8], one[4], one[0]};
assign in_p2 = ~{table_cab & joy2[1], 2'b00, table_cab & joy2[5], any[10], 1'b0, table_cab & joy2[4], table_cab & joy2[0]};
assign pause = any[11];

endmodule
