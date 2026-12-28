// Dual-port RAM, one clock, registered read. Port B can be left read only.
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

// A read in the clock of a write to the same address gives the old value, on both ports. The
// chip can do that with one clock, and the fitter's RAM summary must say "Old data".
`ifndef RANDOM_COLLISIONS
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end

always @(posedge clk) b_dout <= mem[b_addr];
`else      // simulation only: does anything use such a read?
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= a_we ? $random : mem[a_addr];
	b_dout <= (a_we && a_addr == b_addr) ? $random : mem[b_addr];
end
`endif

endmodule

