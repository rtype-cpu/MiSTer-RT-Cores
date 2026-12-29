// The whole board with the real memory side: rtl/mem.sv, the SDRAM controller
// and the chip model. The samples (DDR3) come from the test bench.
module board_mem (
	input  logic        clk, clk2x, init, reset, pause, first, flip_osd,
	input  logic signed [4:0] hpos,
	input  logic [1:0]  shorter,
	input  logic [15:0] in_players, in_system, dsw,
	input  logic [2:0]  prot,
	output logic        snd_req, output logic [26:3] snd_ra, input logic snd_ok, input logic [63:0] snd_rd,
	input  logic [13:1] nv_a, input logic nv_we, input logic [15:0] nv_d, output logic [15:0] nv_q,
	output logic        ce_pix, hb, vb, hs, vs, output logic [7:0] r, g, b,
	output logic signed [15:0] left, right,
	output logic [3:0]  late, output logic [15:0] dbg_words, output logic [23:0] dbg_addr, output logic dbg_halted,
	output logic        t_wr, t_rd, output logic [23:0] t_a, output logic [15:0] t_d, t_q, output logic [1:0] t_be,
	output logic        held,                 // the game stands still (pause)
	output logic [31:0] refreshes, output logic bad
);
	logic prg_req, prg_ok, fg_req, fg_ok, bg_req, bg_ok, ro_req, ro_ok, sp_req, sp_ok;
	logic [16:0] prg_ra, fg_ra; logic [17:0] bg_ra, ro_ra; logic [18:0] sp_ra; logic [63:0] prg_rd, tile_rd, sp_rd;
	logic nv_dirty;
	board u_b (.*, .layer_off(4'd0));
	assign held = u_b.pause_h;
	mem_chip u_m (.*, .dl_we(1'b0), .dl_addr(24'd0), .dl_data(16'd0), .dl_busy());
	// what the 68000 does: a write, or the first clock after a finished read
	logic dq; always_ff @(posedge clk) dq <= u_b.done;
	assign t_wr = u_b.wr_go; assign t_rd = u_b.done && !dq && u_b.rw;
	assign t_a = u_b.a; assign t_d = u_b.dout; assign t_q = u_b.di; assign t_be = {~u_b.uds_n, ~u_b.lds_n};
endmodule
