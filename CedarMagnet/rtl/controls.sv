//============================================================================
//  Turns MiSTer controls into the input ports
//
//  War Mission is for two players at once, each with a stick. In A Day In Space
//  the players take turns: the program reads the first stick for both in an
//  upright cabinet and the second one for player 2 in a table. There (one_stick)
//  both controllers are wired to both sets, so either one works for either player.
//
//  Every press of a coin button gives one pulse of 0.1 second. The board has
//  two coin slots and no coin lockout and no tilt switch.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter PULSE = 4_000_000)
(
	input             clk,
	input             reset,
	input             hold,        // the board stands still
	input             one_stick,
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	input             osd_test,    // the test button in the menu
	input             osd_setup,   // with a restart: hold the test button until the program looks at it
	input             test_rd,     // the program looks at the test button
	output      [7:0] in_p1, in_p2, // active low
	output            coin1, coin2,
	output            test,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4-6 buttons, 7 start 1, 8 start 2, 9 coin 1, 10 coin 2, 11 pause, 12 test
wire [15:0] j  = joy_0 | joy_1;
wire [15:0] p1 = one_stick ? j : joy_0;
wire [15:0] p2 = one_stick ? j : joy_1;

assign in_p1 = ~{j[7], p1[6:4], p1[1], p1[2], p1[0], p1[3]};
assign in_p2 = ~{j[8], p2[6:4], p2[1], p2[2], p2[0], p2[3]};
assign pause = j[11];

wire test_p;
press #(PULSE) c1 (.clk(clk), .reset(reset), .hold(hold), .in(j[9]),  .out(coin1));
press #(PULSE) c2 (.clk(clk), .reset(reset), .hold(hold), .in(j[10]), .out(coin2));
press #(PULSE*3) tb  (.clk(clk), .reset(reset), .hold(hold), .in(j[12] | osd_test), .out(test_p));

// After loading, the program looks at the test button just once. Held there, it opens the input test.
reg       held = 0, seen = 0;
reg [2:0] more = 0;
reg [19:0] t20 = 0;
always @(posedge clk) begin
	t20 <= t20 + 1'd1;
	if (osd_setup) begin held <= 1; seen <= 0; more <= 0; end
	else if (held & test_rd & ~reset & ~seen) begin seen <= 1; t20 <= 0; end
	else if (seen & ~hold & (&t20)) begin more <= more + 1'd1; if (&more) begin held <= 0; seen <= 0; end end
end
assign test = test_p | held;

endmodule

module press #(parameter PULSE = 4_000_000)
(
	input      clk, reset, hold, in,
	output reg out
);
reg [23:0] cnt = 0;
reg  [1:0] s = 0;
initial out = 0;
always @(posedge clk) begin
	s <= {s[0], in};
	if (cnt != 0 & ~hold) cnt <= cnt - 1'd1;
	if (s == 2'b01 & cnt == 0) cnt <= 24'(PULSE);
	out <= cnt != 0;
	if (reset) cnt <= 0;
end
endmodule
