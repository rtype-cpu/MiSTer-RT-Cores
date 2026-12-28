//============================================================================
//  Turns MiSTer controls into the input ports of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             table_cab,    // player 2 has an own side
	input      [12:0] joy1, joy2,   // right, left, down, up, fire, turret, start 1, start 2, coin 1, coin 2, pause, coin 3, coin 4

	output      [7:0] in_joy1,      // port E800, active low
	output      [7:0] in_joy2,      // port E804, active low
	output      [7:0] in_system,    // port E801, active low
	output            pause
);

function [5:0] stick(input [5:0] j);
	stick = {j[5], j[4], j[1], j[0], j[2], j[3]};
endfunction

// Players take turns with the same stick of an upright cabinet, so both
// controllers work there.
wire [12:0] any = joy1 | joy2;
assign in_joy1   = {1'b1, ~table_cab, ~stick(table_cab ? joy1[5:0] : any[5:0])};
assign in_joy2   = {2'b11, ~stick(joy2[5:0])};
assign in_system = {2'b11, ~any[7], ~any[6], ~any[12], ~any[11], ~any[9], ~any[8]};
assign pause     = any[10];

endmodule
