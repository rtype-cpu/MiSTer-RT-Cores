// The same as rtl/dpram.sv, but a cell that is read in the clock in which it is written gives random data (one clock),
// as a real chip may do without a promise. Build with DPRAM=dpram_random.sv
// SPDX-License-Identifier: GPL-3.0-or-later
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);
reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= a_we ? DW'($random) : mem[a_addr];
	b_dout <= (a_we && a_addr == b_addr) ? DW'($random) : mem[b_addr];
end
endmodule
