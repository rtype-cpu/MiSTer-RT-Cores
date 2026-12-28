//============================================================================
//  Turns MiSTer controls into the input ports
//
//  Players take turns with the same port, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [10:0] joy,          // right, left, down, up, accelerate, jump, start 1, start 2, coin, service, pause

	output      [7:0] in_joy,       // port A000, active high
	output      [7:0] in_system,    // port A800, coin and service are active low
	output            pause
);

wire       start1, start2, coin, service;
assign {pause, service, coin, start2, start1} = joy[10:6];

assign in_joy    = {2'b00, joy[5], joy[4], joy[3], joy[2], joy[0], joy[1]};
assign in_system = {4'd0, start2, start1, ~service, ~coin};

endmodule
