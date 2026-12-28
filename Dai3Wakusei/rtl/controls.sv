//============================================================================
//  Turns MiSTer controls into the two input ports of the SIV-01 board
//
//  Every connected controller works for both players. The versions of the
//  board differ in which bits are active low, that comes from the .mra file.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module controls
(
	input      [15:0] joy,          // 0 right, 1 left, 2 down, 3 up, 4 fire, 5 start 1, 6 start 2, 7 coin, 8 test
	input       [7:0] dsw,          // 4-5 switches 7 and 8
	input       [7:0] in0_low,      // bits that are active low
	input       [7:0] in1_low,
	output      [7:0] in0,
	output      [7:0] in1
);

wire right = joy[0], left = joy[1], down = joy[2], up = joy[3], fire = joy[4];

assign in0 = {joy[7], down, dsw[5:4], up, joy[8], down, up} ^ in0_low;
assign in1 = {left, right, fire, left, right, fire, joy[5], joy[6]} ^ in1_low;

endmodule
