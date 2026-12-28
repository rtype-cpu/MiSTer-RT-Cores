// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and separate clocks for the processors.
module top
(
	input clk, input cpu_clk, input scpu_clk, input bus_clk, input snd_clk, input pic_clk, output [3:0] count_o,
	input reset, input pause, input osd_flip, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [17:0] rom_addr, input [7:0] rom_data,
	input use_joy, input [10:0] joy,         // through controls.sv, as in the MiSTer core
	input [7:0] dsw1, input [7:0] dsw2, input [7:0] in_system, input [7:0] in_p1, input [7:0] in_p2,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_flip, r_wr;
reg [3:0] r_h, r_v;
reg [17:0] r_addr;
reg [7:0] r_data, r_dsw1, r_dsw2, r_p1, r_p2;
reg [7:0] r_sys;
wire frame;
wire [7:0] c_sys, c_p1, c_p2;
reg [10:0] r_joy;
always @(posedge clk) r_joy <= joy;
controls controls (.clk(clk), .reset(r_reset), .frame(frame), .joy_0(r_joy), .joy_1(11'd0), .in_system(c_sys), .in_p1(c_p1), .in_p2(c_p2), .pause());
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_flip <= osd_flip; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw1 <= dsw1; r_dsw2 <= dsw2; r_sys <= in_system; r_p1 <= in_p1; r_p2 <= in_p2;
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .scpu_clk(scpu_clk), .bus_clk(bus_clk), .snd_clk(snd_clk), .pic_clk(pic_clk), .count_o(count_o),
	.reset(r_reset), .pause(r_pause), .osd_flip(r_flip), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dsw1(r_dsw1), .dsw2(r_dsw2), .in_system(use_joy ? c_sys : r_sys), .in_p1(use_joy ? c_p1 : r_p1), .in_p2(use_joy ? c_p2 : r_p2), .frame(frame),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
