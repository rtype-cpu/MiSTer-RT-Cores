// Simulation only, build.sh with LIGHT=1: the framework's video part left out, the core's signals go straight to the connector.
module arcade_video #(parameter WIDTH=320, DW=8, GAMMA=1)
(
	input clk_video, input ce_pix, input [DW-1:0] RGB_in, input HBlank, input VBlank, input HSync, input VSync,
	output CLK_VIDEO, output CE_PIXEL, output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL,
	input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus
);
assign CLK_VIDEO = clk_video, CE_PIXEL = ce_pix, {VGA_R, VGA_G, VGA_B} = RGB_in, VGA_HS = HSync, VGA_VS = VSync, VGA_DE = ~(HBlank | VBlank), VGA_SL = 0;
endmodule
module screen_rotate
(
	input CLK_VIDEO, CE_PIXEL, input [7:0] VGA_R, VGA_G, VGA_B, input VGA_HS, VGA_VS, VGA_DE, input rotate_ccw, no_rotate, flip, output video_rotated,
	output FB_EN, output [4:0] FB_FORMAT, output [11:0] FB_WIDTH, FB_HEIGHT, output [31:0] FB_BASE, output [13:0] FB_STRIDE, input FB_VBL, FB_LL,
	output DDRAM_CLK, input DDRAM_BUSY, output [7:0] DDRAM_BURSTCNT, output [28:0] DDRAM_ADDR, output [63:0] DDRAM_DIN, output [7:0] DDRAM_BE, output DDRAM_WE, DDRAM_RD
);
assign video_rotated = 0;
endmodule
