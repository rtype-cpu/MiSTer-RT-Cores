// Board and controls together, as in the MiSTer core
module top #(parameter SHORT = 0)
(
	input clk, reset, pause, rom_wr, use_joy, flip, direct, input [1:0] speed,
	input [7:0] dsw, p1, steer, coin, input [15:0] joy_0, joy_1, input [7:0] stick_x, stick_y, input [3:0] h_adj, v_adj,
	input [18:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] s_ma, s_sa, s_ya, output [7:0] s_md, s_sd, s_yd, output s_mw, s_sw, s_yw, s_cen, s_frame    // seen by tb.cpp
);
wire halted; wire [7:0] c_p1, c_steer; wire [2:0] coins;
controls #(SHORT ? 16 : 19) controls (.clk(clk), .reset(reset), .freeze(halted), .direct(direct), .joy_0(joy_0), .joy_1(joy_1), .stick_x(stick_x), .stick_y(stick_y),
	.in_steer(c_steer), .in_p1(c_p1), .coins(coins), .pause());
cntsteer_board #(SHORT) board (.*, .frame_end(s_frame), .in_dsw(dsw), .in_steer(use_joy ? c_steer : steer), .in_p1(use_joy ? c_p1 : p1), .in_coin(use_joy ? {4'hF, coins} : coin[6:0]));
assign s_ma = board.ma, s_md = board.md, s_mw = board.m_wr, s_cen = board.cen_e;
assign s_sa = board.sa, s_sd = board.sd, s_sw = board.s_wr;
assign s_ya = board.sound.a, s_yd = board.sound.dout, s_yw = board.sound.ce & board.sound.we;
endmodule
