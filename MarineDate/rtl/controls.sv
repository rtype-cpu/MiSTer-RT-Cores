//============================================================================
//  Marine Date controls: pads, analogue sticks and mouse or trackball
//
//  The board has a free running 8 bit counter for each axis. The program
//  compares them once in two pictures: up to 5 steps per picture are speed,
//  from 8 and from 13 steps the octopus also keeps rolling longer (062A).
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,         // one clock per picture

	input      [31:0] joy_0, joy_1,
	input      [15:0] ana_0, ana_1,  // 15:8 Y (down positive), 7:0 X (right positive)
	input      [24:0] mouse,
	input       [1:0] stick_speed,   // 0 normal, 1 slow, 2 fast, 3 fastest
	input       [1:0] ball_speed,    // 0 1x, 1 1/2x, 2 2x, 3 4x
	input             cocktail,

	output      [7:0] sys,           // port 3
	output     [31:0] ball,          // {P2 Y, P1 Y, P2 X, P1 X}
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 ink, 5 start 1, 6 start 2, 7 coin 1, 8 coin 2, 9 service, 10 tilt, 11 pause
// An upright cabinet has one ball and one button for both players, so both
// pads work them. A cocktail table has a set for each player.
wire [11:0] j  = joy_0[11:0] | joy_1[11:0];
wire        up = ~cocktail;
wire  [3:0] d0 = joy_0[3:0] | (up ? joy_1[3:0] : 4'd0);
wire  [3:0] d1 = joy_1[3:0];
wire        mb = |mouse[2:0];
assign sys   = {j[5], j[6], joy_1[4] | mb, joy_0[4] | (up & joy_1[4]) | mb, j[10], j[9], j[8], j[7]};
assign pause = j[11];

// digital stick: slow for the first pictures, for small corrections
reg  [3:0] top;
always @* case (stick_speed) 0: top = 4'd6; 1: top = 4'd3; 2: top = 4'd9; 3: top = 4'd13; endcase
reg  [3:0] hold0, hold1;
wire [3:0] v0 = (hold0 < 4) ? 4'd2 : top;
wire [3:0] v1 = (hold1 < 4) ? 4'd2 : top;

function signed [7:0] dig(input pos, input neg, input [3:0] v);
	dig = (pos & ~neg) ? {4'd0, v} : (neg & ~pos) ? -{4'd0, v} : 8'd0;
endfunction
function signed [7:0] ana(input signed [7:0] a);
	reg [7:0] m;
	begin
		m = a[7] ? -a : a;
		m = (m < 16) ? 8'd0 : {4'd0, m[7:4]} + {5'd0, m[7:5]};     // 1 to 12
		ana = a[7] ? -m : m;
	end
endfunction

// mouse: at most 60 steps in one picture, more would look like the other way
wire signed [9:0] mx = {mouse[4], mouse[4], mouse[15:8]};
wire signed [9:0] my = {mouse[5], mouse[5], mouse[23:16]};
function signed [11:0] scale(input signed [9:0] a, input [1:0] s);
	case (s)
		0: scale = {{2{a[9]}}, a};
		1: scale = (a == 10'sd1 || a == -10'sd1) ? {{2{a[9]}}, a} : {{3{a[9]}}, a[9:1]};
		2: scale = {a[9], a, 1'b0};
		3: scale = {a, 2'b00};
	endcase
endfunction
function signed [7:0] lim(input signed [12:0] a);
	lim = (a > 13'sd60) ? 8'sd60 : (a < -13'sd60) ? -8'sd60 : a[7:0];
endfunction

reg signed [7:0] sum_x, sum_y;   // the mouse since the last picture
reg              tog;
wire             mev = tog ^ mouse[24];
wire signed [12:0] nx = $signed({{5{sum_x[7]}}, sum_x}) + $signed({{1{scale_x[11]}}, scale_x});
wire signed [12:0] ny = $signed({{5{sum_y[7]}}, sum_y}) - $signed({{1{scale_y[11]}}, scale_y});
wire signed [11:0] scale_x = scale(mx, ball_speed), scale_y = scale(my, ball_speed);

// Down counts up on Y, right counts down on X.
reg [7:0] x0 = 0, y0 = 0, x1 = 0, y1 = 0;
assign ball = {y1, y0, x1, x0};
always @(posedge clk) begin
	tog <= mouse[24];
	if (mev) begin sum_x <= lim(nx); sum_y <= lim(ny); end
	if (frame) begin
		x0 <= x0 - dig(d0[0], d0[1], v0) - ana(ana_0[7:0])  - (up ? ana(ana_1[7:0])  : 8'sd0) - sum_x;
		y0 <= y0 + dig(d0[2], d0[3], v0) + ana(ana_0[15:8]) + (up ? ana(ana_1[15:8]) : 8'sd0) + sum_y;
		x1 <= x1 - dig(d1[0], d1[1], v1) - ana(ana_1[7:0])  - sum_x;
		y1 <= y1 + dig(d1[2], d1[3], v1) + ana(ana_1[15:8]) + sum_y;
		sum_x <= mev ? lim({{1{scale_x[11]}}, scale_x}) : 8'sd0;
		sum_y <= mev ? lim(-$signed({{1{scale_y[11]}}, scale_y})) : 8'sd0;
		hold0 <= (d0 == 0) ? 4'd0 : (&hold0) ? hold0 : hold0 + 1'd1;
		hold1 <= (d1 == 0) ? 4'd0 : (&hold1) ? hold1 : hold1 + 1'd1;
	end
	if (reset) begin sum_x <= 0; sum_y <= 0; hold0 <= 0; hold1 <= 0; end
end

endmodule
