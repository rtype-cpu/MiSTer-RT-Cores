//============================================================================
//  Dynamic Trial 7: pads to the switches of the board, all active high
//
//  Pad: 0 right, 1 left, 2 down, 3 up, 4 to 6 buttons 1 to 3, 7 start, 8 coin,
//  9 second coin slot, 10 service coin, 11 tilt, 12 test switch, 13 pause.
//  A press of a coin button, however short, holds its line for at least six pictures of the running game, and presses made
//  in a pause or too quickly one after the other wait for their turn. So the program sees each of them once.
//  Each player has a coin unit with two slots, as the board reads them.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input      [31:0] joy0, joy1,
	input             test_menu,
	input             frame,         // one clock in each picture while the game runs
	output      [7:0] in1, in2, sys, sys2,
	output reg        paused
);
wire [31:0] joy = joy0 | joy1;
reg         test_old, pause_old, test_sw;
always @(posedge clk) begin
	test_old <= joy[12]; pause_old <= joy[13];
	if (joy[12] & ~test_old)  test_sw <= ~test_sw;          // the board has a switch, not a button
	if (joy[13] & ~pause_old) paused <= ~paused;
	if (reset) begin test_sw <= 0; paused <= 0; end
end
// 0 to 2: coin, second slot, service of player 1; 3 to 5: of player 2
wire  [5:0] key = {joy1[10:8], joy0[10:8]};
wire  [5:0] coin;
genvar i;
generate for (i = 0; i < 6; i = i + 1) begin : c
	reg       old, on;
	reg [2:0] t;                     // pictures left of this press or of the gap after it
	reg [3:0] n;                     // presses that wait
	wire      hit = key[i] & ~old, go = frame && t == 0 && ~on && n != 0;
	always @(posedge clk) begin
		old <= key[i];
		n <= n + (hit & ~(&n)) - go;
		if (go) begin on <= 1; t <= 3'd6; end
		else if (frame) begin
			if (t != 0) t <= t - 1'd1;
			else if (on & (~key[i] | n != 0)) begin on <= 0; t <= 3'd5; end
		end
		if (reset) begin on <= 0; t <= 0; n <= 0; old <= 1; end
	end
	assign coin[i] = on;
end endgenerate
assign in1  = {joy0[7], joy0[6:4], joy0[0], joy0[1], joy0[2], joy0[3]};
assign in2  = {joy1[7], joy1[6:4], joy1[0], joy1[1], joy1[2], joy1[3]};
assign sys  = {test_sw ^ test_menu, joy0[11], 1'b0, coin[2], 1'b0, coin[1], 1'b0, coin[0]};
assign sys2 = {1'b0,                joy1[11], 1'b0, coin[5], 1'b0, coin[4], 1'b0, coin[3]};
endmodule
