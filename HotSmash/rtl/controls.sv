//============================================================================
//  Turns MiSTer controls into the inputs of the board
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             ce,             // 6 MHz, stands still in a pause
	input             frame,          // one clock a picture
	input             reset,
	input      [15:0] joy_0, joy_1,
	input       [8:0] spin_0, spin_1, // [8] changes with each new value in [7:0]
	input      [24:0] mouse,          // moves the dial of player 1
	input signed [7:0] stick_0, stick_1,
	input       [7:0] paddle_0, paddle_1,
	input       [1:0] pad_speed, spin_speed,
	input             reverse,
	input             shared,         // both players use both dials
	input             p2_same,        // not on the board: right moves the bat of player 2 to the right of the screen
	output      [5:0] in_sys,         // active low
	output      [5:0] in_btn,
	output      [7:0] dial_1, dial_2,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button, 5 fast, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 service, 11 pause
wire [15:0] j = joy_0 | joy_1;
wire        fire1 = joy_0[4] | (|mouse[2:0]);
wire        fire2 = joy_1[4];

// the game does not use the buttons, the board reads them
assign in_btn = ~{2'b00, fire2, 1'b0, fire1, 1'b0};
assign pause  = j[11];

wire coin1, coin2;
coin_pulse c1 (.clk(clk), .ce(ce), .reset(reset), .button(j[8]), .pulse(coin1));
coin_pulse c2 (.clk(clk), .ce(ce), .reset(reset), .button(j[9]), .pulse(coin2));
assign in_sys = ~{coin1, coin2, j[6], j[7], j[10], 1'b0};

wire [7:0] d1, d2;
dial p1 (.clk(clk), .frame(frame), .left(joy_0[1]), .right(joy_0[0]), .fast(joy_0[5]), .pad_speed(pad_speed), .stick(stick_0), .paddle(paddle_0), .spin(spin_0), .mouse(mouse), .spin_speed(spin_speed), .reverse(reverse), .count(d1));
dial p2 (.clk(clk), .frame(frame), .left(joy_1[1]), .right(joy_1[0]), .fast(joy_1[5]), .pad_speed(pad_speed), .stick(stick_1), .paddle(paddle_1), .spin(spin_1), .mouse(25'd0), .spin_speed(spin_speed), .reverse(reverse), .count(d2));
// a shared dial: the board only counts movements, so the sum of both works for each player
assign dial_1 = shared ? d1 + d2 : d1;
assign dial_2 = shared ? d1 + d2 : p2_same ? -d2 : d2;   // the board turns it round for a player at the other side of a table

endmodule

// A press of any length closes the coin switch for a fixed time, then opens it
// for at least as long. A press during that time is kept and comes after it.
module coin_pulse
(
	input      clk,
	input      ce,
	input      reset,
	input      button,
	output reg pulse = 0
);

reg [18:0] t = 0;                     // 87 ms
reg        old = 0, want = 0, gap = 0;
always @(posedge clk) begin
	old <= button;
	if (button & ~old) want <= 1;
	if (ce) begin
		if (t != 0) t <= t - 1'd1;
		else if (pulse) begin pulse <= 0; gap <= 1; t <= '1; end
		else if (gap) gap <= 0;
		else if (want) begin pulse <= 1; t <= '1; want <= 0; end
	end
	if (reset) begin t <= 0; pulse <= 0; gap <= 0; want <= 0; end
end

endmodule
