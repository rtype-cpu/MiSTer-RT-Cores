// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, and a separate clock for the processors.
module top
(
	input clk, input cpu_clk, input bus_clk, input mame_t, output [2:0] div_o,
	input reset, input pause, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [16:0] rom_addr, input [7:0] rom_data,
	input [7:0] dswa, input [7:0] dswb, input [7:0] in2, input [7:0] in3, input flip,
	input [10:0] nv_addr, input [7:0] nv_din, input nv_we, output [7:0] nv_dout, output nv_changed, input nv_saved,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_wr;
reg [3:0] r_h, r_v;
reg [16:0] r_addr;
reg [7:0] r_data, r_d1, r_d2, r_i0 = 8'hFF, r_i1 = 8'hFF;
reg r_f;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_d1 <= dswa; r_d2 <= dswb; r_i0 <= in2; r_i1 <= in3; r_f <= flip;
end
// the coin buttons go through the same circuit as in the core, but not when
// compared with MAME
wire coin1, coin2;
coin_pulse pulse1(.clk(clk), .vblank(vblank), .pause(r_pause), .press(~r_i1[3]), .coin(coin1));
coin_pulse pulse2(.clk(clk), .vblank(vblank), .pause(r_pause), .press(~r_i1[4]), .coin(coin2));

board board
(
	.clk(clk), .cpu_clk(cpu_clk), .bus_clk(bus_clk), .mame_t(mame_t), .div_o(div_o),
	.reset(r_reset), .pause(r_pause), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(r_wr), .rom_addr(r_addr), .rom_data(r_data), .dswa(r_d1), .dswb(r_d2), .in2(r_i0), .in3(mame_t ? r_i1 : {r_i1[7:5], ~coin2, ~coin1, r_i1[2:0]}), .flip(r_f),
	.nv_addr(nv_addr), .nv_din(nv_din), .nv_we(nv_we), .nv_dout(nv_dout), .nv_changed(nv_changed), .nv_saved(nv_saved),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
