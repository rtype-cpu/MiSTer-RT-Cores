//============================================================================
//  Super Wing: colour PROM to RGB
//
//  Red and green have three resistors (1k, 470, 220 ohm), blue has two (470,
//  220 ohm). Taken over from MAME, which guesses it: the PROMs are not dumped.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module palette
(
	input       [7:0] prom,        // BBGGGRRR
	output     [23:0] rgb
);
function [7:0] three(input [2:0] b);
	three = (b[0] ? 8'h21 : 8'h00) + (b[1] ? 8'h47 : 8'h00) + (b[2] ? 8'h97 : 8'h00);
endfunction
wire [7:0] blue = (prom[6] ? 8'h52 : 8'h00) + (prom[7] ? 8'hAD : 8'h00);
assign rgb = {three(prom[2:0]), three(prom[5:3]), blue};
endmodule
