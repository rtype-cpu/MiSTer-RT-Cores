// Master clock: 49.152 MHz, or 48 MHz after reconfiguration (see pll_rate.sv)
`timescale 1 ps / 1 ps
module pll (
		input  wire        refclk,
		input  wire        rst,
		output wire        outclk_0,
		output wire        locked,
		input  wire [63:0] reconfig_to_pll,
		output wire [63:0] reconfig_from_pll
	);

	pll_0002 pll_inst (
		.refclk            (refclk),
		.rst               (rst),
		.outclk_0          (outclk_0),
		.locked            (locked),
		.reconfig_to_pll   (reconfig_to_pll),
		.reconfig_from_pll (reconfig_from_pll)
	);

endmodule
