// Simulation: the buttons and the board together, 12.288 MHz (2 clocks for a dot)
// SPDX-License-Identifier: GPL-3.0-or-later
module pause_top
(
	input clk, cpu_clk, snd_clk, reset, pause, output cpu_step, snd_step, stopped,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data, input [13:0] joy
);
wire [7:0] p1, p2;
controls #(.PULSE(23'd1228800)) controls (.clk(clk), .reset(reset), .stopped(stopped), .joy1(joy), .joy2(14'd0), .cocktail(1'b0), .in_p1(p1), .in_p2(p2), .pause());
superwng_board #(.DOT(2)) board
(
	.clk(clk), .cpu_clk(cpu_clk), .snd_clk(snd_clk), .cpu_step(cpu_step), .snd_step(snd_step), .reset(reset), .pause(pause), .stopped(stopped), .as_mame(1'b0),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data), .in_p1(p1), .in_p2(p2), .in_dsw1(8'h80), .in_dsw2(8'h07),
	.has_hopper(1'b1), .hopper(), .coin_count(), .turn(1'b0), .h_adj(4'd0), .v_adj(4'd0),
	.ce_pix(), .prom_q(), .hblank(), .vblank(), .hsync(), .vsync(), .audio()
);
endmodule
