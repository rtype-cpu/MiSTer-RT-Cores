//============================================================================
//  Turns MiSTer controls into what the chip that reads them sees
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
	output      [5:0] in_sys,        // all active high
	output      [5:0] in_p1,
	output      [5:0] in_p2,
	output            coin_a,
	output            coin_b,
	output            pause
);

// 0 right, 1 left, 2 down, 3 up, 4-5 buttons, 6 start 1, 7 start 2, 8 coin 1, 9 coin 2, 10 pause
wire [15:0] j = joy_0 | joy_1;

assign in_p1  = {joy_0[5:4], joy_0[2], joy_0[3], joy_0[1:0]};
assign in_p2  = {joy_1[5:4], joy_1[2], joy_1[3], joy_1[1:0]};
assign in_sys = {4'd0, j[7:6]};
assign pause  = j[10];

coin_pulse c1 (.clk(clk), .ce(ce), .reset(reset), .button(j[8]), .pulse(coin_a));
coin_pulse c2 (.clk(clk), .ce(ce), .reset(reset), .button(j[9]), .pulse(coin_b));

endmodule

// A press of any length is one pulse of 44 ms, followed by at least as long a
// gap. A press during that time is kept and comes after it.
module coin_pulse
(
	input      clk,
	input      ce,
	input      reset,
	input      button,
	output reg pulse = 0
);

reg [17:0] t = 0;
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
