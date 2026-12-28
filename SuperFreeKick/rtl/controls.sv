//============================================================================
//  Super Free Kick: buttons to input ports
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input       [9:0] joy1, joy2,    // right, left, down, up, shoot, start 1, start 2, coin 1, coin 2, pause
	input             shoot,         // mouse button
	output reg  [7:0] in_0, in_1,
	output reg        pause
);
wire [9:0] any = joy1 | joy2;
always @(posedge clk) begin
	in_0  <= ~{joy2[4], joy1[4] | shoot, 6'd0};
	in_1  <= ~{any[8], 3'd0, any[7], any[6], any[5], 1'b0};
	pause <= any[9];
end
endmodule
