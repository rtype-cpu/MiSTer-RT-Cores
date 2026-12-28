// Simulation of the whole core as MiSTer sees it: the real top file and the real hps_io.
// Stand-ins only for the PLL and for the picture on its way to the scaler.
module emutop
(
	input clk, locked, rst, osd, fp, io, strobe, input [15:0] din, output [15:0] dout, output hold,
	output hs, vs, ce, output [15:0] audio
);
wire [45:0] bus;
assign bus[15:0]  = 16'hzzzz;
assign bus[31:16] = din;
assign bus[33]    = strobe;
assign bus[34]    = io;
assign bus[35]    = fp;
assign bus[45:38] = 8'd0;
assign dout = bus[15:0];
assign hold = bus[37];
emu emu (.CLK_50M(clk), .RESET(rst), .HPS_BUS(bus), .OSD_STATUS(osd), .VGA_HS(hs), .VGA_VS(vs), .CE_PIXEL(ce), .AUDIO_L(audio), .DDRAM_BUSY(1'b0));
endmodule

module pll (input refclk, rst, output outclk_0, locked);
assign outclk_0 = emutop.clk;
assign locked   = emutop.locked;
endmodule

module arcade_video #(parameter WIDTH = 320, DW = 8, GAMMA = 1)
(
	input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync,
	output CLK_VIDEO, CE_PIXEL, output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL,
	input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus
);
assign CLK_VIDEO = clk_video, CE_PIXEL = ce_pix, {VGA_R, VGA_G, VGA_B} = RGB_in, VGA_HS = HSync, VGA_VS = VSync, VGA_DE = ~(HBlank | VBlank), VGA_SL = 0;
endmodule

module screen_rotate
(
	input CLK_VIDEO, CE_PIXEL, input [7:0] VGA_R, VGA_G, VGA_B, input VGA_HS, VGA_VS, VGA_DE, rotate_ccw, no_rotate, flip, output video_rotated
);
assign video_rotated = 0;
endmodule
