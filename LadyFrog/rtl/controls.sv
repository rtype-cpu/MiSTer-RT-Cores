//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The program looks at one stick, one button, one coin switch and two start
//  buttons only, for both players. Both controllers are wired to all of them.
//  The board has no second coin slot, coin lockout, service or tilt input.
//
//  The programs look at the coin switch once in every picture and then stand
//  still until it is let go. So each press becomes one pulse of 4 pictures with
//  4 pictures behind it, however short or long it was. Presses during a pause
//  or in a quick row wait for their turn.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,       // one clock for every picture that the game runs
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p,        // d804
	output      [7:0] in_sys,      // d806
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button, 5 start 1, 6 start 2, 7 coin, 8 pause
wire [15:0] j = joy_0 | joy_1;

reg  [1:0] coin_old = 0;
reg  [3:0] coins = 0;                 // presses that wait
reg  [2:0] phase = 0;                 // 7-4 pulse, 3-0 behind it
reg        coin = 0;
wire [1:0] press = {joy_1[7], joy_0[7]} & ~coin_old;
wire       take  = frame && phase == 0 && coins != 0;
wire [4:0] sum   = coins + {4'd0, press[0]} + {4'd0, press[1]} - {4'd0, take};
always @(posedge clk) begin
	coin_old <= {joy_1[7], joy_0[7]};
	coins    <= sum[4] ? 4'd15 : sum[3:0];
	if (frame) begin
		if (phase != 0) phase <= phase - 1'd1;
		if (take)       begin phase <= 3'd7; coin <= 1; end
		if (phase == 3'd4) coin <= 0;
	end
	if (reset) begin coins <= 0; phase <= 0; coin <= 0; end
end

// all inputs are low when pressed
assign in_p   = ~{2'b00, j[2], j[3], j[0], j[1], 2'b00};
assign in_sys = ~{4'b0000, j[4], j[6], j[5], coin};
assign pause  = j[8];

endmodule
