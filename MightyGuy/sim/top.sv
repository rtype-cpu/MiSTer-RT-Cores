// Board and controls together, as in the MiSTer core
module top #(parameter HT = 384, VT = 263, MP = 0)
(
	input clk, reset, pause, rom_wr, use_joy,
	input [7:0] dsw1, dsw2, p1, p2, sys, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
wire [7:0] c_p, c_sys;
controls controls (.joy_0(joy_0), .joy_1(joy_1), .in_p(c_p), .in_sys(c_sys), .pause());
mightguy_board #(.HT(HT), .VT(VT), .MAME_PRIORITY(MP)) board (.*, .in_p1(use_joy ? c_p : p1), .in_p2(use_joy ? c_p : p2), .in_sys(use_joy ? c_sys : sys));
endmodule
