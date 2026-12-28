//============================================================================
//  Turns MiSTer controls into the input ports
//
//  Players take turns, so every connected control works for both.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [12:0] joy,          // right, left, down, up, run, jump, run, start 1, start 2, coin 1, coin 2, service, pause

	output      [7:0] in_joy,       // ports F800 and F801, active high
	output      [7:0] in_system,    // port F802, active high
	output            pause
);

assign in_joy    = {1'b0, joy[6], joy[5], joy[4], joy[2], joy[3], joy[1], joy[0]};
assign in_system = {2'b00, joy[8], joy[7], 1'b0, joy[11], joy[10], joy[9]};
assign pause     = joy[12];

endmodule
