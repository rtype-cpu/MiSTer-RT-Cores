//============================================================================
//  Turns MiSTer controls into the trackball counters and switches
//
//  The board counts the trackball in two 8 bit counters. The program reads
//  them once per picture, moves the ball by half the difference and lets it
//  go only when it moves by more than two dots per picture, seven at most.
//  So 5 counts per picture are the least for a throw and 14 the hardest one.
//
//  A trackball or mouse moves the counters directly. Digital directions and
//  an analog stick turn the ball at a steady speed for as long as they are
//  held, sideways slower than up and down, as the lane is only 91 dots wide.
//
//  A cocktail table has a ball and a button at each end. The game chooses the
//  ball with port 4 bit 0 and reads the buttons from two inputs.
//
//  joy: 0 right, 1 left, 2 down, 3 up, 4 button, 5 start 1, 6 start 2, 7 coin,
//       8 service, 9 pause
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             frame,        // one pulse per picture
	input             reset,
	input             hold,         // paused: the ball stands still, mouse movement is dropped

	input      [15:0] joy_0,
	input      [15:0] joy_1,
	input      [15:0] stick_0,      // signed, y in the upper byte, down and right are positive
	input      [15:0] stick_1,
	input      [24:0] mouse,
	input       [1:0] speed,        // normal, fast, faster, slow
	input             cocktail,     // the second player has a ball and a button
	input             player2,      // the game reads the second player's ball
	input             slot2,        // the second player's coin goes into the second slot
	input             coin_ok,      // the coin slots are open

	output      [7:0] in0,
	output      [7:0] in1,
	output      [7:0] ball_x,
	output      [7:0] ball_y,
	output            pause
);

wire [15:0] both  = joy_0 | joy_1;
wire        click = mouse[0] | mouse[1];
wire        b1    = click | joy_0[4] | (~cocktail & joy_1[4]);
wire        b2    = cocktail & (click | joy_1[4]);

// With the slots closed a coin falls through and closes no switch.
wire  [1:0] coin_in = slot2 ? {joy_1[7], joy_0[7]} : {1'b0, both[7]};
reg   [1:0] coin_old, coin;
always @(posedge clk) begin
	coin_old <= coin_in;
	coin     <= coin_in & (coin | (~coin_old & {2{coin_ok}}));
	if (reset) coin <= 0;
end

assign in0   = {3'b000, both[8], 4'b0000};
assign in1   = {both[6], both[5], b2, b1, 2'b00, coin};
assign pause = both[9];

wire  [3:0] pad   = cocktail ? (player2 ? joy_1[3:0] : joy_0[3:0]) : both[3:0];
wire [15:0] stick = (cocktail & player2) ? stick_1 : stick_0;

reg [5:0] gain;
always @(*) case (speed)
	2'd0: gain = 6'd16;
	2'd1: gain = 6'd20;
	2'd2: gain = 6'd26;
	2'd3: gain = 6'd10;
endcase

// Movement right and down per picture. The unit is 1/16 count at gain 1.
function signed [8:0] steady(input neg, input pos, input signed [7:0] s, input signed [8:0] held);
	steady = (neg ^ pos) ? (neg ? -held : held)
	       : (s > 8'sd15 || s < -8'sd15) ? {{4{s[7]}}, s[7:3]} : 9'sd0;
endfunction

// Mouse movement since the last picture. The limit keeps the difference that
// the program sees within its signed byte.
function signed [8:0] limit(input signed [10:0] s);
	limit = (s > 11'sd120) ? 9'sd120 : (s < -11'sd120) ? -9'sd120 : s[8:0];
endfunction

wire signed [8:0] mouse_x = {mouse[4], mouse[15:8]};
wire signed [8:0] mouse_y = {mouse[5], mouse[23:16]};

reg               tog, start;
reg signed  [8:0] ax, ay;
reg signed  [9:0] dx, dy;
reg               move;
reg        [11:0] px, py;
wire signed [16:0] mx = dx * $signed({1'b0, gain});
wire signed [16:0] my = dy * $signed({1'b0, gain});

always @(posedge clk) begin
	tog   <= mouse[24];
	start <= 1;
	move  <= frame & ~hold;
	if (frame & ~hold) begin
		dx <= 10'(steady(pad[1], pad[0], stick[7:0],  9'sd4) + (ax >>> 1));
		dy <= 10'(steady(pad[3], pad[2], stick[15:8], 9'sd10) + (ay >>> 1));
		ax <= 0;
		ay <= 0;
	end
	else if (start && tog != mouse[24] && !hold) begin
		ax <= limit(ax + mouse_x);
		ay <= limit(ay - mouse_y);
	end
	if (move) begin
		px <= px - mx[11:0];        // counts down to the right
		py <= py + my[11:0];
	end
	if (reset) begin px <= 0; py <= 0; ax <= 0; ay <= 0; start <= 0; end
end

assign ball_x = px[11:4];
assign ball_y = py[11:4];

endmodule
