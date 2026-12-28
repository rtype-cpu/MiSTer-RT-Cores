// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and a separate clock for the processors.
module top
(
	input clk, input cpu_clk, output [2:0] step_o, input [7:0] mame_sync,
	input reset, input pause, input mame_rate, input mame_look, input osd_flip, input hang_fix, input [7:0] irq_late, input [3:0] h_adj, input [3:0] v_adj, input [1:0] shorter,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw0, input [7:0] dsw1, input [7:0] dsw2, input [7:0] in_p1, input [7:0] in_p2, input service,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_rate, r_look, r_flip, r_fix, r_wr, r_svc;
reg [3:0] r_h, r_v;
reg [1:0] r_s;
reg [7:0] r_late;
reg [16:0] r_addr;
reg [7:0] r_data, r_d0, r_d1, r_d2, r_p1, r_p2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_rate <= mame_rate; r_look <= mame_look; r_flip <= osd_flip; r_fix <= hang_fix; r_late <= irq_late; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj; r_s <= shorter;
	r_addr <= rom_addr; r_data <= rom_data; r_d0 <= dsw0; r_d1 <= dsw1; r_d2 <= dsw2; r_p1 <= in_p1; r_p2 <= in_p2; r_svc <= service;
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .step_o(step_o), .mame_sync(mame_sync),
	.reset(r_reset), .pause(r_pause), .mame_rate(r_rate), .mame_look(r_look), .osd_flip(r_flip), .hang_fix(r_fix), .irq_late(r_late), .h_adj(r_h), .v_adj(r_v), .shorter(r_s),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data),
	.dsw0(r_d0), .dsw1(r_d1), .dsw2(r_d2), .in_p1(r_p1), .in_p2(r_p2), .service(r_svc),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
