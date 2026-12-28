// Dual-port RAM, one clock, registered read on both ports. Both ports can write.
// When one port reads what the other writes in the same clock, the memory block itself may return anything;
// the byte that is written is handed over beside it.
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output     [DW-1:0] a_q,
	input      [AW-1:0] b_addr,
	input      [DW-1:0] b_din,
	input               b_we,
	output     [DW-1:0] b_q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
reg [DW-1:0] a_r, b_r, a_n, b_n;
reg          a_hit, b_hit;
wire         same = a_addr == b_addr;
always @(posedge clk) begin a_hit <= same & b_we & ~a_we; b_hit <= same & a_we & ~b_we; a_n <= b_din; b_n <= a_din; end
`ifdef CLASH
// simulation: such a read returns noise, as the chip may do
reg [31:0] noise = 32'h1234567;
always @(posedge clk) noise <= {noise[30:0], noise[31] ^ noise[21] ^ noise[1] ^ noise[0]};
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_r <= a_din; end else a_r <= mem[a_addr] ^ (same & b_we ? noise[DW-1:0] : 0);
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_r <= b_din; end else b_r <= mem[b_addr] ^ (same & a_we ? noise[DW-1:0] : 0);
reg [31:0] clashes /* verilator public_flat_rd */ = 0, twice /* verilator public_flat_rd */ = 0;
always @(posedge clk) if (same & (a_we ^ b_we)) clashes <= clashes + 1;
always @(posedge clk) if (same & a_we & b_we) twice <= twice + 1;
`else
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_r <= a_din; end else a_r <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_r <= b_din; end else b_r <= mem[b_addr];
`endif
`ifdef NOBYPASS
assign a_q = a_r, b_q = b_r;
`else
assign a_q = a_hit ? a_n : a_r, b_q = b_hit ? b_n : b_r;
`endif
endmodule
