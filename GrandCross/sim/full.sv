// The board with rtl/mem.sv and the model of the SDRAM chip behind it, in place of the test bench's own memory.
module full #(parameter int DIV = 7, HT = 448, VT = 268, LEAD = 2, parameter bit AS_MAME = 0) (
	input logic init,
	input logic   clk,
	input logic   clk2x,
	input logic   reset,
	input logic   pause,
	output logic  paused,
	input logic  [15:0] in0,
	input logic  [15:0] in1,
	input logic  [15:0] dsw,
	input logic  [3:0] hpos,
	output logic   prg_req,
	output logic  [17:0] prg_ra,
	input logic   prg_ok,
	input logic  [63:0] prg_rd,
	output logic   b0_req,
	output logic   b1_req,
	output logic   fg_req,
	output logic   b0_bank,
	output logic   b1_bank,
	output logic  [15:0] b0_ra,
	output logic  [15:0] b1_ra,
	output logic  [13:0] fg_ra,
	input logic   b0_ok,
	input logic   b1_ok,
	input logic   fg_ok,
	input logic  [63:0] tile_rd,
	output logic   sp_req,
	output logic  [17:0] sp_ra,
	input logic   sp_ok,
	input logic  [63:0] sp_rd,
	output logic   snd_req,
	output logic  [18:0] snd_ra,
	input logic   snd_ok,
	input logic  [63:0] snd_rd,
	input logic  [5:0] nv_a,
	input logic   nv_we,
	input logic  [15:0] nv_d,
	output logic  [15:0] nv_q,
	output logic   nv_changed,
	output logic   ce_pix,
	output logic   hb,
	output logic   vb,
	output logic   hs,
	output logic   vs,
	output logic  [7:0] r,
	output logic  [7:0] g,
	output logic  [7:0] b,
	output logic signed [15:0] audio,
	output logic  [3:0] late,
	output logic  [15:0] dbg_words,
	output logic  [23:0] dbg_addr,
	output logic   dbg_halted,
	output logic   dbg_wdog,
	output logic   dbg_we,
	output logic  [15:0] dbg_d
);
	logic  m_prg_ok;
	logic [63:0] m_prg_rd;
	logic  m_b0_ok;
	logic  m_b1_ok;
	logic  m_fg_ok;
	logic [63:0] m_tile_rd;
	logic  m_sp_ok;
	logic [63:0] m_sp_rd;
	logic  m_snd_ok;
	logic  m_prg_req;
	logic [17:0] m_prg_ra;
	logic  m_b0_req;
	logic  m_b1_req;
	logic  m_fg_req;
	logic  m_b0_bank;
	logic  m_b1_bank;
	logic [15:0] m_b0_ra;
	logic [15:0] m_b1_ra;
	logic [13:0] m_fg_ra;
	logic  m_sp_req;
	logic [17:0] m_sp_ra;
	logic  m_snd_req;
	logic [18:0] m_snd_ra;
	assign prg_req = '0;
	assign prg_ra = '0;
	assign b0_req = '0;
	assign b1_req = '0;
	assign fg_req = '0;
	assign b0_bank = '0;
	assign b1_bank = '0;
	assign b0_ra = '0;
	assign b1_ra = '0;
	assign fg_ra = '0;
	assign sp_req = '0;
	assign sp_ra = '0;
	assign snd_req = '0;
	assign snd_ra = '0;
	board #(.DIV(DIV), .HT(HT), .VT(VT), .LEAD(LEAD), .AS_MAME(AS_MAME)) u_board (.*, .prg_ok(m_prg_ok), .prg_rd(m_prg_rd), .b0_ok(m_b0_ok), .b1_ok(m_b1_ok), .fg_ok(m_fg_ok), .tile_rd(m_tile_rd), .sp_ok(m_sp_ok), .sp_rd(m_sp_rd), .snd_ok(m_snd_ok), .snd_rd(m_tile_rd), .prg_req(m_prg_req), .prg_ra(m_prg_ra), .b0_req(m_b0_req), .b1_req(m_b1_req), .fg_req(m_fg_req), .b0_bank(m_b0_bank), .b1_bank(m_b1_bank), .b0_ra(m_b0_ra), .b1_ra(m_b1_ra), .fg_ra(m_fg_ra), .sp_req(m_sp_req), .sp_ra(m_sp_ra), .snd_req(m_snd_req), .snd_ra(m_snd_ra));
	mem_chip u_mem (.clk, .clk2x, .init, .dl_we(1'b0), .dl_addr(24'd0), .dl_data(16'd0), .dl_busy(), .refreshes(), .bad(), .prg_ok(m_prg_ok), .prg_rd(m_prg_rd), .b0_ok(m_b0_ok), .b1_ok(m_b1_ok), .fg_ok(m_fg_ok), .tile_rd(m_tile_rd), .sp_ok(m_sp_ok), .sp_rd(m_sp_rd), .snd_ok(m_snd_ok), .prg_req(m_prg_req), .prg_ra(m_prg_ra), .b0_req(m_b0_req), .b1_req(m_b1_req), .fg_req(m_fg_req), .b0_bank(m_b0_bank), .b1_bank(m_b1_bank), .b0_ra(m_b0_ra), .b1_ra(m_b1_ra), .fg_ra(m_fg_ra), .sp_req(m_sp_req), .sp_ra(m_sp_ra), .snd_req(m_snd_req), .snd_ra(m_snd_ra));
endmodule
