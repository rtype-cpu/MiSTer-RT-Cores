//============================================================================
//  Memories
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

// port A only writes, port B only reads
module sdpram #(parameter AW = 14, DW = 8, SIZE = 1 << AW)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);
reg [DW-1:0] mem[0:SIZE-1];
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	b_dout <= mem[b_addr];
end
endmodule

// both ports read and write
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,
	input      [AW-1:0] b_addr,
	input      [DW-1:0] b_din,
	input               b_we,
	output reg [DW-1:0] b_dout
);
reg [DW-1:0] mem[0:(1 << AW)-1];
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end else a_dout <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end else b_dout <= mem[b_addr];
endmodule
