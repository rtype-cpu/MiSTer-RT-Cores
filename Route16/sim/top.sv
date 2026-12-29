`ifndef DIV
`define DIV 8
`endif
module top
(
	input clk, input cpu_clk, output cpu_step, input b_hold, input reset, input pause, input as_mame, input [2:0] game, input [3:0] h_adj, input [3:0] v_adj, input [1:0] shorter,
	input rom_wr, input [14:0] rom_addr, input [7:0] rom_data, input [7:0] dsw, input [7:0] p1, input [7:0] p2,
	input use_joy, input [9:0] joy1, input [9:0] joy2,
	output ce_pix, output [2:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
wire [7:0] c1, c2;
controls controls (.joy1(joy1), .joy2(joy2), .upright(dsw[5]), .in1(c1), .in2(c2), .pause());
wire [7:0] in1 = use_joy ? c1 : p1, in2 = use_joy ? c2 : p2;
board #(`DIV) board (.*);
endmodule
