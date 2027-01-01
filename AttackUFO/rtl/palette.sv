//============================================================================
//  The 16 colours
//
//  mame = 0: like a real machine. Hues from two photos of a running table;
//            the exact shades are an estimate. Seen there: 0, 2-8 and 14,
//            and 1 as the border. The others are not on the photos and are
//            the colours of MAME: 11 (the flying UFO), 10 (a few dots for one
//            picture), 9, 12, 13 and 15 (never seen in use).
//  mame = 1: the colours of MAME, which belong to the later chip.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// The hues come from two photos of an original machine; this differs from MAME, whose colours
// belong to the later chip.
module palette
(
	input       [3:0] color,
	input             mame,
	output reg [23:0] rgb
);

always_comb begin
	case ({mame, color})
		5'h00: rgb = 24'h000000;
		5'h01: rgb = 24'h000000;
		5'h02: rgb = 24'h0060FF;
		5'h03: rgb = 24'hB0FFFF;
		5'h04: rgb = 24'h3050FF;
		5'h05: rgb = 24'hA0F0FF;
		5'h06: rgb = 24'h00E080;
		5'h07: rgb = 24'hD8FFF0;
		5'h08: rgb = 24'hFF4028;
		5'h0E: rgb = 24'hFF5048;

		5'h10: rgb = 24'h000000;
		5'h11: rgb = 24'hFFFFFF;
		5'h12: rgb = 24'hF00000;
		5'h13: rgb = 24'h00F0F0;
		5'h14: rgb = 24'h600060;
		5'h15: rgb = 24'h00A000;
		5'h16: rgb = 24'h0000F0;
		5'h17: rgb = 24'hD0D000;
		5'h18: rgb = 24'hC0A000;
		5'h1E: rgb = 24'h00A0FF;

		5'h09, 5'h19: rgb = 24'hFFA000;
		5'h0A, 5'h1A: rgb = 24'hF08080;
		5'h0B, 5'h1B: rgb = 24'h00FFFF;
		5'h0C, 5'h1C: rgb = 24'hFF00FF;
		5'h0D, 5'h1D: rgb = 24'h00FF00;
		5'h0F, 5'h1F: rgb = 24'hFFFF00;
	endcase
end

endmodule
