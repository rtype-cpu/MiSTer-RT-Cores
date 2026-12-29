// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and separate clocks for the processors.
module top
(
	input clk, input cpu_clk, input bus_clk, input ay_clk, output [3:0] count_o, input tick_ext, input tick_in,
	input reset, input pause, input flip, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [18:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw1, input [7:0] dsw2, input [7:0] in_system, input [7:0] in_p1, input [7:0] in_p2,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio_l, output [15:0] audio_r
);
reg r_reset, r_pause, r_flip, r_wr;
reg [3:0] r_h, r_v;
reg [18:0] r_addr;
reg [7:0] r_data, r_dsw1, r_dsw2, r_sys, r_p1, r_p2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_flip <= flip; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw1 <= dsw1; r_dsw2 <= dsw2; r_sys <= in_system; r_p1 <= in_p1; r_p2 <= in_p2;
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .bus_clk(bus_clk), .ay_clk(ay_clk), .count_o(count_o), .tick_ext(tick_ext), .tick_in(tick_in),
	.reset(r_reset), .pause(r_pause), .flip(r_flip), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dsw1(r_dsw1), .dsw2(r_dsw2), .in_system(r_sys), .in_p1(r_p1), .in_p2(r_p2),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio_l(audio_l), .audio_r(audio_r)
);
endmodule
