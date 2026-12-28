// Memory with one clock and two ports, reads registered. Port a writes and reads, port b only reads. When b reads the
// cell a is writing it gets the old contents, so this must not be marked no_rw_check: the chip would return anything then.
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
reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end
always @(posedge clk) b_dout <= mem[b_addr];
endmodule

// A wire. The simulation, which leaves out the idle clock edges of the processors, takes the value just before the next edge
module hold #(parameter W = 1) (input pre, input [W-1:0] d, output [W-1:0] q);
`ifdef VERILATOR
reg [W-1:0] r;
always @(posedge pre) r <= d;
assign q = r;
`else
assign q = d;
`endif
endmodule
