module top #(parameter DOT = 2)
(
	input clk, input cpu_clk, output cpu_step, input reset, input pause, input as_mame, input osd_flip, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [15:0] rom_addr, input [7:0] rom_data, input [7:0] dsw1, input [7:0] dsw2, input [10:0] joy1, input [10:0] joy2,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
wire [7:0] in1, in2;
controls controls (.joy1(joy1), .joy2(joy2), .upright(dsw2[0]), .in1(in1), .in2(in2), .pause());
board #(.DOT(DOT)) board (.*);
endmodule
