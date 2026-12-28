// Simulation of the complete top file (module emu) with the real hps_io and the SDRAM. The clock comes in at 55 MHz;
// the test bench talks to hps_io over the bus of the ARM side, as sys_top does.
module top
(
	input clk, cclk, RESET, osd, strobe, uio, fio, input [15:0] din, output [15:0] dout, output busy,
	output [7:0] r, g, b, output de, hs, vs, ce
);
wire [45:0] bus;
assign bus[31:16] = din, bus[33] = strobe, bus[34] = uio, bus[35] = fio, bus[45:38] = 0;
assign dout = bus[15:0], busy = bus[37];
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE;
emu emu
(
	.CLK_50M(clk), .RESET(RESET), .HPS_BUS(bus), .OSD_STATUS(osd), .VGA_R(r), .VGA_G(g), .VGA_B(b), .VGA_DE(de), .VGA_HS(hs), .VGA_VS(vs), .CE_PIXEL(ce),
	.HDMI_WIDTH(12'd1920), .HDMI_HEIGHT(12'd1080), .FB_VBL(1'b0), .FB_LL(1'b0), .CLK_AUDIO(1'b0), .SD_MISO(1'b1), .SD_CD(1'b1), .DDRAM_BUSY(1'b0), .DDRAM_DOUT(64'd0), .DDRAM_DOUT_READY(1'b0), .UART_CTS(1'b0), .UART_RXD(1'b1), .UART_DSR(1'b0), .USER_IN(7'h7F),
	.SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE)
);
wire CKE;
sdram_strict #(.CLK_PS(18182)) chip (.clk(~clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .nCS(nCS), .nRAS(nRAS), .nCAS(nCAS), .nWE(nWE), .CKE(CKE));
endmodule

module pll (input refclk, rst, output outclk_0, locked); assign outclk_0 = refclk; reg [13:0] n = 0; always @(posedge refclk) if (~&n) n <= n + 1'd1; assign locked = &n;   // steady after 0.3 ms
 endmodule
module altddio_out #(parameter extend_oe_disable = "", intended_device_family = "", invert_output = "", lpm_hint = "", lpm_type = "", oe_reg = "", power_up_high = "", width = 1)
	(input datain_h, datain_l, outclock, aclr, aset, oe, outclocken, sclr, sset, output dataout); assign dataout = 0; endmodule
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
	input CLK_VIDEO, CE_PIXEL, input [7:0] VGA_R, VGA_G, VGA_B, input VGA_HS, VGA_VS, VGA_DE, input rotate_ccw, no_rotate, flip,
	output video_rotated, FB_EN, output [4:0] FB_FORMAT, output [11:0] FB_WIDTH, FB_HEIGHT, output [31:0] FB_BASE, output [13:0] FB_STRIDE,
	input FB_VBL, FB_LL, output DDRAM_CLK, input DDRAM_BUSY, output [7:0] DDRAM_BURSTCNT, output [28:0] DDRAM_ADDR,
	output [63:0] DDRAM_DIN, output [7:0] DDRAM_BE, output DDRAM_WE, DDRAM_RD
);
assign video_rotated = 0;
endmodule
