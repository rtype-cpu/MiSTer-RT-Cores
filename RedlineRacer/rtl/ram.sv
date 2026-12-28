// Dual-port RAM, one clock, registered read on both ports. Both ports can write. A port that reads what the
// other one writes in the same clock gets the old byte.
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_q,
	input      [AW-1:0] b_addr,
	input      [DW-1:0] b_din,
	input               b_we,
	output reg [DW-1:0] b_q
);
reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_q <= a_din; end else a_q <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_q <= b_din; end else b_q <= mem[b_addr];
endmodule
