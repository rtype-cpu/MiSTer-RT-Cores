// Simulation only: the whole core as it is built, module emu with hps_io, controls, pause, board and
// arcade_video. The test bench speaks to it as the MiSTer's processor does, over HPS_BUS.
module full
(
	input         clk,                     // 49.152 MHz, in place of the PLL
	input         RESET,
	input  [15:0] io_din,
	input         io_strobe, io_uio, io_fpga,
	input         osd,
	output        CE_PIXEL, VGA_HS, VGA_VS, VGA_DE,
	output  [7:0] VGA_R, VGA_G, VGA_B,
	output [15:0] AUDIO_L
);
wire CLK_VIDEO;
wire [45:0] HPS_BUS;
assign HPS_BUS[31:16] = io_din;
assign HPS_BUS[35:33] = {io_fpga, io_uio, io_strobe};
assign HPS_BUS[45:38] = {1'b0, 1'b0, clk, CLK_VIDEO, CE_PIXEL, VGA_DE, VGA_HS, VGA_VS};
emu emu
(
	.CLK_50M(clk), .RESET(RESET), .HPS_BUS(HPS_BUS), .OSD_STATUS(osd),
	.CLK_VIDEO(CLK_VIDEO), .CE_PIXEL(CE_PIXEL), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS), .VGA_DE(VGA_DE), .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
	.HDMI_WIDTH(12'd1920), .HDMI_HEIGHT(12'd1080), .FB_VBL(1'b0), .FB_LL(1'b0), .DDRAM_BUSY(1'b0),
	.CLK_AUDIO(1'b0), .AUDIO_L(AUDIO_L), .USER_IN(7'h7F), .SD_MISO(1'b0), .SD_CD(1'b1), .UART_CTS(1'b0), .UART_RXD(1'b1), .UART_DSR(1'b0)
);
endmodule

module pll (input refclk, input rst, output outclk_0, output reg locked);
assign outclk_0 = refclk;
reg [7:0] n = 0;
initial locked = 0;
always @(posedge refclk) begin if (!(&n)) n <= n + 1'd1; locked <= &n; end
endmodule
