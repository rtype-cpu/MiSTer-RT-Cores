//============================================================================
//  El Fin Del Tiempo: colours
//
//  PROM: bits 7-6 blue, 5-3 red, 2-0 green, over resistors as on Galaxian
//  (220, 470, 1000 ohm). Bit 1 is set in every byte of the PROM, also in the
//  black ones, and photos of the board show pure red and pure blue where that
//  bit would add green. So it is left out.
//
//  Fixed plane: one bit for each colour. On photos its yellow is as orange as
//  the PROM's, so its green gets the same highest level.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module colours
(
	input             clk,
	input       [7:0] prom,
	input             solid,       // a dot of the characters or sprites
	input             fixed,       // a dot of the fixed plane
	input       [2:0] fix_rgb,     // its colour: blue, red, green
	input             shot,
	input       [5:0] star,        // RRGGBB
	input       [7:0] sky,
	output reg [23:0] rgb
);

function [7:0] level(input [1:0] s); level = s == 0 ? 8'd0 : s == 1 ? 8'd194 : s == 2 ? 8'd214 : 8'd255; endfunction

wire [7:0] r = (prom[5] ? 8'd151 : 8'd0) + (prom[4] ? 8'd71 : 8'd0) + (prom[3] ? 8'd33 : 8'd0);
wire [7:0] g = (prom[2] ? 8'd151 : 8'd0) + (prom[0] ? 8'd33 : 8'd0);
wire [7:0] b = (prom[7] ? 8'd174 : 8'd0) + (prom[6] ? 8'd81 : 8'd0);

always @(posedge clk) begin
	if (shot)       rgb <= 24'hFFFFFF;
	else if (solid) rgb <= {r, g, b};
	else if (fixed) rgb <= {fix_rgb[1] ? 8'd255 : 8'd0, fix_rgb[0] ? 8'd184 : 8'd0, fix_rgb[2] ? 8'd255 : 8'd0};
	else            rgb <= {level(star[5:4]), level(star[3:2]), level(star[1:0]) > sky ? level(star[1:0]) : sky};
end

endmodule
