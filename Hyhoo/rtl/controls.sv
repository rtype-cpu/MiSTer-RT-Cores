//============================================================================
//  Turns MiSTer controls into the input ports
//
//  Four players with three answer buttons and a start button each.
//  The board has no tilt input and no coin lockout.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             leap,         // for tests: this clock counts for four
	input             paused,       // the game stands still
	input      [15:0] joy_0, joy_1, joy_2, joy_3,
	input             test,         // menu
	output      [7:0] in0, in1, in2, in_sys,
	output            pause
);

// 0-3 stick, 4 A, 5 B, 6 C, 7 start, 8 start of player 2, 9 coin 1, 10 coin 2,
// 11 pause, 12 service, 13 test, 14 memory reset
wire [15:0] j = joy_0 | joy_1 | joy_2 | joy_3;

assign in0    = ~{2'b00, joy_1[6:4], joy_0[6:4]};
assign in2    = ~{2'b00, joy_3[6:4], joy_2[6:4]};
assign in1    = ~{4'b0000, joy_3[7], joy_2[7], joy_1[7] | j[8], joy_0[7]};
wire coin1, coin2, service;
coin_button button_c1 (.clk(clk), .leap(leap), .paused(paused), .in(j[9]),  .out(coin1));
coin_button button_c2 (.clk(clk), .leap(leap), .paused(paused), .in(j[10]), .out(coin2));
coin_button button_sv (.clk(clk), .leap(leap), .paused(paused), .in(j[12]), .out(service));
assign in_sys = ~{coin2, 1'b0, coin1, j[13] | test, j[14], service, 2'b00};
assign pause  = j[11];

endmodule

// Hyhoo looks at its coin switch once in a picture and wants to see it closed twice, so a press of less than 34 ms can
// get lost. Here every press lasts for at least 0.08 seconds of the game, and so does the time between two presses.
// Presses that come sooner, or in a pause, wait for their turn (up to 15). A gap of less than 5 ms is contact bounce.
module coin_button (input clk, leap, paused, in, output reg out = 0);
localparam MIN = 22'd3200000;
wire [2:0] step = leap ? 3'd4 : 3'd1;
reg [21:0] left = 0;
reg [17:0] up = 0;                  // clocks until the button counts as let go
reg  [3:0] waiting = 0;
wire press = in & (up == 0);
wire go    = ~paused & (left == 0) & ~out & (waiting != 0);
always @(posedge clk) begin
	if (in) up <= 18'd200000;
	else if (up != 0) up <= up > step ? up - step : 18'd0;
	if (press & ~go) begin if (waiting != 15) waiting <= waiting + 1'd1; end
	else if (go & ~press) waiting <= waiting - 1'd1;
	if (~paused) begin
		if (left != 0) left <= left > step ? left - step : 22'd0;
		else if (go)                          begin out <= 1; left <= MIN; end
		else if (out & ~(in & waiting == 0))  begin out <= 0; left <= MIN; end
	end
end
endmodule
