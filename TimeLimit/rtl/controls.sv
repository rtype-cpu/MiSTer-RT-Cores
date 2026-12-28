//============================================================================
//  Turns MiSTer controls into the input ports of each game
//
//  Players take turns with the same port, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             progress,     // 0 Time Limit (1 button), 1 Progress (3 buttons)
	input      [11:0] joy,          // right, left, down, up, buttons, start 1, start 2, coin, service, pause

	output      [7:0] in_joy,       // port A000, active high
	output      [7:0] in_system,    // port A800, coin and service are active low
	output            pause
);

wire [2:0] button;
wire       start1, start2, coin, service;
assign button = progress ? joy[6:4] : {2'b00, joy[4]};
assign {pause, service, coin, start2, start1} = progress ? joy[11:7] : joy[9:5];

assign in_joy    = {button[2], 1'b0, button[1:0], joy[3], joy[2], joy[0], joy[1]};
assign in_system = {4'd0, start2, start1, ~service, ~coin};

endmodule
