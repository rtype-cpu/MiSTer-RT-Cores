// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and a separate clock for the processors.
module top
(
	input clk, input cpu_clk, input bus_clk, output [2:0] cdiv_o,
	input reset, input pause, input mame_rate, input osd_flip, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw1, input [7:0] dsw2, input [7:0] in_joy, input [7:0] in_system,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_rate, r_flip, r_wr;
reg [3:0] r_h, r_v;
reg [16:0] r_addr;
reg [7:0] r_data, r_dsw1, r_dsw2, r_sys, r_joy;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_rate <= mame_rate; r_flip <= osd_flip; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw1 <= dsw1; r_dsw2 <= dsw2; r_sys <= in_system; r_joy <= in_joy;
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .bus_clk(bus_clk), .cdiv_o(cdiv_o),
	.reset(r_reset), .pause(r_pause), .mame_rate(r_rate), .osd_flip(r_flip), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dsw1(r_dsw1), .dsw2(r_dsw2), .in_joy(r_joy), .in_system(r_sys),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
