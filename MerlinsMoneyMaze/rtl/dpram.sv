// Memory with one clock, a write/read port and a read port, reads registered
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
	a_dout <= mem[a_addr];
end
always @(posedge clk) b_dout <= mem[b_addr];
endmodule

// The same with two ports that write
module tdpram #(parameter AW = 11, DW = 8)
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
reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) begin
	if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end
	else a_dout <= mem[a_addr];
end
always @(posedge clk) begin
	if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end
	else b_dout <= mem[b_addr];
end
endmodule
