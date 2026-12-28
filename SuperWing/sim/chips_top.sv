// Simulation: one sound chip with the settings of the board
// SPDX-License-Identifier: GPL-3.0-or-later
module chips_top (input clk, rst_n, bdir, bc1, input [7:0] din, output [9:0] sound);
jt49_bus #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) ay
(
	.rst_n(rst_n), .clk(clk), .clk_en(1'b1), .bdir(bdir), .bc1(bc1), .din(din), .sel(1'b1), .dout(), .sound(sound),
	.A(), .B(), .C(), .sample(), .IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe()
);
endmodule
