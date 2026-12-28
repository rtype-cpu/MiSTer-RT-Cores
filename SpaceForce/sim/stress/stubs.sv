// Simulation only: the parts of the framework that emu needs, so that the real
// emu (menu bits, pause button, menu open) is tested and not a copy of it.
`define BUILD_DATE "sim"

module pll (input refclk, input rst, output outclk_0, output locked);
assign outclk_0 = refclk;
assign locked   = 1'b1;
endmodule

module hps_io #(parameter CONF_STR = "")
(
	input clk_sys, inout [45:0] HPS_BUS,
	output [1:0] buttons, output reg [127:0] status, input [15:0] status_menumask,
	output forced_scandoubler, output direct_video, input video_rotated, inout [21:0] gamma_bus,
	output reg ioctl_download, output reg ioctl_wr, output reg [26:0] ioctl_addr, output reg [7:0] ioctl_dout, output reg [15:0] ioctl_index,
	output reg [31:0] joystick_0, output reg [31:0] joystick_1
);
assign buttons = 0;
assign forced_scandoubler = 0;
assign direct_video = 0;
reg [31:0] s_status = 0, s_joy = 0;            // set by the bench
reg        s_dl = 0, s_wr = 0;
reg [26:0] s_addr = 0;
reg  [7:0] s_data = 0;
reg [15:0] s_index = 0;
always @(posedge clk_sys) begin
	status <= {96'd0, s_status}; joystick_0 <= s_joy; joystick_1 <= 0;
	ioctl_download <= s_dl; ioctl_wr <= s_wr; ioctl_addr <= s_addr; ioctl_dout <= s_data; ioctl_index <= s_index;
end
endmodule

module arcade_video #(parameter WIDTH = 256, parameter DW = 24)
(
	input clk_video, input [DW-1:0] RGB_in, input HBlank, input VBlank, input HSync, input VSync, input [2:0] fx
);
endmodule

module screen_rotate (input no_rotate, input rotate_ccw, input flip);
endmodule
