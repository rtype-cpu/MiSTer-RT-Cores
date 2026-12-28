// Dual port memories with one clock and registered reads.

// 16 bit with byte writes on port A, port B only reads
module ram16 #(parameter AW = 10, DEPTH = 1 << AW)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input        [15:0] a_din,
	input         [1:0] a_we,
	output       [15:0] a_dout,
	input      [AW-1:0] b_addr,
	output       [15:0] b_dout
);
ram8 #(AW, DEPTH) hi (.clk(clk), .a_addr(a_addr), .a_din(a_din[15:8]), .a_we(a_we[1]), .a_dout(a_dout[15:8]), .b_addr(b_addr), .b_dout(b_dout[15:8]));
ram8 #(AW, DEPTH) lo (.clk(clk), .a_addr(a_addr), .a_din(a_din[7:0]),  .a_we(a_we[0]), .a_dout(a_dout[7:0]),  .b_addr(b_addr), .b_dout(b_dout[7:0]));
endmodule

module ram8 #(parameter AW = 10, DEPTH = 1 << AW)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input         [7:0] a_din,
	input               a_we,
	output reg    [7:0] a_dout,
	input      [AW-1:0] b_addr,
	output reg    [7:0] b_dout
);
reg [7:0] mem[0:DEPTH-1];
// written like this Quartus makes one memory of it and not two
always @(posedge clk)
	if (a_we) begin mem[a_addr] <= a_din; a_dout <= a_din; end
	else a_dout <= mem[a_addr];
always @(posedge clk) b_dout <= mem[b_addr];
endmodule

// One write port, one read port, any width
module ram1 #(parameter AW = 10, DW = 8, DEPTH = 1 << AW)
(
	input               clk,
	input               we,
	input      [AW-1:0] waddr,
	input      [DW-1:0] din,
	input      [AW-1:0] addr,
	output reg [DW-1:0] dout
);
reg [DW-1:0] mem[0:DEPTH-1];
always @(posedge clk) begin
	if (we) mem[waddr] <= din;
	dout <= mem[addr];
end
endmodule

// Both ports write
module ram2 #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	input      [AW-1:0] b_addr,
	input      [DW-1:0] b_din,
	input               b_we,
	output reg [DW-1:0] b_dout
);
reg [DW-1:0] mem[0:(1<<AW)-1];
always @(posedge clk) if (a_we) mem[a_addr] <= a_din;
always @(posedge clk) begin
	if (b_we) mem[b_addr] <= b_din;
	b_dout <= mem[b_addr];
end
endmodule
