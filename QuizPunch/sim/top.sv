// Simulation: the board together with a memory chip, as on the MiSTer
module top
(
	input clk, cpu_clk, ym_clk, mcu_clk, pre, nclk, input [31:0] now, output chip_busy, output cpu_step, ym_step, mcu_step, input reset, locked, second, pause_in, output pause,
	input rom_load, rom_wr, input [19:0] rom_addr, input [7:0] rom_data, output rom_wait,
	input nv_wr, input [6:0] nv_addr, input [7:0] nv_din, output [7:0] nv_dout, output nv_changed,
	input [7:0] in_dsw, in_p, in_sys, input coin_part, button, output coin, input turn, input [3:0] h_adj, v_adj, input [1:0] shorter,
	output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output signed [15:0] audio,
	output [15:0] m_a, s_a, output [7:0] m_do, s_do, m_di, s_di, output m_m1, m_io, m_rd, m_wr, m_int, s_m1, s_io, s_rd, s_wr, s_int, s_nmi, output [9:0] m_h, output [8:0] m_v, output [31:0] c_bad, c_refs, output reg [31:0] words = 0, wrong = 0
);
assign {m_h, m_v, c_bad, c_refs} = {board.h, board.v, chip.bad, chip.refs};
assign {m_a, m_do, m_di, m_m1, m_io, m_rd, m_wr, m_int} = {board.a, board.dout, board.din, board.m1_n, board.iorq_n, board.rd_n, board.wr_n, board.maincpu.u0.intcycle};
assign {s_a, s_do, s_di, s_m1, s_io, s_rd, s_wr, s_int, s_nmi} = {board.sound.a, board.sound.dout, board.sound.din, board.sound.m1_n, board.sound.iorq_n, board.sound.rd_n, board.sound.wr_n, board.sound.cpu.u0.intcycle, board.sound.cpu.u0.nmicycle};
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
wire looked;
coins coins (.clk(clk), .reset(reset), .looked(looked), .button(button), .coin(coin));
quizpun_board board (.*, .in_sys(coin_part ? {in_sys[7:2], ~coin, in_sys[0]} : in_sys), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
sdram_chip chip (.nclk(nclk), .now(now), .busy(chip_busy), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .cmd({nCS, nRAS, nCAS, nWE}));
// Every word the picture gets from the SDRAM against the ROM as it was loaded
reg [7:0] file[0:655359]; reg [24:0] ad_own = 0, ad_old = 0;
wire [19:0] w0 = {ad_old[19:3], 3'd0}, c0 = {ad_own[19:1], 1'b0};
always @(posedge clk) begin
	if (rom_wr && rom_addr < 20'hA0000) file[rom_addr] <= rom_data;
	if (board.turn_now) begin ad_own <= board.ad; ad_old <= ad_own; end
	if (board.q_ok && board.own_old == 2'd2) begin words <= words + 1; if (board.q != {file[w0+7], file[w0+6], file[w0+5], file[w0+4], file[w0+3], file[w0+2], file[w0+1], file[w0]}) wrong <= wrong + 1; end
	else if (board.q0_ok && board.own == 2'd3) begin words <= words + 1; if (board.q0 != {file[c0+1], file[c0]}) wrong <= wrong + 1; end
end
endmodule
