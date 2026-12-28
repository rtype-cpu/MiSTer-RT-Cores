//============================================================================
//  Turns MiSTer controls into the input ports of each game
//
//  Two can play Chinese Hero at the same time, controller 1 is player 1.
//  In Dynamic Ski the players take turns, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             ski,
	input      [13:0] joy_0,        // right, left, down, up, buttons, start 1, start 2, coin 1, coin 2, service, pause
	input      [13:0] joy_1,

	output reg  [7:0] in_system,
	output reg  [7:0] in_p1,
	output reg  [7:0] in_p2,
	output reg        pause
);

wire [13:0] joy = joy_0 | joy_1;

always @(*) begin
	if (ski) begin
		pause     = joy[11];
		in_system = {3'd0, joy[7], joy[6], joy[10], joy[9], joy[8]};
		in_p1     = {2'd0, joy[5], joy[4], 2'd0, joy[0], joy[1]};
		in_p2     = in_p1;
	end
	else begin
		pause     = joy[13];
		in_system = {3'd0, joy[9], joy[8], joy[12], joy[11], joy[10]};
		in_p1     = {joy_0[7:4], joy_0[2], joy_0[3], joy_0[0], joy_0[1]};
		in_p2     = {joy_1[7:4], joy_1[2], joy_1[3], joy_1[0], joy_1[1]};
	end
end

endmodule
