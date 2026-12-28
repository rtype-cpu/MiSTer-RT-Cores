// Board and controls together, as in the MiSTer core
module top
(
	input clk, reset, pause, rom_wr, use_joy, flip, orig,
	input [7:0] dsw0, dsw1, p1, p2, sys, coin, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj, input [1:0] shorter,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio
);
parameter [8:0] HTOTAL = 425, EXTRA = 14; parameter SHORT = 0;
wire [5:0] c_p; wire [1:0] c_s; wire c_c;
controls controls (.joy_0(joy_0), .joy_1(joy_1), .in_p(c_p), .in_start(c_s), .coin(c_c), .pause());
fcombat_board #(.HTOTAL(HTOTAL), .EXTRA(EXTRA), .SHORT(SHORT)) board (.*, .dsw1(dsw1[4:1]), .in_p1(use_joy ? c_p : p1[5:0]), .in_p2(use_joy ? c_p : p2[5:0]),
	.in_start(use_joy ? c_s : sys[7:6]), .coin(use_joy ? c_c : coin[0]));
endmodule
