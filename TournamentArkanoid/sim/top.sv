// Board and controls together, as in the MiSTer core
module top #(parameter AS_MAME = 0, SHORT = 0)
(
	input clk, reset, pause, rom_wr, use_joy,
	input [7:0] dsw, sys, btn, dial1, dial2, input [15:0] joy_0, joy_1, input [8:0] spin0, spin1, input [24:0] mouse, input signed [7:0] stick0, stick1,
	input [7:0] pdl0, pdl1, input [7:0] opt, input [3:0] h_adj, v_adj,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] s_a, output [7:0] s_dout, output s_mem_wr, s_mem_rd, s_frame, s_run, s_wd, output [8:0] s_v, s_h   // seen by tb.cpp
);
wire [5:0] c_sys; wire [3:0] c_btn; wire [7:0] c_d1, c_d2; wire ce_run, frame;
controls controls (.clk(clk), .ce(ce_run), .reset(reset), .frame(frame), .joy_0(joy_0), .joy_1(joy_1), .spin_0(spin0), .spin_1(spin1), .mouse(mouse), .stick_0(stick0), .stick_1(stick1),
	.paddle_0(pdl0), .paddle_1(pdl1), .pad_speed(opt[1:0]), .spin_speed(opt[3:2]), .reverse(opt[4]), .shared(opt[5]), .in_sys(c_sys), .in_btn(c_btn), .dial_1(c_d1), .dial_2(c_d2), .pause());
arkanoid_board #(AS_MAME, SHORT) board (.*, .in_sys(use_joy ? c_sys : sys[5:0]), .in_btn(use_joy ? c_btn : btn[3:0]), .dial_1(use_joy ? c_d1 : dial1), .dial_2(use_joy ? c_d2 : dial2));
assign s_run = ce_run;
assign s_a = board.a, s_dout = board.dout, s_mem_wr = board.wr, s_mem_rd = board.rd, s_frame = board.frame, s_wd = board.wd_reset, s_v = board.v, s_h = board.h;
endmodule
