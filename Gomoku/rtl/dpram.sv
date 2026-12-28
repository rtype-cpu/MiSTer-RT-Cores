//============================================================================
//  Memory with two ports: A reads and writes, B only reads
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dpram #(parameter AW = 10, DW = 8, SIZE = 1 << AW)
(
	input               clk,

	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,

	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);

reg [DW-1:0] mem[0:SIZE-1];

always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end

always @(posedge clk) b_dout <= mem[b_addr];

endmodule
