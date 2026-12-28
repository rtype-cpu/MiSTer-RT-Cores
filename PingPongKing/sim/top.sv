// Board and controls together, as in the MiSTer core
module top #(parameter AS_MAME = 0, SHORT = 0)
(
	input clk, reset, pause, rom_wr, use_joy, filter, nv_wr,
	input [4:0] sw1, sw2, input [7:0] sw3, input [5:0] sys, p1, p2, input [1:0] coins, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [9:0] nv_addr, input [7:0] nv_din, output [7:0] nv_dout, output nv_change,
	input [17:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] m_a, output [7:0] m_dout, output m_mem, m_io, output [7:0] s_a, s_dout, output s_io, l_mr, l_sr, output [7:0] l_mq, l_sq, output adp_wr, output [7:0] adp_d, output s_frame, output signed [15:0] o_fm, o_voice, output [9:0] o_psg    // seen by tb.cpp
);
wire [5:0] c_sys, c_p1, c_p2; wire ce_cpu, c_a, c_b;
controls controls (.clk(clk), .ce(ce_cpu), .reset(reset), .joy_0(joy_0), .joy_1(joy_1), .in_sys(c_sys), .in_p1(c_p1), .in_p2(c_p2), .coin_a(c_a), .coin_b(c_b), .pause());
ppking_board #(AS_MAME, SHORT) board (.*, .in_sys(use_joy ? c_sys : sys), .in_p1(use_joy ? c_p1 : p1), .in_p2(use_joy ? c_p2 : p2), .coin_a(use_joy ? c_a : coins[0]), .coin_b(use_joy ? c_b : coins[1]));
assign o_fm = board.fm, o_voice = 16'(board.speech), o_psg = board.psg, m_a = board.a, m_dout = board.dout, m_mem = board.mem_wr, m_io = board.io_wr, s_a = board.sa[7:0], s_dout = board.sdout, s_io = board.s_iowr,
	adp_wr = board.adp_wr, adp_d = board.pdout, s_frame = board.irq_main,
	l_mr = board.lnk_rd & board.cs_lnk, l_mq = board.lnk_q, l_sr = board.s_rd1 & (board.sa[7:5] == 3'd1), l_sq = board.slnk_q;
endmodule
