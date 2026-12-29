//============================================================================
//  Mouser: joysticks to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input       [9:0] joy1, joy2,  // right, left, down, up, jump, start 1, start 2, coin 1, coin 2, pause
	input             upright,     // Cabinet switch: both players use the controls of player 1
	input             hard,        // Difficulty switch

	output reg  [7:0] in_p1,       // A000: right, left, down, up, jump, active high
	output reg  [7:0] in_p2,       // B800
	output reg  [7:0] in_sys,      // A800: start 2, start 1, coin 2, coin 1, active low
	output reg        pause
);

wire [9:0] any = joy1 | joy2;
wire [9:0] p1  = upright ? any : joy1;
wire [9:0] p2  = upright ? 10'd0 : joy2;

always @(posedge clk) begin
	in_p1  <= {p1[0], p1[1], p1[2], p1[3], p1[4], 3'd0};
	in_p2  <= {p2[0], p2[1], p2[2], p2[3], p2[4], 3'd0};
	in_sys <= {2'b11, hard, 1'b1, ~any[6], ~any[5], ~any[8], ~any[7]};
	pause  <= any[9];
end

endmodule
