// Memories with one clock and a registered read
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

module spram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] addr,
	input      [DW-1:0] din,
	input               we,
	output reg [DW-1:0] dout
);
reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) begin
	if (we) mem[addr] <= din;
	dout <= mem[addr];
end
endmodule

module rom8 #(parameter AW = 9)
(
	input               clk,
	input               wr,
	input      [AW-1:0] wa,
	input         [7:0] wd,
	input      [AW-1:0] addr,
	output reg    [7:0] q
);
reg [7:0] mem[0:(1<<AW)-1];
always @(posedge clk) if (wr) mem[wa] <= wd;
always @(posedge clk) q <= mem[addr];
endmodule
