//============================================================================
//  MiSTer controls -> inputs of the board, all active low
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter MS = 42954)            // clocks of a millisecond
(
	input             clk,
	input       [8:0] joy1, joy2,   // 0 right, 1 left, 2 down, 3 up, 4 start 1P, 5 start 2P, 6 coin 1, 7 coin 2, 8 pause
	input       [6:0] dsw,
	input       [5:0] spare,        // the inputs MAME lists as unknown: 2-0 player 1, 5-3 player 2
	output      [7:0] in_p1, in_p2, in_dsw,
	output            pause
);

wire [8:0] j = joy1 | joy2;
reg [15:0] msc = 0;
reg        ms = 0;
always @(posedge clk) begin
	ms  <= msc == MS - 1;
	msc <= msc == MS - 1 ? 16'd0 : msc + 1'd1;
end

// The board has one coin switch: both buttons work it, each press is one pulse of 60 ms
wire c1, c2;
one_pulse pulse1 (.clk(clk), .ms(ms), .in(j[6]), .out(c1));
one_pulse pulse2 (.clk(clk), .ms(ms), .in(j[7]), .out(c2));

assign in_p1  = {~joy1[3], ~joy1[2], ~joy1[1], ~joy1[0], spare[2:0], ~j[4]};
assign in_p2  = {~joy2[3], ~joy2[2], ~joy2[1], ~joy2[0], spare[5:3], ~j[5]};
assign in_dsw = {~(c1 | c2), dsw};
assign pause  = j[8];
endmodule

module one_pulse
(
	input      clk, ms, in,
	output reg out = 0
);
reg       old = 0;
reg [5:0] left = 0;
always @(posedge clk) if (ms) begin
	old <= in;
	if (in & ~old) left <= 6'd60;
	else if (left != 0) left <= left - 1'd1;
	out <= left != 0;
end
endmodule
