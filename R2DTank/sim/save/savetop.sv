// The whole core (Arcade-R2DTank.sv with MiSTer's own hps_io) for the test of saving.
module savetop
(
	input             clk, reset,
	input      [15:0] io_din,
	input             io_strobe, io_uio, io_fpga,
	output     [15:0] io_dout,
	input             osd
);
wire [45:0] HPS_BUS;
assign HPS_BUS[45:38] = 0;
assign HPS_BUS[35:33] = {io_fpga, io_uio, io_strobe};
assign HPS_BUS[31:16] = io_din;
assign io_dout = HPS_BUS[15:0];
emu emu(.CLK_50M(clk), .RESET(reset), .HPS_BUS(HPS_BUS), .OSD_STATUS(osd));
endmodule

module pll(input refclk, rst, output outclk_0, locked);      // the clock comes from the test
assign outclk_0 = refclk, locked = 1;
endmodule

module arcade_video #(parameter WIDTH = 256, DW = 24, GAMMA = 1)(input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync, input [2:0] fx);
endmodule
module screen_rotate(input CLK_VIDEO);
endmodule
