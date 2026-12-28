// The whole core as the MiSTer sees it, for menu.cpp: the real emu and hps_io; the clock, scandoubler and HDMI parts are left out
module menu(input clk, input osd, input io_enable, fp_enable, strobe, input [15:0] din, output [15:0] dout,
	output ce, output [7:0] r, g, b, output hs, vs, de, output [15:0] audio, output led);
wire [45:0] bus;
assign bus[31:16] = din; assign bus[33] = strobe; assign bus[34] = io_enable; assign bus[35] = fp_enable; assign bus[45:38] = 0;
assign dout = bus[15:0];
emu emu(.CLK_50M(clk), .RESET(1'b0), .HPS_BUS(bus), .OSD_STATUS(osd), .CE_PIXEL(ce), .VGA_R(r), .VGA_G(g), .VGA_B(b), .VGA_HS(hs), .VGA_VS(vs), .VGA_DE(de), .AUDIO_L(audio), .LED_USER(led),
	.CLK_AUDIO(1'b0), .HDMI_WIDTH(0), .HDMI_HEIGHT(0), .SD_MISO(1'b0), .SD_CD(1'b0), .DDRAM_BUSY(1'b0), .DDRAM_DOUT(0), .DDRAM_DOUT_READY(1'b0), .UART_CTS(1'b0), .UART_RXD(1'b0), .UART_DSR(1'b0), .USER_IN(0));
endmodule
module pll(input refclk, rst, output outclk_0, locked); assign outclk_0 = refclk; assign locked = 1; endmodule
module arcade_video #(parameter WIDTH = 320, DW = 8, GAMMA = 1) (input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync, output CLK_VIDEO, CE_PIXEL,
	output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL, input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus);
assign CLK_VIDEO = clk_video; assign CE_PIXEL = ce_pix; assign {VGA_R, VGA_G, VGA_B} = RGB_in; assign VGA_HS = HSync; assign VGA_VS = VSync; assign VGA_DE = ~(HBlank | VBlank); assign VGA_SL = 0;
endmodule
module screen_rotate(input CLK_VIDEO, CE_PIXEL, input [7:0] VGA_R, VGA_G, VGA_B, input VGA_HS, VGA_VS, VGA_DE, rotate_ccw, no_rotate, flip, output video_rotated);
assign video_rotated = 0;
endmodule
