// Master clock, 48 MHz (twice the 24 MHz crystal of the board).
// sys/sys_top.sdc finds the clock by the names pll, pll_inst and altera_pll_i.
`timescale 1ns/10ps
module pll
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire locked
);

pll_48m pll_inst (.refclk(refclk), .rst(rst), .outclk_0(outclk_0), .locked(locked));

endmodule

module pll_48m
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire locked
);

altera_pll #(
	.fractional_vco_multiplier("false"),
	.reference_clock_frequency("50.0 MHz"),
	.operation_mode("direct"),
	.number_of_clocks(1),
	.output_clock_frequency0("48.000000 MHz"),
	.phase_shift0("0 ps"),
	.duty_cycle0(50),
	.pll_type("General"),
	.pll_subtype("General")
) altera_pll_i (
	.rst(rst),
	.outclk({outclk_0}),
	.locked(locked),
	.fboutclk(),
	.fbclk(1'b0),
	.refclk(refclk)
);

endmodule
