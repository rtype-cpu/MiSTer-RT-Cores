//============================================================================
//  MiSTer controls for the panels of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter MS = 48000)
(
	input             clk,
	input             reset,
	input             pause,
	input             lasso,
	input             upright,        // both players use the panel of player 1
	input      [31:0] joy_0, joy_1,   // 0 right, 1 left, 2 down, 3 up, 4 and 5 buttons, 6 start, 7 coin 1, 8 start 2, 9 coin 2, 10 pause
	output      [5:0] p1, p2,         // bit 0: right, left, up, down, and two buttons as the board has them
	output      [1:0] coin,
	output reg  [1:0] start,
	output            pause_btn
);

wire [31:0] j = joy_0 | joy_1;
assign pause_btn = j[10];

// Lasso has a stick for four directions
wire [3:0] s0, s1;
four_way four_0 (.clk(clk), .on(lasso), .in(joy_0[3:0]), .out(s0));
four_way four_1 (.clk(clk), .on(lasso), .in(joy_1[3:0]), .out(s1));

// Pinbo has its first button at bit 5, Lasso at bit 4
wire [1:0] b0 = lasso ? joy_0[5:4] : {joy_0[4], joy_0[5]};
wire [1:0] b1 = lasso ? joy_1[5:4] : {joy_1[4], joy_1[5]};
reg  [5:0] q0, q1;
always @(posedge clk) begin
	q0 <= {b0, s0[2], s0[3], s0[1], s0[0]};
	q1 <= {b1, s1[2], s1[3], s1[1], s1[0]};
	start <= {joy_1[6] | j[8], joy_0[6]};
end
assign p1 = q0 | (upright ? q1 : 6'd0);
assign p2 = q1;

reg [1:0] coin_btn;
always @(posedge clk) coin_btn <= {j[9], j[7]};
coin_pulse #(.MS(MS)) coin_pulse (.clk(clk), .reset(reset), .pause(pause), .press(coin_btn), .coin(coin));

endmodule

// Of two directions at once only the one that was pressed last counts
module four_way
(
	input            clk,
	input            on,
	input      [3:0] in,              // right, left, down, up
	output reg [3:0] out
);

reg [3:0] old = 0;
reg       vert = 0;                   // the last one was up or down
always @(posedge clk) begin
	old <= in;
	if      (in[3:2] & ~old[3:2]) vert <= 1;
	else if (in[1:0] & ~old[1:0]) vert <= 0;
	out <= in;
	if (on && in[3:2] != 0 && in[1:0] != 0) out <= vert ? {in[3:2], 2'b00} : {2'b00, in[1:0]};
end

endmodule
