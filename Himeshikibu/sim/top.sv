// Simulation only: the board with its sprite ROM and a model of the memory chip
module top
(
	input clk, input mcpu_clk, input scpu_clk, input fm_clk, output mcpu_go, output scpu_go, output fm_go,
	input reset, input pause, input [3:0] h_adj, input [3:0] v_adj,
	input rom_wr, input [19:0] rom_addr, input [7:0] rom_data,
	input [7:0] in_p1, input [7:0] in_p2, input [7:0] in_sys, input use_joy, input [11:0] joy_0, input [11:0] joy_1, input [7:0] dsw1, input [7:0] dsw2, input turn,
	output ce_pix, output [23:0] rgb, output hblank, output vblank, output hsync, output vsync, output [15:0] audio
);
reg r_reset, r_pause, r_turn;
reg [3:0] r_h, r_v;
wire       frame;
reg         r_use;
reg  [11:0] r_j0, r_j1;
wire  [7:0] c_p1, c_p2, c_sys;
controls controls(.clk(clk), .reset(r_reset), .frame(frame), .joy_0(r_j0), .joy_1(r_j1), .in_p1(c_p1), .in_p2(c_p2), .in_sys(c_sys), .pause());
reg [7:0] r_p1, r_p2, r_sys, r_d1, r_d2;
always @(posedge clk) begin
	r_reset <= reset; r_pause <= pause; r_turn <= turn; r_h <= h_adj; r_v <= v_adj;
	r_p1 <= in_p1; r_p2 <= in_p2; r_sys <= in_sys; r_use <= use_joy; r_j0 <= joy_0; r_j1 <= joy_1; r_d1 <= dsw1; r_d2 <= dsw2;
end
wire        spr_line, spr_rd, spr_taken, spr_burst;
wire [19:3] spr_a;
wire  [2:0] spr_len;
wire [15:0] spr_q, dq_out, dq_in;
wire [12:0] a;
wire  [3:0] command;
board board
(
	.clk(clk), .mcpu_clk(mcpu_clk), .scpu_clk(scpu_clk), .fm_clk(fm_clk), .mcpu_go(mcpu_go), .scpu_go(scpu_go), .fm_go(fm_go),
	.reset(r_reset), .pause(r_pause), .rom_wr(rom_wr), .rom_addr(rom_addr), .rom_data(rom_data),
	.in_p1(r_use ? c_p1 : r_p1), .in_p2(r_use ? c_p2 : r_p2), .in_sys(r_use ? c_sys : r_sys), .dsw1(r_d1), .dsw2(r_d2), .turn(r_turn), .h_adj(r_h), .v_adj(r_v),
	.spr_line(spr_line), .spr_rd(spr_rd), .spr_a(spr_a), .spr_len(spr_len), .spr_taken(spr_taken), .spr_burst(spr_burst), .spr_q(spr_q),
	.frame(frame), .ce_pix(ce_pix), .rgb(rgb), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync), .audio(audio)
);
// the sprites are put straight into the model by tb, except with "load"
wire [19:0] spr_wa = rom_addr - 20'h40000;
sprite_rom sprite_rom
(
	.clk(clk), .locked(1'b1), .SDRAM_A(a), .dq_out(dq_out), .dq_oe(), .dq_in(dq_in), .SDRAM_DQML(), .SDRAM_DQMH(),
	.SDRAM_nCS(command[3]), .SDRAM_nRAS(command[2]), .SDRAM_nCAS(command[1]), .SDRAM_nWE(command[0]), .SDRAM_BA(), .SDRAM_CKE(),
	.line(spr_line), .rd(spr_rd), .rd_addr(spr_a), .rd_len(spr_len), .taken(spr_taken), .burst(spr_burst), .dout(spr_q),
	.wr(rom_wr && rom_addr >= 20'h40000), .wr_addr({spr_wa[19:17], spr_wa[15:0], spr_wa[16]}), .din(rom_data), .busy()
);
sdram_model chip (.clk(clk), .a(a), .command(command), .d(dq_out), .q(dq_in));
endmodule
