//============================================================================
//  The input ports of Chanbara. Every bit is low while its switch is closed.
//
//  Each player has two sticks with four directions: the left one moves, the right one
//  swings the sword. The right one can be four buttons or the second stick of a gamepad.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input      [12:0] joy1, joy2,     // right, left, down, up, sword up, down, left, right, start 1, start 2, coin, pause, service
	input      [15:0] stick1, stick2, // second stick of a gamepad: Y, X, both signed

	output      [6:0] in_sys,
	output      [7:0] in_p1, in_p2,
	output reg        paused
);

// right, left, down, up of a stick that is pushed at least half way
function [3:0] pushed(input [15:0] s);
	pushed = {$signed(s[15:8]) < -8'sd64, $signed(s[15:8]) > 8'sd64, $signed(s[7:0]) < -8'sd64, $signed(s[7:0]) > 8'sd64};
endfunction

wire [3:0] move1, move2, sword1, sword2;                     // up, down, left, right
four_way m1(clk, joy1[3:0], move1);
four_way m2(clk, joy2[3:0], move2);
four_way s1(clk, {joy1[4], joy1[5], joy1[6], joy1[7]} | pushed(stick1), sword1);
four_way s2(clk, {joy2[4], joy2[5], joy2[6], joy2[7]} | pushed(stick2), sword2);

// on the port: right, left, up, down
function [3:0] port(input [3:0] d);
	port = ~{d[0], d[1], d[3], d[2]};
endfunction
assign in_p1 = {port(move1), port(sword1)};
assign in_p2 = {port(move2), port(sword2)};

wire start1 = joy1[8];
wire start2 = joy1[9] | joy2[8] | joy2[9];
assign in_sys = ~{joy1[12] | joy2[12], joy2[10], joy1[10], 2'b00, start2, start1};

reg pause_l;
always @(posedge clk) begin
	pause_l <= joy1[11] | joy2[11];
	if ((joy1[11] | joy2[11]) & ~pause_l) paused <= ~paused;
	if (reset) paused <= 0;
end

endmodule

// A stick with a four-way gate cannot stand between two directions. If a gamepad does, the
// direction it came from stays.
module four_way
(
	input            clk,
	input      [3:0] d,               // up, down, left, right
	output reg [3:0] q
);
reg across = 0;
wire x = |d[1:0], y = |d[3:2];
always @(posedge clk) begin
	if (x ^ y) across <= x;
	q <= (x & y) ? (across ? {2'b00, d[1:0]} : {d[3:2], 2'b00}) : d;
end
endmodule
