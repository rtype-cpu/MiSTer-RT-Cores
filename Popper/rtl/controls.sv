//============================================================================
//  Turns MiSTer controls into the input ports
//
//  Players take turns, so every connected control works for both.
//
//  The program takes a coin only when the switch closes for 2 to 11 pictures, as
//  a falling coin does. A held button would be refused, so every press gives one
//  pulse of 6 pictures, and the next one comes 4 pictures later at the earliest.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,          // 49.152 MHz
	input             stop,         // the game is paused: keep a coin for later
	input      [10:0] joy,          // right, left, down, up, button, start 1, start 2, coin, service, pause, coin 2

	output      [7:0] in0,          // active high, two bits each: player 1 and 2
	output      [7:0] in1,
	output            pause
);

wire right, left, down, up, button, start1, start2, coin, coin2, service;
assign {coin2, pause, service, coin, start2, start1, button, up, down, left, right} = joy;

assign in0 = {up, 1'b0, up, service, down, coin_pulse[1], down, coin_pulse[0]};
assign in1 = {left, start2, left, start1, right, button, right, button};

localparam PICTURE = 811008;       // clocks

wire  [1:0] coin_in = {coin2, coin};
reg   [1:0] coin_old = 0, coin_pulse = 0;
reg  [22:0] coin_time[2] = '{0, 0};
always @(posedge clk) begin
	coin_old <= coin_in;
	for (int i = 0; i < 2; i++) begin
		coin_pulse[i] <= (coin_time[i] > 4 * PICTURE);
		if (coin_time[i] != 0) begin
			if (~stop) coin_time[i] <= coin_time[i] - 1'd1;
		end
		else if (coin_in[i] & ~coin_old[i]) coin_time[i] <= 23'(10 * PICTURE);
	end
end

endmodule
