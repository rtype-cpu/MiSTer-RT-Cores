module top
(
	input clk, cpu_clk, output cpu_step, input reset, pause, as_mame, irq_ext, no_filter, real_timer, input [1:0] game,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data,
	input raw, input [7:0] raw0, raw1, raw2, dsw1, dsw2,       // ports as in MAME, without controls.sv
	input [12:0] joy1, joy2, input turn, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output signed [15:0] audio
);
wire [7:0] in0, in1, in2, in3;
wire upright = game == 3 ? dsw1[3] : game == 2 ? dsw1[7] : dsw2[0];
wire stopped;
controls controls(.clk(clk), .reset(reset), .hold(stopped), .game(game), .upright(upright), .joy1(joy1), .joy2(joy2), .in0(in0), .in1(in1), .in2(in2), .in3(in3), .pause());
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .cpu_step(cpu_step), .irq_ext(irq_ext), .no_filter(no_filter), .real_timer(real_timer), .reset(reset), .pause(pause), .stopped(stopped), .as_mame(as_mame), .game(game),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.dsw1(dsw1), .dsw2(dsw2), .in0(raw ? raw0 : in0), .in1(raw ? raw1 : in1), .in2(raw ? raw2 : in2), .in3(8'd0),
	.turn(turn), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
