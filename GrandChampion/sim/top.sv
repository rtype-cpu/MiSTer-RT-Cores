// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and separate clocks for the processors.
module top
(
	input clk, input ras_clk, input pic_clk, input aud_clk, input cpu_clk, input bus_clk, input snd_clk, input snd_bus, output cpu_go, output bus_go, output snd_go,
	input mame, input [1:0] skip, input scan,
	input reset, input pause, input flip, input low, input [3:0] h_adj, input [3:0] v_adj, input [1:0] trim, input dark,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [7:0] accel, input [7:0] wheel, input [7:0] dswa, input [7:0] dswb, input [7:0] in6,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset = 1, r_pause = 0, r_flip = 0, r_low = 0, r_wr = 0, r_mame = 0;
reg [3:0] r_h, r_v;
reg [1:0] r_trim;
reg [16:0] r_addr;
reg [7:0] r_data, r_accel, r_wheel, r_dswa, r_dswb, r_in6;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_mame <= mame; r_flip <= flip; r_low <= low; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj; r_trim <= trim;
	r_addr <= rom_addr; r_data <= rom_data; r_accel <= accel; r_wheel <= wheel; r_dswa <= dswa; r_dswb <= dswb; r_in6 <= in6;
end
board board
(
	.clk(clk), .ras_clk(ras_clk), .pic_clk(pic_clk), .aud_clk(aud_clk), .cpu_clk(cpu_clk), .bus_clk(bus_clk), .snd_clk(snd_clk), .snd_bus(snd_bus), .cpu_go(cpu_go), .bus_go(bus_go), .snd_go(snd_go), .mame(r_mame), .skip(skip), .scan(scan),
	.reset(r_reset), .pause(r_pause), .flip(r_flip), .low_rate(r_low), .h_adj(r_h), .v_adj(r_v), .trim(r_trim), .dark(dark),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data),
	.accel(r_accel), .wheel(r_wheel), .dswa(r_dswa), .dswb(r_dswb), .in6(r_in6),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
