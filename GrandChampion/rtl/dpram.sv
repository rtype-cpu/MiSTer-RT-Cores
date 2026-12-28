// Dual-port RAM, registered read, port B only reads. In the core both clocks are the same;
// the simulation stops one of them now and then.
module dpram #(parameter AW = 10, DW = 8)
(
	input               clk,
	input               b_clk,

	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,

	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_dout
);

reg [DW-1:0] mem[0:(1<<AW)-1];

`ifndef CLASH_TEST
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end

always @(posedge b_clk) b_dout <= mem[b_addr];
`else
// Simulation only: what is read in the clock of its own write is random, as it may be in a chip.
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= a_we ? DW'($random) : mem[a_addr];
end

always @(posedge b_clk) b_dout <= (a_we && a_addr == b_addr) ? DW'($random) : mem[b_addr];
`endif

endmodule
