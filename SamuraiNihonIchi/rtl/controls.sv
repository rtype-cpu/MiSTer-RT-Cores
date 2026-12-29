//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The players take turns, so every connected control works for both. In VS
//  Gong Fight controller 1 is player 1 and controller 2 is player 2.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,          // 48 MHz
	input             paused,
	input             versus,
	input      [11:0] joy_0,        // right, left, down, up, 2 buttons, start 1, start 2, coin, service, pause, coin 2
	input      [11:0] joy_1,

	output      [7:0] in_system,
	output      [7:0] in_p1,
	output      [7:0] in_p2,
	output            pause
);

wire [11:0] joy = joy_0 | joy_1;
wire [11:0] j1  = versus ? joy_0 : joy;
wire [11:0] j2  = versus ? joy_1 : joy;

// Mission 660 counts a coin only if it sees it in two pictures. A coin switch is
// closed long enough for that, a tap on a button may not be: so a press lasts
// at least 60 ms of the game.
wire  [2:0] pressed = {joy[9], joy[11], joy[8]};
wire  [2:0] coins;
reg   [2:0] old = 0;
reg  [21:0] left[3];
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : coin
	initial left[i] = 0;
	assign coins[i] = pressed[i] | (left[i] != 0);
	always @(posedge clk) begin
		old[i] <= pressed[i];
		if (pressed[i] & ~old[i])         left[i] <= 22'd2880000;
		else if (left[i] != 0 && !paused) left[i] <= left[i] - 1'd1;
	end
end endgenerate

assign pause     = joy[10];
assign in_system = {2'd0, joy[7], joy[6], 1'b0, coins};
assign in_p1     = {2'd0, j1[5:4], j1[2], j1[3], j1[1:0]};
assign in_p2     = {2'd0, j2[5:4], j2[2], j2[3], j2[1:0]};

endmodule
