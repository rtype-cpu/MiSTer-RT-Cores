//============================================================================
//  Turns MiSTer controls into the input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             ce,            // 1.5 MHz, stands still in a pause
	input             reset,
	input             cocktail,      // each player has his own controls
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_p1,         // all active low
	output      [7:0] in_p2,
	output      [2:0] coins,         // service, coin 2, coin 1
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4-5 buttons, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 service, 11 pause
wire [15:0] j = joy_0 | joy_1;

// An upright cabinet has one set of controls for both players, here both joysticks work it
wire  [5:0] p1 = cocktail ? joy_0[5:0] : j[5:0];
assign in_p1 = ~{j[7], j[6], p1[0],       p1[1],       p1[3],       p1[2],       p1[5],       p1[4]};
assign in_p2 = ~{2'b00,      joy_1[0],    joy_1[1],    joy_1[3],    joy_1[2],    joy_1[5],    joy_1[4]};
assign pause = j[11];

wire [2:0] p;
genvar i;
generate for (i = 0; i < 3; i = i + 1) begin : coin
	coin_pulse c (.clk(clk), .ce(ce), .reset(reset), .button(j[8 + i]), .pulse(p[i]));
end endgenerate
assign coins = ~p;

endmodule

// The program looks at the coin switches once per picture, and counts when all
// of them are open again. A press of any length closes the switch for 87 ms, then
// opens it for as long, so no press is too short and a stuck button blocks nothing.
// A press during that time is kept and comes after it.
module coin_pulse
(
	input      clk,
	input      ce,
	input      reset,
	input      button,
	output reg pulse = 0
);

reg [16:0] t = 0;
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
