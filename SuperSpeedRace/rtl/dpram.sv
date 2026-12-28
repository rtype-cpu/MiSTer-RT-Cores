//============================================================================
//  Memory with one place to write and one to read
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module dpram #(parameter AW = 11, DW = 8)
(
	input               clk,
	input      [AW-1:0] wr_addr,
	input      [DW-1:0] wr_data,
	input               we,
	input      [AW-1:0] rd_addr,
	output reg [DW-1:0] rd_data
);

reg [DW-1:0] mem[0:(1 << AW)-1];

always @(posedge clk) begin
	if (we) mem[wr_addr] <= wr_data;
	rd_data <= mem[rd_addr];
end

endmodule
