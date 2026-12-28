//============================================================================
//  Turns MiSTer controls into the game's input ports
//
//  Players take turns, so every connected control works for both: the
//  program reads the second player's port only on a cocktail table.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,        // one clock in every picture of the game, none in Pause

	input      [10:0] joy_0,        // right, left, down, up, hand left, right, start 1, start 2, coin, service, pause
	input      [10:0] joy_1,

	output      [7:0] in_system,
	output      [7:0] in_p1,
	output      [7:0] in_p2,
	output            pause
);

wire [10:0] joy = joy_0 | joy_1;
assign pause     = joy[10];
wire coin, service;
coin_pulse coin_pulse    (.clk(clk), .reset(reset), .frame(frame), .button(joy[8]), .pulse(coin));
coin_pulse service_pulse (.clk(clk), .reset(reset), .frame(frame), .button(joy[9]), .pulse(service));
assign in_system = ~{3'd0, joy[7], joy[6], service, 1'b0, coin};
assign in_p1     = ~{2'd0, joy[5], joy[4], joy[0], joy[1], joy[2], joy[3]};
assign in_p2     = in_p1;

endmodule

// A coin switch closes for a certain time, a button for any time. The program
// misses a coin that is there for one picture only, and all of them in Pause.
// So every press, short or long, becomes one coin of 4 pictures with at least 4
// pictures between two. Up to 15 presses wait for their turn.
module coin_pulse
(
	input  clk,
	input  reset,
	input  frame,
	input  button,
	output pulse
);

reg       old = 0;
reg [3:0] waiting = 0;
reg [2:0] left = 0;                // 7 to 4: coin, 3 to 0: gap
wire      press = button & ~old;
wire      start = frame && left == 0 && waiting != 0;
assign    pulse = left[2];
always @(posedge clk) begin
	old <= button;
	if (frame) left <= start ? 3'd7 : left != 0 ? left - 1'd1 : 3'd0;
	if (press & ~start & ~&waiting) waiting <= waiting + 1'd1;
	if (start & ~press) waiting <= waiting - 1'd1;
	if (reset) begin waiting <= 0; left <= 0; end
end

endmodule
