// The board with the coin button of rtl/controls.sv, for tb_board's COINS test.
module coins #(
	parameter int DIV = 7, HT = 448, VT = 268, LEAD = 2,
	parameter bit AS_MAME = 0          // simulation: MAME's timing and omissions
) (
	input  logic         clk,          // 50.11 MHz
	input  logic         clk2x,        // 100.23 MHz, same PLL
	input  logic         reset,
	input  logic         pause,
	output logic         paused,       // the game stands still, whole pictures long
	input  logic         coin,         // the coin button
	input  logic [15:0]  in0, in1, dsw,
	input  logic [3:0]   hpos,         // added: moves the picture, 2 dots a step, signed

	output logic         prg_req, output logic [17:0] prg_ra, input logic prg_ok, input logic [63:0] prg_rd,
	output logic         b0_req, b1_req, fg_req, b0_bank, b1_bank,
	output logic [15:0]  b0_ra, b1_ra, output logic [13:0] fg_ra,
	input  logic         b0_ok, b1_ok, fg_ok, input logic [63:0] tile_rd,
	output logic         sp_req, output logic [17:0] sp_ra, input logic sp_ok, input logic [63:0] sp_rd,
	output logic         snd_req, output logic [18:0] snd_ra, input logic snd_ok, input logic [63:0] snd_rd,

	// settings memory for the HPS (clk)
	input  logic [5:0]   nv_a, input logic nv_we, input logic [15:0] nv_d, output logic [15:0] nv_q,
	output logic         nv_changed,

	output logic         ce_pix, hb, vb, hs, vs,
	output logic [7:0]   r, g, b,
	output logic signed [15:0] audio,
	output logic [3:0]   late,
	output logic [15:0]  dbg_words,
	output logic [23:0]  dbg_addr,
	output logic         dbg_halted, dbg_wdog, dbg_we,
	output logic [15:0]  dbg_d
);	wire [15:0] c1;
`ifdef COINS_FREE
	wire hold = 0;                     // as before the fix: pulses run on during a pause
`else
	wire hold = paused;
`endif
	controls u_ctl (.clk, .reset, .paused(hold), .joy0({17'd0, coin, 14'd0}), .joy1(0), .ps2_key(0), .in0(), .in1(c1), .pause());
	board #(.DIV(DIV), .HT(HT), .VT(VT), .LEAD(LEAD), .AS_MAME(AS_MAME)) u_board (.*, .in1(in1 & c1));
endmodule
