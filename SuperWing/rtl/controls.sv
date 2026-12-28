//============================================================================
//  Super Wing: joysticks to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls #(parameter [22:0] PULSE = 23'd4915200) // clocks in 0.1 s
(
	input             clk,
	input             reset,
	input             stopped,     // the game stands still: coins wait
	// stick right, left, down, up, then left flipper, right flipper, shoot, tilt,
	// start 1, start 2, coin 1, coin 2, pause, payout
	input      [13:0] joy1, joy2,
	input             cocktail,    // Cabinet switch: player 2 has controls of his own

	output reg  [7:0] in_p1 = 8'hFF, // A000, active low
	output reg  [7:0] in_p2 = 8'hFF, // A080, active low, bits 4 and 5 (coin hopper) come from the board
	output reg        pause = 0
);

// The stick works too: left and right for the flippers, down for the plunger
function [3:0] keys(input [13:0] j);                       // tilt, left, right, shoot
	keys = {j[7], j[4] | j[1], j[5] | j[0], j[6] | j[2]};
endfunction

wire [13:0] any = joy1 | joy2;
wire  [3:0] p1  = keys(cocktail ? joy1 : any);
wire  [3:0] p2  = cocktail ? keys(joy2) : 4'd0;

// A coin is given to the game for 0.1 s, however long the button is held: the
// game takes all credits away when coin switch 1 stays closed for 0.4 s. Between
// two coins are 0.1 s too. A pause holds the pulse, and coins put in meanwhile
// (up to 15 for each slot) are given one after the other when the game goes on.
wire  [1:0] coin;
genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : slot
	reg [22:0] t = 0;
	reg        on = 0, gap = 0, old = 0;
	reg  [3:0] waiting = 0;
	wire       put  = any[10 + i] & ~old;
	wire       take = !stopped && !on && !gap && waiting != 0;
	always @(posedge clk) begin
		old <= any[10 + i];
		if (put && !take && waiting != 4'd15) waiting <= waiting + 1'd1;
		if (take && !put) waiting <= waiting - 1'd1;
		if (take) begin on <= 1; t <= PULSE - 1'd1; end
		else if (!stopped && (on || gap)) begin
			t <= t - 1'd1;
			if (t == 0) begin on <= 0; gap <= on; t <= PULSE - 1'd1; end
		end
		if (reset) begin on <= 0; gap <= 0; waiting <= 0; end
	end
	assign coin[i] = on;
end endgenerate

always @(posedge clk) begin
	in_p1 <= ~{coin[0], p2[3], any[8], any[9], any[13], p1[2:0]};
	in_p2 <= ~{coin[1], 3'b000, p1[3], p2[2:0]};
	pause <= any[12];
end

endmodule
