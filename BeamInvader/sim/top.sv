// Board and controls together, as in the MiSTer core
module top #(parameter DW = 2, MAME_TIMING = 1)
(
	input clk, reset, pause, rom_wr, use_joy, flip, p2_upright, overlay,
	input [2:0] game, input [7:0] dsw, i0, i1, i2, input [15:0] joy, pot, input [3:0] h_adj, v_adj, input [1:0] shorter,
	input [15:0] int_at, v128_at,
	input [14:0] rom_addr, input [7:0] rom_data,
	output ce_pix, hblank, vblank, hsync, vsync, frame, output [23:0] rgb, output [3:0] lamps
);
wire [7:0] c0, c1, c2, pos;
wire halted;
paddle knob (.clk(clk), .reset(reset), .frame(frame & ~halted), .left(joy[1]), .right(joy[0]), .game(game), .pad_speed(2'd0), .spinner(9'd0), .mouse(25'd0),
	.spin_sens(2'd0), .spin_rev(1'b0), .stick(8'd0), .pot(pot[7:0]), .pos(pos));
controls controls (.game(game), .joy(joy), .pos1(pos), .pos2(pos), .dsw(dsw), .in0(c0), .in1(c1), .in2(c2));
beaminv_board #(.DW(DW), .MAME_TIMING(MAME_TIMING)) board
	(.*, .in0(use_joy ? c0 : i0), .in1(use_joy ? c1 : i1), .in2(use_joy ? c2 : i2));
endmodule
