// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks.
module top
(
	input clk, input reset, input pause, input osd_flip, input [3:0] h_adj, input [3:0] v_adj, input meteors,
	input rom_wr, input [14:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw, input [7:0] in_p1, input [7:0] in_p2,
	output ce_pix, output [2:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_flip, r_met, r_wr;
reg [3:0] r_h, r_v;
reg [14:0] r_addr;
reg [7:0] r_data, r_dsw, r_p1, r_p2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_flip <= osd_flip; r_met <= meteors; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw <= dsw; r_p1 <= in_p1; r_p2 <= in_p2;
end
board board
(
	.clk(clk), .reset(r_reset), .pause(r_pause), .osd_flip(r_flip), .h_adj(r_h), .v_adj(r_v), .meteors(r_met),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dsw(r_dsw), .in_p1(r_p1), .in_p2(r_p2),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
