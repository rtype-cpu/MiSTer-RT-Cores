module top
(
	input clk, cpu_clk, ay_clk, output cpu_step, ay_step, input reset, pause, as_mame, input [3:0] key,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data,
	input raw, input [7:0] raw0, raw1, raw2,       // ports as in MAME, without controls.sv
	input [13:0] joy1, joy2, input [7:0] dsw, input osd_flip, input longer, input [3:0] h_adj, v_adj,
	input nv_wr, input [10:0] nv_addr, input [7:0] nv_din, output [7:0] nv_dout,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio, output lockout
);
wire [7:0] in0, in1, in2;
wire poll;
controls controls(.clk(clk), .reset(reset), .poll(poll), .books_tap(1'b0), .service_tap(1'b0), .joy1(joy1), .joy2(joy2), .upright(dsw[6]), .lockout(lockout), .in0(in0), .in1(in1), .in2(in2), .pause());
trivia_board board
(
	.clk(clk), .cpu_clk(cpu_clk), .ay_clk(ay_clk), .cpu_step(cpu_step), .ay_step(ay_step), .reset(reset), .pause(pause), .as_mame(as_mame), .key(key), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in0(raw ? raw0 : in0), .in1(raw ? raw1 : in1), .in2(raw ? raw2 : in2), .dsw(dsw), .osd_flip(osd_flip), .longer(longer), .h_adj(h_adj), .v_adj(v_adj), .lockout(lockout), .poll(poll),
	.nv_wr(nv_wr), .nv_addr(nv_addr), .nv_din(nv_din), .nv_dout(nv_dout),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
