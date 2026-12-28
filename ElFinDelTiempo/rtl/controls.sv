//============================================================================
//  El Fin Del Tiempo: joysticks to input ports
//
//  The machine has one set of controls, used in turn by both players. Here
//  either joystick works.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input             clk,
	input      [10:0] joy1, joy2,  // right, left, down, up, fire, laser, start 1, start 2, coin 1, coin 2, pause

	output reg  [7:0] in_9000,     // coin 1, coin 2, start 1, start 2, left, right, up, down, active low
	output reg  [1:0] in_9400,     // bits 7 and 6: fire, laser, active low
	output reg        pause
);

wire [10:0] j = joy1 | joy2;

always @(posedge clk) begin
	in_9000 <= ~{j[8], j[9], j[6], j[7], j[1], j[0], j[3], j[2]};
	in_9400 <= ~{j[4], j[5]};
	pause   <= j[10];
end

endmodule
