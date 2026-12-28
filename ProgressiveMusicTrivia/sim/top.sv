module top
(
	input clk, cpu_clk, ay_clk, output cpu_step, ay_step, input reset, pause, as_mame, nmi_frame,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data,
	input nv_wr, input [10:0] nv_addr, input [7:0] nv_din,
	input raw, input [7:0] raw0, raw1,       // ports as in MAME, without controls.sv
	input [11:0] joy1, joy2, input osd_flip, service_on, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio
);
wire [7:0] in0, in1;
wire coin;
controls controls(.clk(clk), .reset(reset), .hold(pause), .joy1(joy1), .joy2(joy2), .service_on(service_on), .in0(in0), .in1(in1), .coin(coin), .pause());
music_board board
(
	.clk(clk), .cpu_clk(cpu_clk), .ay_clk(ay_clk), .cpu_step(cpu_step), .ay_step(ay_step), .nmi_frame(nmi_frame), .reset(reset), .pause(pause), .as_mame(as_mame),
	.rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in0(raw ? raw0 : in0), .in1(raw ? raw1 : in1), .coin(coin & ~raw), .osd_flip(osd_flip), .h_adj(h_adj), .v_adj(v_adj),
	.nv_wr(nv_wr), .nv_addr(nv_addr), .nv_din(nv_din), .nv_dout(),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
