//============================================================================
//  Turns MiSTer controls into the input ports of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,        // once a picture while the program runs
	input      [11:0] joy_0,        // right, left, down, up, buttons 1-3, start 1, start 2, coin, service, pause
	input      [11:0] joy_1,

	output      [7:0] in_p1,        // low = pressed
	output      [7:0] in_p2,
	output      [7:0] in_sys,
	output            pause
);

assign in_p1 = ~{1'b0, joy_0[6:4], joy_0[0], joy_0[1], joy_0[2], joy_0[3]};
assign in_p2 = ~{1'b0, joy_1[6:4], joy_1[0], joy_1[1], joy_1[2], joy_1[3]};

// 0 coin 1, 3 service, 4 coin 2, 5 and 6 the start buttons
wire [11:0] any = joy_0 | joy_1;
wire        coin_1, coin_2, service;
coins coins_1(.clk(clk), .reset(reset), .frame(frame), .button(joy_0[9]), .coin(coin_1));
coins coins_2(.clk(clk), .reset(reset), .frame(frame), .button(joy_1[9]), .coin(coin_2));
coins coins_s(.clk(clk), .reset(reset), .frame(frame), .button(any[10]), .coin(service));
assign in_sys = ~{1'b0, any[8], any[7], coin_2, service, 2'b00, coin_1};
assign pause  = any[11];

endmodule
