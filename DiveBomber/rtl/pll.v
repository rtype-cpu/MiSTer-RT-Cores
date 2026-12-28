// 48 MHz twice; the second output is 5/16 of a period (6510 ps) late, for the SDRAM
// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1 ps / 1 ps
module pll
(
	input  wire refclk,             // 50 MHz
	input  wire rst,
	output wire outclk_0,
	output wire outclk_1,
	output wire locked
);

pll_core pll_inst(.refclk(refclk), .rst(rst), .outclk_0(outclk_0), .outclk_1(outclk_1), .locked(locked));

endmodule

module pll_core
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire outclk_1,
	output wire locked
);

altera_pll #(
	.fractional_vco_multiplier("false"),
	.reference_clock_frequency("50.0 MHz"),
	.operation_mode("direct"),
	.number_of_clocks(2),
	.output_clock_frequency0("48.000000 MHz"),
	.phase_shift0("0 ps"),
	.duty_cycle0(50),
	.output_clock_frequency1("48.000000 MHz"),
	.phase_shift1("6510 ps"),
	.duty_cycle1(50),
	.pll_type("General"),
	.pll_subtype("General")
) altera_pll_i (
	.rst(rst),
	.outclk({outclk_1, outclk_0}),
	.locked(locked),
	.fboutclk(),
	.fbclk(1'b0),
	.refclk(refclk)
);

endmodule
