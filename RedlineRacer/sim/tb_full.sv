// The whole of game_mem with a model of the memory chip
module tb_full
(
	input clk, m_clk, m_pre, s_clk, s_pre, output m_step, s_step, input reset, pause, input rom_wr, input [19:0] rom_addr, input [7:0] rom_data, output rom_wait,
	input nv_wr, input [14:0] nv_addr, input [7:0] nv_data, output [7:0] nv_q, output nv_changed, input locked, load,
	input [7:0] joy0, joy1, input [15:0] ana0, ana1, pedal0, pedal1, input [24:0] mouse, input [1:0] pad_speed,
	input original, flip, input [3:0] h_adj, v_adj,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [15:0] audio, output px_end, output [31:0] bad,
	output px_we, output [8:0] px_x, output [7:0] px_y, px_c, output [7:0] wheel1, wheel2, output [2:0] gas1, gas2, output coin1, output [5:0] owed, output late, output [31:0] w_wait, w_all
);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba; wire dqml, dqmh, ncs, nras, ncas, nwe, cke;
wire start1, start2, service, coin2;
controls controls (.clk(clk), .reset(reset), .frame(px_end), .joy0(joy0), .joy1(joy1), .ana0(ana0), .ana1(ana1), .pedal0(pedal0), .pedal1(pedal1), .spin0(9'd0), .spin1(9'd0), .pad0(8'd0), .pad1(8'd0), .mouse(mouse), .pad_speed(pad_speed), .ball_speed(2'd0), .*);
game_mem game (.as_mame(1'b0), .SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(dqml), .SDRAM_DQMH(dqmh), .SDRAM_nCS(ncs), .SDRAM_nRAS(nras), .SDRAM_nCAS(ncas), .SDRAM_nWE(nwe), .SDRAM_CKE(cke), .*);
sdram_model chip (.clk(clk), .dq(dq), .a(a), .ba(ba), .dqm({dqmh, dqml}), .ras_n(nras), .cas_n(ncas), .we_n(nwe));
assign bad = chip.bad, m_step = game.board.m_step, s_step = game.board.s_step;
assign {px_we, px_x, px_y, px_c} = {game.px_we, game.px_x, game.px_y, game.px_c};
assign owed = game.board.mstep.owed;
// a map byte that comes after it was needed
reg want = 0; reg late_r = 0; assign late = late_r;
always @(posedge clk) begin late_r <= 0; if (game.board.next & game.sdram.map_w) late_r <= 1; if (game.board.next & game.sdram.op == 1) late_r <= 1; end
reg [31:0] cw = 0, ct = 0; always @(posedge clk) if (game.snd.cce0) begin ct <= ct + 1; if (game.snd.rom_wait) cw <= cw + 1; end
assign w_wait = cw, w_all = ct;
`ifdef CHK
// every program word that a processor takes, against the ROM as it was loaded
reg [7:0] file [0:2**20-1]; always @(posedge clk) if (rom_wr) file[rom_addr] <= rom_data;
longint n[4], bad_n[4]; initial for (int i = 0; i < 4; i++) begin n[i] = 0; bad_n[i] = 0; end
int pics = 0; reg pe = 0, mrd = 0, srd = 0;
task check(input int i, input [15:0] got, want, input [19:0] at); begin n[i] <= n[i] + 1; if (got !== want) begin bad_n[i] <= bad_n[i] + 1; if (bad_n[i] < 5) $display("processor %0d wrong at %05x: %04x, ROM %04x, picture %0d", i, at, got, want, pics); end end endtask
wire m_go = game.board.m_step & game.board.m_rom_rd & ~reset;
wire s_go = game.board.s_step & game.board.s_rom_rd & ~reset & game.board.mcont[0];
wire [19:0] mat = {3'd0, game.board.m_rom_a};
`ifdef RL
wire [19:0] sat = {3'd0, game.board.s_rom_a} + 20'h20000;
reg dm = 0; reg [16:0] dra;
wire [19:0] nat = {3'd0, game.snd.a[16:1], 1'b0} + 20'h6C080, dat = {3'd0, dra} + 20'h6C080;
`else
wire [19:0] sat = {3'd0, game.board.s_rom_a} + 20'h1C000;
`endif
always @(posedge clk) begin
	pe <= px_end;
	if (px_end & ~pe) begin pics <= pics + 1; if (pics % 100 == 99) begin $display("picture %0d words compared / wrong: master %0d / %0d slave %0d / %0d sound %0d / %0d converter %0d / %0d, garbage given %0d %0d", pics + 1, n[0], bad_n[0], n[1], bad_n[1], n[2], bad_n[2], n[3], bad_n[3],
`ifdef RL
		game.snd.cache.hits, game.board.battery.hits); $fflush(); end end
	dra <= game.snd.dma_ra;
	if (game.snd.rd & game.snd.s_rom) check(2, game.snd.din, {file[nat + 1], file[nat]}, nat);
	if (game.snd.dma_out) check(3, {8'd0, game.snd.dma_d}, {8'd0, file[dat]}, dat);
`else
		0, game.board.battery.hits); $fflush(); end end
`endif
	if (m_go) check(0, {8'd0, game.board.mi}, {8'd0, file[mat]}, mat);
	if (s_go) check(1, {8'd0, game.board.si}, {8'd0, file[sat]}, sat);
end
`endif
endmodule
