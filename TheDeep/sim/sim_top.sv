module sim_top
(
	input clk, input z80_clk, input mcu_clk, input snd_clk, input z80_bus, input mcu_bus, input snd_bus, output [5:0] steps, input reset, input pause,
	input dl_wr, input [19:0] dl_a, input [7:0] dl_d, output dl_wait,
	input [7:0] p1, input [7:0] p2, input [2:0] coins, input [7:0] dsw1, input [7:0] dsw2, input [3:0] h_adj, input [3:0] v_adj,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output flip, output signed [15:0] audio
);
wire rom_wr, gfx_wr, gfx_hi, bg_rd, bg_ok, obj_rd, obj_ok;
wire [17:0] rom_a, gfx_a;
wire [15:0] bg_a, obj_a, dq, do_; wire [31:0] bg_q, obj_q;
wire [12:0] sa; wire [3:0] cmd; wire dqml, dqmh;
loader loader (.wr(dl_wr), .addr(dl_a), .rom_wr(rom_wr), .rom_a(rom_a), .gfx_wr(gfx_wr), .gfx_a(gfx_a), .gfx_hi(gfx_hi));
sdram sdram
(
	.clk(clk), .SDRAM_A(sa), .dq_out(do_), .dq_oe(), .dq_in(dq), .SDRAM_DQML(dqml), .SDRAM_DQMH(dqmh),
	.SDRAM_nCS(cmd[3]), .SDRAM_nRAS(cmd[2]), .SDRAM_nCAS(cmd[1]), .SDRAM_nWE(cmd[0]), .SDRAM_BA(), .SDRAM_CKE(),
	.bg_rd(bg_rd), .bg_a(bg_a), .bg_ok(bg_ok), .bg_q(bg_q), .obj_rd(obj_rd), .obj_a(obj_a), .obj_ok(obj_ok), .obj_q(obj_q),
	.wr(gfx_wr), .wr_a(gfx_a), .wr_hi(gfx_hi), .wr_d(dl_d), .busy(dl_wait)
);
sdram_model model (.clk(clk), .a(sa), .command(cmd), .d(do_), .dqmh(dqmh), .dqml(dqml), .q(dq));
board board
(
	.clk(clk), .z80_clk(z80_clk), .mcu_clk(mcu_clk), .snd_clk(snd_clk), .z80_bus(z80_bus), .mcu_bus(mcu_bus), .snd_bus(snd_bus), .steps(steps), .reset(reset), .pause(pause), .rom_wr(rom_wr), .rom_addr(rom_a), .rom_data(dl_d),
	.bgrom_a(bg_a), .bgrom_rd(bg_rd), .bgrom_ok(bg_ok), .bgrom_q(bg_q), .objrom_a(obj_a), .objrom_rd(obj_rd), .objrom_ok(obj_ok), .objrom_q(obj_q),
	.p1(p1), .p2(p2), .coins(coins), .dsw1(dsw1), .dsw2(dsw2), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .flip(flip), .audio(audio)
);
endmodule
