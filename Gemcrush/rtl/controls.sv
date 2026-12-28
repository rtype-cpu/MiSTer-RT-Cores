//============================================================================
//  Turns MiSTer controls into the input ports
//
//  One player at a time, no second set of controls: both controllers do the
//  same. The program looks at nothing else on the three ports, apart from a
//  few leftovers of the programmers. The board has no tilt input.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             ce,          // 7 MHz, stands still in a pause
	input             reset,
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	input       [1:0] lockout,     // from the board: 1 = this slot takes no coins
	output      [7:0] in0,         // a000, all active low
	output      [7:0] in1,         // a001
	output      [7:0] in2,         // a002
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4 button, 5 start, 6 coin 1, 7 coin 2, 8 service, 9 pause
wire [15:0] j = joy_0 | joy_1;

wire coin1, coin2;
coin_pulse c1 (.clk(clk), .ce(ce), .reset(reset), .button(j[6] & ~lockout[0]), .pulse(coin1));
coin_pulse c2 (.clk(clk), .ce(ce), .reset(reset), .button(j[7] & ~lockout[1]), .pulse(coin2));

assign in0   = ~{1'b0, j[4], 1'b0, j[5], coin2, coin1, 1'b0, j[8]};
assign in1   = 8'hFF;
assign in2   = ~{j[2], j[3], 2'b00, j[0], j[1], 2'b00};
assign pause = j[9];

endmodule

// The program looks at the coin switches 60 times a second. A switch that is
// closed for 32 of these is a stuck coin for it: COIN JAM, and the game stops.
// A button is easily held that long. So a press of any length closes the switch
// for 75 ms, then opens it for at least as long. A press during that time is
// kept and comes after it.
module coin_pulse
(
	input      clk,
	input      ce,
	input      reset,
	input      button,
	output reg pulse = 0
);

reg [18:0] t = 0;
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
