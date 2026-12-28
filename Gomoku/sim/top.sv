module top
(
	input clk, input m_clk, output m_step_o, input reset, input pause, input as_mame, input osd_flip, input slow_lines, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [14:0] rom_addr, input [7:0] rom_data, input [15:0] sw, input [10:0] joy1, input [10:0] joy2,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
wire [7:0] in0, in1;
controls controls (.joy1(joy1), .joy2(joy2), .upright(sw[12]), .in0(in0), .in1(in1), .pause());
board board (.dsw(sw[7:0]), .*);
endmodule
