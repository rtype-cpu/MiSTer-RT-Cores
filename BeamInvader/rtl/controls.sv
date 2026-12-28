//============================================================================
//  Turns MiSTer controls into the input ports. The players take turns, so
//  both controllers work for either player.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input       [2:0] game,
	input      [15:0] joy,         // both controllers together
	input       [7:0] pos1,        // knobs, 0 left to 255 right
	input       [7:0] pos2,
	input       [7:0] dsw,         // Dora-chan: bits 5-7 go to the input port
	output      [7:0] in0,
	output      [7:0] in1,
	output      [7:0] in2
);

// 0 right, 1 left, 2 down, 3 up, 4 button, 5 start 1, 6 start 2, 7 coin, 8 pause
wire dora = (game == 3'd3);
wire [3:0] dir = {joy[0], joy[1], joy[3], joy[2]};    // right, left, up, down

// Beam Invader takes the whole range. The others stop at 35 and 95 (hex):
// 97 steps for the same way on the screen.
function [7:0] knob(input [7:0] p);
	reg [15:0] m;
	begin
		m = p * 8'd97;
		knob = (game == 3'd0) ? p : 8'h35 + m[15:8];
	end
endfunction

assign in0 = {dora ? dsw[7:5] : 3'b111, ~joy[4], ~joy[4], ~joy[6], ~joy[5], ~joy[7]};
assign in1 = dora ? ~{dir, dir} : knob(pos1);
assign in2 = knob(pos2);

endmodule
