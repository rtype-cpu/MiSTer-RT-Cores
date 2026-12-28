//============================================================================
//  Turns MiSTer controls into the input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================
module controls
(
	input             clk,
	input             reset,
	input             run,         // 0 while the game is paused
	input      [15:0] joy_0,       // 0 right, 1 left, 2 down, 3 up, 4 button 1, 5 button 2,
	input      [15:0] joy_1,       // 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 service, 11 pause
	output reg  [7:0] in_p1,       // c000
	output reg  [7:0] in_p2,       // c001
	output reg  [7:0] in_sys,      // c002
	output      [7:0] in_coin,     // 4013 of the sound processor
	output            pause
);

wire       service;
always @(posedge clk) begin
	in_p1  <= ~{2'b00, joy_0[5], joy_0[4], joy_0[0], joy_0[1], joy_0[2], joy_0[3]};
	in_p2  <= ~{2'b00, joy_1[5], joy_1[4], joy_1[0], joy_1[1], joy_1[2], joy_1[3]};
	// The Start and Coin buttons of the second pad are those of player 2
	in_sys <= ~{2'b00, joy_0[7] | joy_1[7] | joy_1[6], joy_0[6], 1'b0, service, 2'b00};
end

// The game takes a coin switch that stays closed for half a second as a
// broken coin slot: it stops with COIN ERROR until it is switched off. So each
// press gives one short pulse, no matter how long the button is held.
wire [1:0] coin;
coin_pulse c1 (.clk(clk), .reset(reset), .run(run), .in(joy_0[8]), .out(coin[0]));
coin_pulse c2 (.clk(clk), .reset(reset), .run(run), .in(joy_0[9] | joy_1[9] | joy_1[8]), .out(coin[1]));
coin_pulse c3 (.clk(clk), .reset(reset), .run(run), .in(joy_0[10] | joy_1[10]), .out(service));

assign in_coin = {6'b111111, coin};
assign pause   = joy_0[11] | joy_1[11];

endmodule

// One pulse of 87 ms per press, at least 87 ms apart. Up to 7 presses wait.
module coin_pulse (input clk, reset, run, in, output reg out = 0);
reg        old = 0;
reg  [2:0] todo = 0;
reg [22:0] cnt = 0;
wire       press = in & ~old;
wire       start = run && (cnt == 0) && (todo != 0);
always @(posedge clk) begin
	old  <= in;
	todo <= todo + (press && todo != 3'd7) - start;
	if (start) cnt <= '1;
	else if (run && cnt != 0) cnt <= cnt - 1'd1;
	out  <= cnt[22];
	if (reset) begin todo <= 0; cnt <= 0; out <= 0; old <= in; end
end
endmodule
