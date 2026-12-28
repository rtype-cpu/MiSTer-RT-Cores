//============================================================================
//  Indy 800: a steering wheel for one car
//
//  The wheel has two light sensors. The board takes one step of the wheel in
//  every frame at most; 128 steps turn the car once around. A pad, a stick or
//  a spinner adds steps to a sum, and one step a frame is paid out as pulses.
//
//  Copyright (C) 2026 rtype-cpu
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input              clk,
	input              reset,
	input              stop,         // pause
	input              frame,        // vertical sync
	input              right, left,
	input signed [7:0] stick,        // -127 left, 127 right
	input        [8:0] spinner,      // [8] changes with every movement
	input        [1:0] pad_speed,    // full, 3/4, 1/2, 1/4
	input              stick_on,
	input        [1:0] spin_speed,   // 1, 2, 1/2, 1/4 steps
	input              spin_rev,
	output reg         wa, wb
);

reg        fr_o = 0, sp_o = 0;
wire       newframe = frame & ~fr_o;
wire signed  [6:0] rate = 7'sd4 - $signed({5'd0, pad_speed});         // quarters of a step in a frame
wire               dead = stick < 8'sd20 && stick > -8'sd20;
wire signed [12:0] prod = stick * rate;
wire signed  [8:0] turn = rate;
wire signed [12:0] part = (prod + 13'sd64) >>> 7;
wire signed  [8:0] pad  = right & ~left ? turn : left & ~right ? -turn : stick_on & ~dead ? part[8:0] : 9'sd0;
wire signed  [8:0] sd   = spin_rev ? -$signed({spinner[7], spinner[7:0]}) : $signed({spinner[7], spinner[7:0]});
wire signed [11:0] se   = sd;
wire signed [11:0] spn  = spin_speed == 0 ? se <<< 2 : spin_speed == 1 ? se <<< 3 : spin_speed == 2 ? se <<< 1 : se;

reg signed [12:0] sum = 0;
wire signed [12:0] nxt = sum + (newframe ? {{4{pad[8]}}, pad} : 13'd0) + (spinner[8] != sp_o ? {spn[11], spn} : 13'd0);
reg         [8:0] t = 0;                                              // the four edges of a step
reg               dir = 0;
always @(posedge clk) begin
	fr_o <= frame;
	sp_o <= spinner[8];
	// a wheel that is turned faster than the board can follow does not go on for long: 24 steps are kept
	if (stop) sum <= 0;
	else sum <= nxt > 13'sd96 ? 13'sd96 : nxt < -13'sd96 ? -13'sd96 : nxt;
	if (t != 0) t <= t + 1'd1;
	else if (fr_o & ~frame & ~stop) begin                                // the end of the sync: a step is paid
		if (sum >= 4)       begin sum <= nxt - 13'sd4; dir <= 1; t <= 1; end
		else if (sum <= -4) begin sum <= nxt + 13'sd4; dir <= 0; t <= 1; end
	end
	// right: A falls before B, left: B falls before A
	wa <= ~(dir ? t[8:7] == 1 || t[8:7] == 2 : t[8:7] == 2 || t[8:7] == 3);
	wb <= ~(dir ? t[8:7] == 2 || t[8:7] == 3 : t[8:7] == 1 || t[8:7] == 2);
	if (reset) begin sum <= 0; t <= 0; end
end
endmodule
