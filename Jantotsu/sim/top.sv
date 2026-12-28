// Board and controls together, as in the core
module top(input clk, reset, input [17:0] joy1, joy2, input [10:0] ps2_key, input turn, as_mame, pause_in, input [3:0] h_adj, v_adj, output halt, hsync, vsync, output [23:0] panel1, panel2, output [1:0] coins, input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input cpu_clk, output cpu_step, output ce_pix, output [7:0] prom_q, output hblank, vblank, output [3:0] mark1, mark2, output pause, playing);
wire [7:0] key_row; wire [5:0] in_key; wire [1:0] in_coin;
controls #(.MS(18432)) controls (.clk(clk), .joy1(joy1), .joy2(joy2), .ps2_key(ps2_key), .playing(playing), .halt(halt), .turn(turn), .key_row(key_row), .in_key(in_key), .in_coin(in_coin), .mark1(mark1), .mark2(mark2), .pause(pause));
jantotsu_board board (.clk(clk), .cpu_clk(cpu_clk), .cpu_step(cpu_step), .reset(reset), .pause(pause_in), .halt(halt), .as_mame(as_mame), .mame_late(6'd1), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in_dsw1(8'h00), .in_dsw2(8'h47), .in_coin(in_coin), .in_key(in_key), .key_row(key_row), .turn(turn), .h_adj(h_adj), .v_adj(v_adj), .mark1(mark1), .mark2(mark2), .playing(playing),
	.ce_pix(ce_pix), .prom_q(prom_q), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio());
assign panel1 = controls.all1, panel2 = controls.all2, coins = in_coin;
endmodule
