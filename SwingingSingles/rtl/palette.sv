//============================================================================
//  Swinging Singles: colours. Both sets are invented: the board's colour PROMs
//  are not dumped and no picture of a running board is known. They are the
//  tables of MAME (yachiyo/ssingles.cpp, BSD-3-Clause, Tomasz Slanina and others)
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module palette
(
	input             set2,           // 0: MAME 0.289, 1: MAME 0.276
	input       [4:0] pen,
	output reg [23:0] rgb
);

always @(*) case ({set2, pen})
	6'h01: rgb = 24'hFFFFFF; 6'h02: rgb = 24'hFF0000; 6'h03: rgb = 24'hAA0000;
	6'h05: rgb = 24'hFFFFFF; 6'h06: rgb = 24'hFFAA00; 6'h07: rgb = 24'hAA5500;
	6'h09: rgb = 24'hFFFFFF; 6'h0A: rgb = 24'hFF0000; 6'h0B: rgb = 24'hFFAA00;
	6'h0D: rgb = 24'hFFAA00; 6'h0E: rgb = 24'hFF0000; 6'h0F: rgb = 24'hFF5500;
	6'h11: rgb = 24'hFFFF00; 6'h12: rgb = 24'hFFAA00; 6'h13: rgb = 24'hAA5500;
	6'h15: rgb = 24'hFF0000; 6'h16: rgb = 24'h00FF00; 6'h17: rgb = 24'hFFFF00;
	6'h19: rgb = 24'h0000FF; 6'h1A: rgb = 24'hAAFF00; 6'h1B: rgb = 24'hFFAA00;
	6'h1D: rgb = 24'hFF00FF; 6'h1E: rgb = 24'hAA00AA; 6'h1F: rgb = 24'h550055;

	6'h21: rgb = 24'hFFFFFF; 6'h22: rgb = 24'hFF0000; 6'h23: rgb = 24'h800000;
	6'h25: rgb = 24'hF0F0F0; 6'h26: rgb = 24'hFFFF00; 6'h27: rgb = 24'h404040;
	6'h29: rgb = 24'hFFFFFF; 6'h2A: rgb = 24'hFF0000; 6'h2B: rgb = 24'hFFFF00;
	6'h2D: rgb = 24'hFFFF00; 6'h2E: rgb = 24'hD00000; 6'h2F: rgb = 24'h800000;
	6'h31: rgb = 24'hFF0000; 6'h32: rgb = 24'hFFFF00; 6'h33: rgb = 24'h808000;
	6'h35: rgb = 24'hFF0000; 6'h36: rgb = 24'h404040; 6'h37: rgb = 24'hD0D0D0;
	6'h39: rgb = 24'h0000FF; 6'h3A: rgb = 24'h604030; 6'h3B: rgb = 24'hFFFF00;
	6'h3D: rgb = 24'hFF00FF; 6'h3E: rgb = 24'h800080; 6'h3F: rgb = 24'h400040;
	default: rgb = 24'h000000;
endcase

endmodule
