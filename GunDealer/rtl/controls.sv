//============================================================================
//  Turns MiSTer controls into the input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input             ce,            // 6 MHz, stands still in a pause
	input             reset,
	input      [15:0] joy_0,
	input      [15:0] joy_1,
	output      [7:0] in_sys,        // all active low
	output      [7:0] in_p1,
	output      [7:0] in_p2,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4-5 buttons, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 service, 11 pause
wire [15:0] j = joy_0 | joy_1;

assign in_p1 = ~{2'b00, joy_0[5:0]};
assign in_p2 = ~{2'b00, joy_1[5:0]};
assign pause = j[11];

wire coin1, coin2;
coin_pulse c1 (.clk(clk), .ce(ce), .reset(reset), .button(j[8]), .pulse(coin1));
coin_pulse c2 (.clk(clk), .ce(ce), .reset(reset), .button(j[9]), .pulse(coin2));
assign in_sys = ~{3'b000, j[7], j[6], j[10], coin2, coin1};

endmodule

// The program looks at the coin switches 112 times a second and only takes a
// coin if the switch was closed for 3 to 22 of these. A coin that falls through
// does that, a button is easily held longer. So a press of any length closes
// the switch for 87 ms, then opens it for at least as long. A press during that
// time is kept and comes after it.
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
