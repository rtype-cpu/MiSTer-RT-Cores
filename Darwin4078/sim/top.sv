// Board and controls together, as in the MiSTer core
module top #(parameter SHORT = 0)
(
	input clk, reset, pause, rom_wr, use_joy, flip_sw,
	input [7:0] dsw1, dsw2, p1, p2, input [15:0] joy_0, joy_1, input [3:0] h_adj, v_adj,
	input [18:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output signed [15:0] audio,
	output [15:0] s_a, s_sa, output [7:0] s_d, s_sd, output s_wr, s_swr, s_cen, s_frame, s_held, s_rd    // seen by tb.cpp
);
wire [7:0] c_p1, c_p2; wire [2:0] coins; wire ce_cpu;
controls controls (.clk(clk), .ce(ce_cpu), .reset(reset), .cocktail(dsw1[5]), .joy_0(joy_0), .joy_1(joy_1), .in_p1(c_p1), .in_p2(c_p2), .coins(coins), .pause());
darwin_board #(SHORT) board (.*, .dsw2(use_joy ? {coins, dsw2[4:0]} : dsw2), .in_p1(use_joy ? c_p1 : p1), .in_p2(use_joy ? c_p2 : p2));
assign s_a = board.a, s_d = board.dout, s_wr = board.wr, s_frame = board.frame_end;
assign s_sa = board.sound.a, s_sd = board.sound.dout, s_swr = board.cen_e & ~board.sound.rnw, s_cen = board.cen_e;
assign s_rd = board.cen_e & board.rnw;
`ifdef OLDPAUSE
assign s_held = board.pause;
`else
assign s_held = board.held;
`endif
endmodule
