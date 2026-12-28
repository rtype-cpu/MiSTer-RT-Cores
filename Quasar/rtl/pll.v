// 57.272724 MHz (4 x 14.318181) from 50 MHz
`timescale 1 ps / 1 ps
module pll
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire locked
);

pll_0002 pll_inst (.refclk(refclk), .rst(rst), .outclk_0(outclk_0), .locked(locked));

endmodule
