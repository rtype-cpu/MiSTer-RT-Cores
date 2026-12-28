// Dual-port RAM, one clock, registered read. Port B is read only.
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

always @(posedge clk)
	if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end
	else a_dout <= mem[a_addr];

always @(posedge clk) b_dout <= mem[b_addr];

endmodule

// Dual-port RAM, both ports read and write. A port that writes also gives out the
// new value: block RAM with two writing ports can't give the old one.
module ram2p #(parameter AW = 11)
(
	input               clk,
	input      [AW-1:0] a_addr, b_addr,
	input         [7:0] a_din, b_din,
	input               a_we, b_we,
	output reg    [7:0] a_dout, b_dout
);
reg [7:0] mem[0:(1<<AW)-1];
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end else a_dout <= mem[a_addr];
always @(posedge clk) if (b_we) begin mem[b_addr] <= b_din; b_dout <= b_din; end else b_dout <= mem[b_addr];
endmodule
