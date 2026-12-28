// Simulation only: registers for the inputs, so that Verilator has nothing to
// work out between two clocks, a separate clock for the processors, and a
// plain memory in place of the SDRAM (sdram_test.sh checks the real one).
module top
(
	input clk, input cpu_clk, input bus_clk, input snd_clk, input ym_clk, output [2:0] div_o,
	input reset, input pause, input mame_rate, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [19:0] rom_addr, input [7:0] rom_data,
	input [7:0] dsw1, input [7:0] dsw2, input [7:0] in_p1, input [7:0] in_p2, input [7:0] in_start, input [1:0] coin,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_rate, r_wr;
reg [3:0] r_h, r_v;
reg [19:0] r_addr;
reg [7:0] r_data, r_dsw1, r_dsw2, r_p1, r_p2, r_start;
reg [1:0] r_coin;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_rate <= mame_rate; r_wr <= rom_wr; r_h <= h_adj; r_v <= v_adj;
	r_addr <= rom_addr; r_data <= rom_data; r_dsw1 <= dsw1; r_dsw2 <= dsw2; r_p1 <= in_p1; r_p2 <= in_p2; r_start <= in_start; r_coin <= coin;
end
wire b_wr, g_wr, gfx_rd; wire [17:0] g_a, gfx_a; wire [15:0] g_d;
loader loader (.clk(clk), .wr(r_wr), .addr(r_addr), .data(r_data), .rom_wr(b_wr), .gfx_wr(g_wr), .gfx_a(g_a), .gfx_d(g_d));
reg [15:0] mem[0:262143];
reg [63:0] gfx_q;
reg  [8:0] late = 0;
always @(posedge clk) begin
	if (g_wr) mem[g_a] <= g_d;
	late <= {late[7:0], gfx_rd};
	if (late[7]) gfx_q <= {mem[gfx_a], mem[gfx_a | 18'd1], mem[gfx_a | 18'd32], mem[gfx_a | 18'd33]};
end
board board
(
	.clk(clk), .cpu_clk(cpu_clk), .bus_clk(bus_clk), .snd_clk(snd_clk), .ym_clk(ym_clk), .div_o(div_o),
	.reset(r_reset), .pause(r_pause), .mame_rate(r_rate), .h_adj(r_h), .v_adj(r_v),
	.rom_wr(b_wr), .rom_addr(r_addr[17:0]), .rom_data(r_data), .gfx_rd(gfx_rd), .gfx_a(gfx_a), .gfx_ok(late[8]), .gfx_q(gfx_q),
	.dsw1(r_dsw1), .dsw2(r_dsw2), .in_p1(r_p1), .in_p2(r_p2), .in_start(r_start), .coin(r_coin),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
endmodule
