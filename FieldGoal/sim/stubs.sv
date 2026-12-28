// Stand-ins for the framework, so that the complete top level can be simulated. The test bench writes the registers of hps_io
module pll(input refclk, rst, output outclk_0, locked); assign outclk_0 = refclk; assign locked = 1; endmodule
module hps_io #(parameter CONF_STR = "")
(
	input clk_sys, inout [45:0] HPS_BUS, output [1:0] buttons, output [127:0] status, input [15:0] status_menumask,
	output forced_scandoubler, direct_video, input video_rotated, inout [21:0] gamma_bus,
	output ioctl_download, ioctl_wr, output [26:0] ioctl_addr, output [7:0] ioctl_dout, output [15:0] ioctl_index,
	output [31:0] joystick_0, joystick_1, output [15:0] joystick_l_analog_0, joystick_l_analog_1,
	output [7:0] paddle_0, paddle_1, output [8:0] spinner_0, spinner_1, output [24:0] ps2_mouse
);
reg [31:0] st /*verilator public_flat_rw*/ = 0, j0 /*verilator public_flat_rw*/ = 0, j1 /*verilator public_flat_rw*/ = 0;
reg [15:0] a0 /*verilator public_flat_rw*/ = 0, a1 /*verilator public_flat_rw*/ = 0, idx /*verilator public_flat_rw*/ = 0;
reg  [7:0] p0 /*verilator public_flat_rw*/ = 0, p1 /*verilator public_flat_rw*/ = 0, dat /*verilator public_flat_rw*/ = 0;
reg  [8:0] s0 /*verilator public_flat_rw*/ = 0, s1 /*verilator public_flat_rw*/ = 0;
reg [24:0] ms /*verilator public_flat_rw*/ = 0;
reg [26:0] ad /*verilator public_flat_rw*/ = 0;
reg        dl /*verilator public_flat_rw*/ = 0, wr /*verilator public_flat_rw*/ = 0;
assign buttons = 0; assign status = {96'd0, st}; assign forced_scandoubler = 0; assign direct_video = 0;
assign ioctl_download = dl; assign ioctl_wr = wr; assign ioctl_addr = ad; assign ioctl_dout = dat; assign ioctl_index = idx;
assign joystick_0 = j0; assign joystick_1 = j1; assign joystick_l_analog_0 = a0; assign joystick_l_analog_1 = a1;
assign paddle_0 = p0; assign paddle_1 = p1; assign spinner_0 = s0; assign spinner_1 = s1; assign ps2_mouse = ms;
endmodule
module arcade_video #(parameter WIDTH = 320, DW = 8, GAMMA = 1)
(
	input clk_video, ce_pix, input [DW-1:0] RGB_in, input HBlank, VBlank, HSync, VSync,
	output CLK_VIDEO, CE_PIXEL, output [7:0] VGA_R, VGA_G, VGA_B, output VGA_HS, VGA_VS, VGA_DE, output [1:0] VGA_SL,
	input [2:0] fx, input forced_scandoubler, inout [21:0] gamma_bus
);
wire hb /*verilator public_flat_rd*/ = HBlank, vb /*verilator public_flat_rd*/ = VBlank, ce /*verilator public_flat_rd*/ = ce_pix;
assign CLK_VIDEO = clk_video; assign CE_PIXEL = ce_pix; assign {VGA_R, VGA_G, VGA_B} = RGB_in;
assign VGA_HS = HSync; assign VGA_VS = VSync; assign VGA_DE = ~(HBlank | VBlank); assign VGA_SL = 0;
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
