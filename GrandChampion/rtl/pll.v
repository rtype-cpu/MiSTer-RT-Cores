// Master clock, 49.152 MHz (8 times the dot clock, 18.432 MHz / 3)
`timescale 1ns/10ps
// The names of the instances are those that sys/sys_top.sdc looks for. With others the
// core's clock is not kept apart from those of the framework.
module pll
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire locked
);
pll_core pll_inst (.refclk(refclk), .rst(rst), .outclk_0(outclk_0), .locked(locked));
endmodule

module pll_core
(
	input  wire refclk,
	input  wire rst,
	output wire outclk_0,
	output wire locked
);

altera_pll #(
	.fractional_vco_multiplier("true"),
	.reference_clock_frequency("50.0 MHz"),
	.operation_mode("direct"),
	.number_of_clocks(1),
	.output_clock_frequency0("49.152000 MHz"),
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
