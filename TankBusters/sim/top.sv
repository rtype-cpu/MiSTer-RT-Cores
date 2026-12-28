// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and a separate clock for the processors.
module top
(
	input clk, input cpu_clk, input scpu_clk, input bus_clk, output snd_o, output [2:0] div_o,
	input reset, input pause, input mame_rate, input mame_rules, input osd_flip, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [17:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw, input [7:0] in_joy1, input [7:0] in_joy2, input [7:0] in_system,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_rate, r_rules, r_flip, r_wr;
reg [3:0] r_h, r_v;
reg [17:0] r_addr;
reg [7:0] r_data, r_dsw, r_sys, r_joy1, r_joy2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_rate <= mame_rate; r_rules <= mame_rules; r_flip <= osd_flip; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw <= dsw; r_sys <= in_system; r_joy1 <= in_joy1; r_joy2 <= in_joy2;
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .scpu_clk(scpu_clk), .snd_o(snd_o), .bus_clk(bus_clk), .div_o(div_o),
	.reset(r_reset), .pause(r_pause), .mame_rate(r_rate), .mame_rules(r_rules), .osd_flip(r_flip), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dsw(r_dsw), .in_joy1(r_joy1), .in_joy2(r_joy2), .in_system(r_sys),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
