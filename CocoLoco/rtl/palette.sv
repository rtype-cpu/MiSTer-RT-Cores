// Colours of the 8 pens, as in MAME (the resistors of the board have not been measured)
// SPDX-License-Identifier: GPL-3.0-or-later
module palette
(
	input             lit,
	input       [2:0] pen,
	output reg [23:0] rgb
);
always_comb begin
	case (pen)
		0: rgb = 24'hFFFF00;
		1: rgb = 24'h00FF00;
		2: rgb = 24'h007FFF;
		3: rgb = 24'hAAFF55;
		4: rgb = 24'hFF7F00;
		5: rgb = 24'h00FFFF;
		6: rgb = 24'hFF0000;
		7: rgb = 24'hFFFFFF;
	endcase
	if (!lit) rgb = 24'h000000;
end
endmodule
