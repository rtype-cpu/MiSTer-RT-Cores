// The SDRAM controller with answers that come late at random, for the processors' reads. RL = sound board too.
module late_port (input clk, input [31:0] seed, input req, output core_req, input ok, input [15:0] q, input [16:1] t, output reg o_ok, output reg [15:0] o_q, output reg [16:1] o_t);
function [31:0] xs(input [31:0] x); x = x ^ (x << 13); x = x ^ (x >> 17); xs = x ^ (x << 5); endfunction
reg [31:0] r = 0; reg [8:0] n = 0; reg [8:0] pre = 0; reg have = 0, busy = 0;
assign core_req = req & ~o_ok & ~have & pre == 0 & seed != 0 | req & seed == 0 & ~o_ok & ~have;
wire [8:0] d = r[3:0] == 0 ? {2'd0, r[14:8]} : r[4] ? {6'd0, r[10:8]} : r[5] ? {4'd0, r[12:8]} : 9'd0;
initial o_ok = 0;
always @(posedge clk) begin
	r <= r == 0 ? seed : xs(r);
	o_ok <= 0;
	if (pre != 0) pre <= pre - 1'd1;
	if (ok) begin have <= 1; o_q <= q; o_t <= t; n <= seed == 0 ? 9'd0 : d; end
	else if (have) begin if (n == 0) begin o_ok <= 1; have <= 0; if (seed != 0) pre <= r[20:19] == 0 ? {5'd0, r[24:21]} : 9'd0; end else n <= n - 1'd1; end
end
endmodule
module sdram
(
	input clk, init, again, output ready, input map_req, input [18:0] map_a, output [7:0] map_q,
	input m_req, s_req, input [18:1] m_a, s_a, output [15:0] m_q, s_q, output m_ok, s_ok,
`ifndef OLD
	output [16:1] m_t, s_t,
`endif
`ifdef RL
	input n_req, input [16:1] n_a, output [15:0] n_q, output n_ok, input [19:0] wr_a,
`ifndef OLD
	output [16:1] n_t,
`endif
`else
	input [18:0] wr_a,
`endif
	input wr_req, input [7:0] wr_d, output wr_ack,
	inout [15:0] SDRAM_DQ, output [12:0] SDRAM_A, output [1:0] SDRAM_BA, output SDRAM_DQML, SDRAM_DQMH, SDRAM_nCS, SDRAM_nRAS, SDRAM_nCAS, SDRAM_nWE, SDRAM_CKE
);
import "DPI-C" function int seed_env();
reg [31:0] seed; initial seed = seed_env();
`ifdef OLD
wire [16:1] m_t, s_t, n_t;
`endif
wire mr, sr, mo, so; wire [15:0] mq, sq; wire [16:1] mt, st;
late_port lm (.clk(clk), .seed(seed),                          .req(m_req), .core_req(mr), .ok(mo), .q(mq), .t(mt), .o_ok(m_ok), .o_q(m_q), .o_t(m_t));
late_port ls (.clk(clk), .seed(seed == 0 ? 0 : seed ^ 32'h5A5A1234), .req(s_req), .core_req(sr), .ok(so), .q(sq), .t(st), .o_ok(s_ok), .o_q(s_q), .o_t(s_t));
`ifdef RL
wire nr, no; wire [15:0] nq; wire [16:1] nt;
late_port ln (.clk(clk), .seed(seed == 0 ? 0 : seed ^ 32'h0F1E2D3C), .req(n_req), .core_req(nr), .ok(no), .q(nq), .t(nt), .o_ok(n_ok), .o_q(n_q), .o_t(n_t));
`endif
sdram_core c (.m_req(mr), .s_req(sr), .m_ok(mo), .s_ok(so), .m_q(mq), .s_q(sq),
`ifdef OLD
`else
	.m_t(mt), .s_t(st),
`endif
`ifdef RL
	.n_req(nr), .n_ok(no), .n_q(nq),
`ifndef OLD
	.n_t(nt),
`endif
`endif
	.*);
wire map_w = c.map_w; wire [2:0] op = c.op;
endmodule
// RAM that gives nonsense when one port reads what the other one writes
module dpram #(parameter AW = 10, DW = 8)
( input clk, input [AW-1:0] a_addr, input [DW-1:0] a_din, input a_we, output reg [DW-1:0] a_q, input [AW-1:0] b_addr, input [DW-1:0] b_din, input b_we, output reg [DW-1:0] b_q );
reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
int hits /* verilator public_flat_rd */ = 0;
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_q <= a_din; end else a_q <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_q <= b_din; end else b_q <= mem[b_addr];
generate if (DW == 23 | AW == 14) begin : g
	always @(posedge clk) if (a_addr == b_addr) begin
		if (b_we & ~a_we) begin a_q <= DW'({$random, $random}); hits <= hits + 1; end
		if (a_we & ~b_we) begin b_q <= DW'({$random, $random}); hits <= hits + 1; end
	end
end endgenerate
endmodule
