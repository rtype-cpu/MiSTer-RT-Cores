//============================================================================
//  Turns MiSTer controls into the switches and the stick of the board
//
//  joy: 0 right, 1 left, 2 down, 3 up, 4 fire, 5 shield, 6 start,
//       7 coin (left), 8 coin (right), 9 pause, 10 tilt (slam switch)
//
//  The cabinet has a stick with two potentiometers. A POKEY counts 34 to 128
//  here from one end to the other, 81 in the middle. An analog stick moves it
//  directly; a digital one moves it at the chosen speed and lets it spring back
//  (not on the original).
//
//  The program learns the range of the stick while it is moved: it looks for
//  the lowest count, then for the highest, one step per picture. A player who
//  only pushes one way would steer wrongly, so after power-on and after the
//  self test the stick is moved to both ends once ("teach", not on the
//  original). Real controls win over this.
//
//  The program takes a coin only when its switch opens again within 0.9 s, as a
//  real coin does. A button may be held longer, so each press closes the switch
//  for 4 pictures and then opens it for 3 (not on the original). Up to 7 presses
//  wait for their turn; nothing moves on while the game is paused.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             reset,
	input             frame,      // vertical blanking
	input             paused,
	input      [15:0] joy,
	input       [7:0] stick_x,    // signed, right and down are positive
	input       [7:0] stick_y,
	input             test,
	input       [1:0] speed,      // 0 medium, 1 slow, 2 fast
	input             teach_off,

	output      [7:0] in0,
	output reg  [7:0] pot_x = 81,
	output reg  [7:0] pot_y = 81,
	output            pause
);

wire [1:0] coin;
assign in0   = ~{1'b0, joy[6], joy[5], coin[1], coin[0], test, joy[4], joy[10]};
assign pause = joy[9];

coin_pulse coin_l(.clk(clk), .reset(reset), .frame(frame), .paused(paused), .button(joy[7]), .coin(coin[0]));
coin_pulse coin_r(.clk(clk), .reset(reset), .frame(frame), .paused(paused), .button(joy[8]), .coin(coin[1]));

// Digital stick: 47 steps are the end, 4 bits after the point
localparam signed [10:0] FULL = 11'sd752;
wire signed [10:0] out_step  = (speed == 1) ? 11'sd24 : (speed == 2) ? 11'sd96 : 11'sd48;
wire signed [10:0] back_step = 11'sd96;
reg  signed [10:0] dx = 0, dy = 0;

function signed [10:0] move(input signed [10:0] now, input plus, input minus, input signed [10:0] o, input signed [10:0] b);
	reg signed [10:0] step;
	begin
		step = ((plus && now >= 0) || (minus && now <= 0)) ? o : b;
		if (plus && !minus)      move = (now + step > FULL) ? FULL : now + step;
		else if (minus && !plus) move = (now - step < -FULL) ? -FULL : now - step;
		else if (now > b)        move = now - b;
		else if (now < -b)       move = now + b;
		else                     move = 0;
	end
endfunction

// Analog stick: 127 is the end, the middle 8 steps count as centre
function signed [10:0] analog(input signed [7:0] s);
	analog = (s > -8'sd9 && s < 8'sd9) ? 11'sd0 : 11'(s) * 11'sd6;
endfunction
function signed [10:0] limit(input signed [10:0] s);
	limit = (s > FULL) ? FULL : (s < -FULL) ? -FULL : s;
endfunction
wire signed [10:0] ax = limit(analog(stick_x)), ay = limit(analog(stick_y));

// Teaching: 34 for 4.3 s, 128 for 1.9 s
localparam [9:0] T_LOW = 10'd30, T_HIGH = 10'd290, T_END = 10'd405;
reg  [9:0] teach = 0;
reg        test_old = 0, frame_old = 0;
wire signed [10:0] auto_pos = (teach < T_LOW || teach >= T_END) ? 11'sd0 : (teach < T_HIGH) ? -FULL : FULL;

wire signed [10:0] px = (dx != 0) ? dx : ax;
wire signed [10:0] py = (dy != 0) ? dy : ay;
wire signed [10:0] sx = (px != 0) ? px : -auto_pos;     // both counts: the low end first
wire signed [10:0] sy = (py != 0) ? py : auto_pos;

always @(posedge clk) begin
	frame_old <= frame;
	test_old  <= test;
	if (frame && !frame_old) begin
		dx <= move(dx, joy[0], joy[1], out_step, back_step);
		dy <= move(dy, joy[2], joy[3], out_step, back_step);
		if (teach < T_END) teach <= teach + 1'd1;
		pot_x <= 8'(11'sd81 - (sx >>> 4));      // right is the low end
		pot_y <= 8'(11'sd81 + (sy >>> 4));
	end
	if (reset | (test_old & ~test)) teach <= 0;
	if (teach_off) teach <= T_END;
end

endmodule

// One press, one coin
module coin_pulse
(
	input  clk, reset, frame, paused, button,
	output coin
);

reg [2:0] count = 0;                 // 7 to 4 closed, 3 to 1 open, 0 ready
reg [2:0] waiting = 0;
reg       button_old = 0, frame_old = 0;
wire      press = button & ~button_old & ~paused;
wire      take  = (count == 0) & (waiting != 0) & ~paused;
assign coin = count[2];

always @(posedge clk) begin
	button_old <= button;
	frame_old  <= frame;
	if (take) count <= 7;
	else if (frame && !frame_old && !paused && count != 0) count <= count - 1'd1;
	if (press && !take && waiting != 7) waiting <= waiting + 1'd1;
	else if (take && !press) waiting <= waiting - 1'd1;
	if (reset) begin count <= 0; waiting <= 0; end
end

endmodule
