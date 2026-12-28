//============================================================================
//  Swinging Singles: controllers to input port
//
//  The board has an encoder: stick, button and start give one number of 3 bits.
//  Bit 1 is a second coin switch, active high. It is not connected: the program
//  handles it inside its interrupt, puts a text on the screen there and waits
//  for the next interrupt, which never comes. The game freezes. MAME says that
//  this bit "must be low".
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	// stick right, left, down, up, then button, start 1, start 2, coin, pause
	input       [8:0] joy1, joy2,
	input             second,          // the picture is turned for player 2 of a cocktail cabinet

	output reg  [7:0] in = 8'h1D,      // port 1C
	output reg        pause = 0
);

wire [8:0] any = joy1 | joy2;
wire [8:0] j   = second ? joy2 : any;

wire [2:0] code = j[4]   ? 3'd0 :      // button
                  j[0]   ? 3'd1 :      // right
                  j[2]   ? 3'd2 :      // down
                  j[1]   ? 3'd3 :      // left
                  j[3]   ? 3'd4 :      // up
                  any[5] ? 3'd5 :      // start 1
                  any[6] ? 3'd6 : 3'd7;// start 2

always @(posedge clk) begin
	in    <= {3'b000, code, 1'b0, ~any[7]};
	pause <= any[8];
end

endmodule
