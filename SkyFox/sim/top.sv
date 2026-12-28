// Simulation only: the board with its sprite ROM and a model of the memory chip
module top
(
	input clk, input mcpu_clk, input scpu_clk, input fm_clk, output mcpu_go, output scpu_go, output fm_go,
	input reset, input pause, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [19:0] rom_addr, input [7:0] rom_data,
	input [7:0] in_joy, input [7:0] dsw0, input [7:0] dsw1, input [7:0] dsw2, input coin,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_coin;
reg [3:0] r_h, r_v;
reg [7:0] r_joy, r_d0, r_d1, r_d2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_coin <= coin; r_h <= h_adj; r_v <= v_adj;
	r_joy <= in_joy; r_d0 <= dsw0; r_d1 <= dsw1; r_d2 <= dsw2;
end
wire        spr_line, spr_rd, spr_taken, spr_burst;
wire [18:3] spr_a;
wire  [2:0] spr_len;
wire [15:0] spr_q, dq_out, dq_in;
wire [12:0] a;
wire  [3:0] command;
board board
(
	.clk(clk), .mcpu_clk(mcpu_clk), .scpu_clk(scpu_clk), .fm_clk(fm_clk), .mcpu_go(mcpu_go), .scpu_go(scpu_go), .fm_go(fm_go),
	.reset(r_reset), .pause(r_pause), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in_joy(r_joy), .dsw0(r_d0), .dsw1(r_d1), .dsw2(r_d2), .coin(r_coin), .h_adj(r_h), .v_adj(r_v),
	.spr_line(spr_line), .spr_rd(spr_rd), .spr_a(spr_a), .spr_len(spr_len), .spr_taken(spr_taken), .spr_burst(spr_burst), .spr_q(spr_q),
	.ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
// the sprites are put straight into the model by tb, except with "load"
wire [19:0] spr_wa = rom_addr - 20'h20000;
sprite_rom sprite_rom
(
	.clk(clk), .SDRAM_A(a), .dq_out(dq_out), .dq_oe(), .dq_in(dq_in), .SDRAM_DQML(), .SDRAM_DQMH(),
	.SDRAM_nCS(command[3]), .SDRAM_nRAS(command[2]), .SDRAM_nCAS(command[1]), .SDRAM_nWE(command[0]), .SDRAM_BA(), .SDRAM_CKE(),
	.line(spr_line), .rd(spr_rd), .rd_addr(spr_a), .rd_len(spr_len), .taken(spr_taken), .burst(spr_burst), .dout(spr_q),
	.wr(rom_wr && rom_addr >= 20'h20000 && rom_addr < 20'h80000), .wr_addr(spr_wa[18:0]), .din(rom_data), .busy()
);
sdram_model chip (.clk(clk), .a(a), .command(command), .d(dq_out), .q(dq_in));
endmodule
