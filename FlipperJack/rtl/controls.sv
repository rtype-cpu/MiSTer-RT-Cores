//============================================================================
//  Turns MiSTer controls into the input ports
//
//  The players take turns. In a cocktail cabinet each one has buttons, in an
//  upright cabinet both use the same ones, so every connected control works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             cocktail,
	input             stick,   // added: stick down is Shoot, stick up is Shake; the board has no stick
	input      [11:0] joy_0,   // 2 down, 3 up, 4 left flipper, right flipper, shoot, shake, start 1, start 2, coin, 11 pause
	input      [11:0] joy_1,

	output      [7:0] p1,      // active low
	output      [7:0] p2,
	output            coin,
	output            pause
);

wire [11:0] in_0 = joy_0 | {4'd0, stick & joy_0[3], stick & joy_0[2], 6'd0};
wire [11:0] in_1 = joy_1 | {4'd0, stick & joy_1[3], stick & joy_1[2], 6'd0};
wire [11:0] any = in_0 | in_1;
wire [11:0] one = cocktail ? in_0 : any;
wire [11:0] two = cocktail ? in_1 : 12'd0;

assign p1    = ~{3'd0, any[8], one[5], one[7], one[4], one[6]};
assign p2    = ~{3'd0, any[9], two[5], two[7], two[4], two[6]};
assign coin  = any[10];
assign pause = any[11];

endmodule
