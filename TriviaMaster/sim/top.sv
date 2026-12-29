module top
(
	input clk, cpu_clk, snd_clk, output cpu_step, input reset, pause, as_mame,
	input rom_wr, input [17:0] rom_addr, input [7:0] rom_data,
	input raw, input [7:0] raw0, raw1, input raw_coin,      // ports as in MAME, without controls.sv
	input [7:0] dsw, input [11:0] joy1, joy2, input service_on, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio, output halt
);
assign halt = halted;
wire [7:0] in0, in1;
wire coin, restart, halted;
`ifdef RELEASED
assign halted = pause;
`endif
controls controls(.clk(clk), .reset(reset), .hold(halted), .table_top(dsw[7] & dsw[2]), .turned(dsw[7] & dsw[1]), .joy1(joy1), .joy2(joy2), .service_on(service_on), .in0(in0), .in1(in1), .restart(restart), .coin(coin), .pause());
trivia_board board
(
	.clk(clk), .cpu_clk(cpu_clk), .snd_clk(snd_clk), .cpu_step(cpu_step), .reset(reset | (restart & ~raw)), .pause(pause),
`ifndef RELEASED
	.halted(halted),
`endif
	.as_mame(as_mame),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in0(raw ? raw0 : in0), .in1(raw ? raw1 : in1), .dsw(dsw), .coin(raw ? raw_coin : coin), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
