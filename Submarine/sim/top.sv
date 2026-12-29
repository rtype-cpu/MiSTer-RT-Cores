// Board and controls together, as in the MiSTer core
module top
(
	input clk, reset, pause, mame, rom_wr, use_joy,
	input [7:0] dsw0, dsw1, sys, in0, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [7:0] c0, c1;
controls controls (.joy_0(joy_0), .joy_1(joy_1), .in0(c0), .in1(c1), .pause());
submarine_board board (.*, .in0(use_joy ? c0 : sys), .in1(use_joy ? c1 : in0));
endmodule
