// The board and the shorter picture behind it, for test_shorter.cpp
module shorter_top
(
	input clk, reset, pause, t9000, rom_wr, nv_we, osd_flip,
	input [15:0] rom_addr, input [7:0] rom_data, dsw, in_system, in_a, in_b, nv_din, input [11:0] nv_addr,
	input [3:0] h_adj, v_adj, input [1:0] mode,
	output ce0, hb0, vb0, hs0, vs0, output [23:0] rgb0, output stopped,
	output ce1, hb1, vb1, hs1, vs1, output [23:0] rgb1
);
tristar_board board
(
	.clk(clk), .reset(reset), .pause(pause), .stopped(stopped), .t9000(t9000), .no_wait(1'b0),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.dsw(dsw), .in_system(in_system), .in_a(in_a), .in_b(in_b), .lamps(),
	.osd_flip(osd_flip), .h_adj(h_adj), .v_adj(v_adj),
	.ce_pix(ce0), .rgb(rgb0), .hblank(hb0), .vblank(vb0), .hsync(hs0), .vsync(vs0), .audio(),
	.nv_addr(nv_addr), .nv_din(nv_din), .nv_we(nv_we), .nv_dout(), .nv_dirty()
);
shorter_picture shorter
(
	.clk(clk), .mode(mode), .ce_in(ce0), .rgb_in(rgb0), .hblank_in(hb0), .vblank_in(vb0), .hsync_in(hs0), .vsync_in(vs0),
	.ce(ce1), .rgb(rgb1), .hblank(hb1), .vblank(vb1), .hsync(hs1), .vsync(vs1)
);
endmodule
