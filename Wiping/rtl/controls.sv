//============================================================================
//  Turns MiSTer controls and switches into the input ports of each game
//
//  The players take turns, so every connected control works for the player
//  whose turn it is, also on the second side of a cocktail cabinet.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input       [1:0] game,         // as in wiping_board
	input      [10:0] joy,          // coin 2, pause, coin, start 2, start 1, button 2, button 1, up, down, left, right
	input       [7:0] sw1,
	input       [7:0] sw2,

	output reg [63:0] ports         // port 7 ... port 0
);

wire right = joy[0], left = joy[1], down = joy[2], up = joy[3], b1 = joy[4], b2 = joy[5];
wire start1 = joy[6], start2 = joy[7], coin = joy[8], coin2 = joy[10];

wire [7:0] stick_w = {3'd0, b1, left, right, down, up};
wire [7:0] stick_f = {2'd0, b2, b1, right, left, down, up};

always @(*) case (game)
	// sw1 is the switch block, sw2 has the cabinet, test and bonus switches; the second coin slot changes two bits
	2'd0:    ports = {sw1, sw2[7:5], start2, start1, ~coin2, ~coin, ~coin2, 32'd0, stick_w, stick_w};
	// coinage is bits 0 and 2 on the board with the cabinet switch in between, an .mra needs them together
	2'd1:    ports = {32'hFFFFFFFF, sw2[7:3], sw2[1], sw2[2], sw2[0], sw1, coin, start2, start1, 3'd0, b1, b1, stick_w[3:0], stick_w[3:0]};
	default: ports = {32'd0, ~sw2, ~sw1, start2, start1, stick_f[5:0], 1'b0, coin, stick_f[5:0]};
endcase

endmodule
