module top
(
	input clk, input m_clk, input s_clk, output m_step_o, output s_step_o, input reset, input pause, input as_mame, input osd_flip, input effects_on, input [3:0] h_adj, input [3:0] v_adj, input [1:0] shorter,
	input rom_wr, input [14:0] rom_addr, input [7:0] rom_data, input [7:0] dsw, input [9:0] joy1, input [9:0] joy2,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
wire [7:0] in0, in1;
controls controls (.joy1(joy1), .joy2(joy2), .upright(dsw[2]), .in0(in0), .in1(in1), .pause());
board board (.*);
endmodule
