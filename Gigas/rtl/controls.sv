//============================================================================
//  Turns MiSTer controls into the board's switches and its spinner counter
//
//  The board counts the spinner in 8 bits and the game reads the difference.
//  Spinners, mice and digital directions move the counter. An analog stick or
//  a paddle moves it by as much as the stick itself has moved, so the bat
//  follows the stick.
//
//  The games are played in turns, so every connected control works for both
//  players.
//
//  SPDX-License-Identifier: GPL-2.0-or-later
//============================================================================

module controls
(
	input            clk,
	input            frame,         // one pulse per picture

	input            has_dial,
	input            has_stick,     // four directions
	input            swap_buttons,  // Free Kick has button 1 on bit 1
	input            freeze,        // no movement while paused

	input     [10:0] joy,           // pause, coin 2, coin, start 2, start 1, button 2, button 1, up, down, left, right
	input      [7:0] stick_0,       // signed, right is positive
	input      [7:0] stick_1,
	input      [7:0] paddle_0,      // 0-255, right is high
	input      [7:0] paddle_1,
	input      [8:0] spinner_0,     // signed movement, [8] toggles
	input      [8:0] spinner_1,
	input     [24:0] mouse,

	input      [1:0] speed,
	input            reverse,

	output reg [7:0] in0,           // active low
	output reg [7:0] in1,
	output     [7:0] dial
);

wire right = joy[0];
wire left  = joy[1];
wire b1    = joy[4] | (has_dial & mouse[0]);
wire b2    = joy[5] | (has_dial & mouse[1]);

// The games refuse a coin whose switch stays closed too long, as they take it
// for a jammed slot. So each press gives one pulse of 5 to 6 pictures (0.1 s),
// like a real coin, however long the button is held. The time stands still
// while the game is paused.
wire [1:0] coin_in = joy[9:8];
reg  [1:0] coin_old = 0, coin_next = 0;
reg  [3:0] coin_time[2] = '{4'd0, 4'd0};    // 12-7: closed, 6-1: open again
wire [1:0] coin = {coin_time[1] > 4'd6, coin_time[0] > 4'd6};
integer c;
always @(posedge clk) begin
	coin_old <= coin_in;
	for (c = 0; c < 2; c = c + 1) begin
		if (coin_time[c] == 0) begin
			if (coin_next[c]) coin_time[c] <= 4'd12;
			coin_next[c] <= 0;
		end
		else if (frame & ~freeze) coin_time[c] <= coin_time[c] - 1'd1;
		if (coin_in[c] & ~coin_old[c]) coin_next[c] <= 1;
	end
end

always @(posedge clk) begin
	// bits 7-0: coin, start, up, down, left, right, button 2, button 1
	in0 <= ~{coin[0], joy[6], {joy[3:0]} & {4{has_stick}}, swap_buttons ? {b1, b2} : {b2, b1}};
	in1 <= ~{coin[1], joy[7], {joy[3:0]} & {4{has_stick}}, swap_buttons ? {b1, b2} : {b2, b1}};
end

// ---------------------------------------------------------------- spinner counter, 1/16 steps
reg [11:0] pos = 0;
assign dial = pos[11:4];

reg [6:0] step;                     // per picture, for digital directions
reg [5:0] gain;                     // per count of a spinner, mouse or stick
always @(*) case (speed)
	2'd0: begin step = 7'd48;  gain = 6'd16; end   // normal
	2'd1: begin step = 7'd72;  gain = 6'd24; end   // fast
	2'd2: begin step = 7'd104; gain = 6'd32; end   // faster
	2'd3: begin step = 7'd32;  gain = 6'd8;  end   // slow
endcase

wire [7:0] abs_in[4];
assign abs_in[0] = {~stick_0[7], stick_0[6:0]};
assign abs_in[1] = {~stick_1[7], stick_1[6:0]};
assign abs_in[2] = paddle_0;
assign abs_in[3] = paddle_1;

reg        started = 0;
reg  [2:0] tog;
reg  [7:0] abs_ref[4];
reg  [3:0] seen = 0;                // a paddle first tells where it is
reg  [1:0] scan;
wire [8:0] abs_d = {1'b0, abs_in[scan]} - {1'b0, abs_ref[scan]};

reg  signed [8:0] move;
reg               move_en;
wire signed [15:0] scaled = move * $signed({1'b0, gain});

always @(posedge clk) begin
	started <= 1;
	scan    <= scan + 1'd1;
	tog     <= {mouse[24], spinner_1[8], spinner_0[8]};
	move_en <= 1;
	if      (tog[0] != spinner_0[8]) move <= {spinner_0[7], spinner_0[7:0]};
	else if (tog[1] != spinner_1[8]) move <= {spinner_1[7], spinner_1[7:0]};
	else if (tog[2] != mouse[24])    move <= {mouse[4], mouse[15:8]};
	else begin
		move    <= abs_d;
		move_en <= seen[scan] && (abs_d != 0);
		if (abs_d != 0) begin
			abs_ref[scan] <= abs_in[scan];
			seen[scan]    <= 1;
		end
	end
	if (!started) begin
		move_en    <= 0;
		seen       <= 4'b0011;
		abs_ref[0] <= 8'h80;
		abs_ref[1] <= 8'h80;
		abs_ref[2] <= 8'h00;
		abs_ref[3] <= 8'h00;
	end

	// turning right counts down
	if (freeze) ;
	else if (move_en) pos <= reverse ? pos + scaled[11:0] : pos - scaled[11:0];
	else if (frame && (left ^ right)) pos <= (left ^ reverse) ? pos + step : pos - step;
end

endmodule
