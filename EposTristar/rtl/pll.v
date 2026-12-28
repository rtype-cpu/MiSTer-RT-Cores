// 44 MHz from 50 MHz, can be changed while running
`timescale 1 ps / 1 ps
module pll
(
	input  wire        refclk,
	input  wire        rst,
	output wire        outclk_0,
	output wire        locked,
	input  wire [63:0] reconfig_to_pll,
	output wire [63:0] reconfig_from_pll
);

pll_0002 pll_inst
(
	.refclk(refclk), .rst(rst), .outclk_0(outclk_0), .locked(locked),
	.reconfig_to_pll(reconfig_to_pll), .reconfig_from_pll(reconfig_from_pll)
);

endmodule
