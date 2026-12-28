// Board and controls together, as in the MiSTer core
module top #(parameter AS_MAME = 0, SHORT = 0)
(
	input clk, reset, pause, rom_wr, use_joy, second_board, japan,
	input [7:0] dsw0, dsw1, sys, p1, p2, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] s_a, output [7:0] s_dout, output s_mem_wr, s_io_wr, s_frame, s_m1_n    // seen by tb.cpp
);
wire [7:0] c_sys, c_p1, c_p2; wire ce_cpu;
controls controls (.clk(clk), .ce(ce_cpu), .reset(reset), .joy_0(joy_0), .joy_1(joy_1), .in_sys(c_sys), .in_p1(c_p1), .in_p2(c_p2), .pause());
gundealr_board #(AS_MAME, SHORT) board (.*, .in_sys(use_joy ? c_sys : sys), .in_p1(use_joy ? c_p1 : p1), .in_p2(use_joy ? c_p2 : p2));
assign s_a = board.a, s_dout = board.dout, s_mem_wr = board.mem_wr, s_io_wr = ~board.iorq_n & ~board.wr_n, s_frame = board.irq_frame, s_m1_n = board.m1_n;
endmodule
