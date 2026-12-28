//============================================================================
//  Turns MiSTer controls into the switches of the board
//
//  joy: 0 right, 1 left, 2 down, 3 up, 4 left flipper, 5 right flipper,
//       6 ball shooter, 7 nudge, 8 start, 9 coin, 10 pause, 11 coin 2, 12 tilt
//  The stick works too: left and right are the flippers, down is the ball
//  shooter, up the nudge. An analog stick pulls the shooter as far as it is
//  moved down: let it go to shoot.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input      [15:0] joy,
	input       [7:0] stick_y,    // signed, down is positive
	input             test,

	output      [7:0] in0,
	output            nudge_n,
	output            pull,
	output reg [12:0] pull_min,
	output            pause
);

wire stick = !stick_y[7] && (stick_y > 8'd24);

// The furthest place of the stick counts: it is on its way back when the
// shooter is let go. All the way down is like holding the button for 0.8 s.
// It stays until the next pull, as the board looks at the button only every
// 32 lines.
reg pull_old = 0;
always @(posedge clk) begin
	pull_old <= pull;
	if (pull && !pull_old) pull_min <= 0;
	else if (stick && {stick_y[6:0], 5'd0} + {stick_y[6:0], 2'd0} > pull_min) pull_min <= {stick_y[6:0], 5'd0} + {stick_y[6:0], 2'd0};
end

assign pull    = joy[6] | joy[2] | stick;
assign nudge_n = ~(joy[7] | joy[3]);
assign in0     = ~{1'b0, test, joy[12], joy[8], joy[5] | joy[0], joy[4] | joy[1], joy[11], joy[9]};
assign pause   = joy[10];

endmodule
