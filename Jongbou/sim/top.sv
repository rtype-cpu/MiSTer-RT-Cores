// Board and controls together, wired as in Arcade-Jongbou.sv
module top
(
	input clk, reset, pause, loading, rom_wr, use_joy, flip, set2, mame,
	input [7:0] dsw, input [3:0] btn, d1, d2, input [1:0] cn, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [7:0] stick, pot, input [8:0] spin, input [24:0] mouse, input [1:0] pad_speed, spin_sens,
	input [18:0] rom_addr, input [7:0] rom_data,
	output vbl_tick, ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output [15:0] audio, output [3:0] c1, c2,
	input [7:0] s_bgc, input s_flip, output [11:0] s_rgb
);
dial dial_1 (.*, .reset(reset | loading), .frame(vbl_tick), .left(joy_0[1]), .right(joy_0[0]), .reverse(1'b0), .count(c1));
dial dial_2 (.*, .reset(reset | loading), .frame(vbl_tick), .left(joy_1[1]), .right(joy_1[0]), .stick(8'd0), .pot(8'd0), .spin(9'd0), .reverse(1'b0), .count(c2));
wire [9:0] j = joy_0[9:0] | joy_1[9:0];
jongbou_board board (.*, .buttons(use_joy ? {joy_1[4], joy_0[4], j[6], j[5]} : btn), .dial1(use_joy ? c1 : d1), .dial2(use_joy ? c2 : d2), .coin(use_joy ? j[8:7] : cn));
// A second picture circuit. Its memory is filled by tb.cpp at the start of the blanking and stays the same until the next,
// as MAME sees it.
video snap
(
	.clk(clk), .reset(reset | loading), .cpu_a(12'd0), .cpu_d(16'd0), .cpu_we(2'd0), .cpu_q(), .bgc(s_bgc), .board_flip(s_flip), .flip(flip), .h_adj(h_adj), .v_adj(v_adj),
	.wr_col(board.wr_col), .wr_ga(board.wr_ga), .wr_gb(board.wr_gb), .wr_pal(board.wr_pal), .rom_addr(board.part[16:0]), .rom_data(rom_data),
	.vbl_tick(), .ce_pix(), .rgb(s_rgb), .hblank(), .vblank(), .hsync(), .vsync()
);
endmodule
