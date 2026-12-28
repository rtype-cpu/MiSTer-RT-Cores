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
	input      [15:0] joy_0,       // 4 left flipper, 5 right flipper, 6 left shake, 7 right shake,
	input      [15:0] joy_1,       // 8 start 1, 9 start 2, 10 coin 1, 11 coin 2, 12 pause
	output reg  [7:0] in_p1,       // d400
	output reg  [7:0] in_p2,       // d402
	output reg  [7:0] in_sys,      // d404
	output      [7:0] in_coin,     // port 30 of the sound processor
	output            pause
);

always @(posedge clk) begin
	in_p1  <= ~{4'd0, joy_0[7:4]};
	in_p2  <= ~{4'd0, joy_1[7:4]};
	// The Start and Coin buttons of the second pad are those of player 2
	in_sys <= ~{3'd0, joy_0[9] | joy_1[9] | joy_1[8], joy_0[8], 3'd0};
end

// The game takes a coin switch that stays closed too long as a broken coin
// slot: it stops with COIN ERROR until it is switched off. So each
// press gives one short pulse, no matter how long the button is held.
wire [1:0] coin;
coin_pulse c1 (.clk(clk), .reset(reset), .run(run), .in(joy_0[10]), .out(coin[0]));
coin_pulse c2 (.clk(clk), .reset(reset), .run(run), .in(joy_0[11] | joy_1[11] | joy_1[10]), .out(coin[1]));

assign in_coin = {6'd0, coin};
assign pause   = joy_0[12] | joy_1[12];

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
`ifdef SIM24
	if (start) cnt <= 23'h3FFFFF;
`else
	if (start) cnt <= '1;
`endif
	else if (run && cnt != 0) cnt <= cnt - 1'd1;
`ifdef SIM24
	out  <= cnt[21];
`else
	out  <= cnt[22];
`endif
	if (reset) begin todo <= 0; cnt <= 0; out <= 0; old <= in; end
end
endmodule
