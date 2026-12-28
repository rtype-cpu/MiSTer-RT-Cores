// Memories. In simulation a read of the word that is written in the same clock gives a random value.

// one port writes and reads, the other one reads when b_en is up
module ram2 #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_dout,
	input      [AW-1:0] b_addr,
	input               b_en,
	output reg [DW-1:0] b_dout
);
reg [DW-1:0] mem[0:(1<<AW)-1] /*verilator public_flat_rw*/;
always @(posedge clk) begin
	if (a_we) mem[a_addr] <= a_din;
	a_dout <= mem[a_addr];
end
always @(posedge clk) if (b_en) begin
	b_dout <= mem[b_addr];
`ifdef VERILATOR
	if (a_we && a_addr == b_addr) b_dout <= $urandom;
`endif
end
endmodule

// one port
module ram1 #(parameter AW = 10, DW = 8)
(
	input               clk,
	input      [AW-1:0] addr,
	input      [DW-1:0] din,
	input               we,
	output reg [DW-1:0] dout
);
reg [DW-1:0] mem[0:(1<<AW)-1] /*verilator public_flat_rw*/;
always @(posedge clk) begin
	if (we) mem[addr] <= din;
	dout <= mem[addr];
end
endmodule

// 16 bit with byte enables, one port, or two of which the second one reads
module wram2 #(parameter AW = 10)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input        [15:0] a_din,
	input         [1:0] a_we,
	output       [15:0] a_dout,
	input      [AW-1:0] b_addr,
	input               b_en,
	output       [15:0] b_dout
);
ram2 #(AW, 8) hi(.clk(clk), .a_addr(a_addr), .a_din(a_din[15:8]), .a_we(a_we[1]), .a_dout(a_dout[15:8]), .b_addr(b_addr), .b_en(b_en), .b_dout(b_dout[15:8]));
ram2 #(AW, 8) lo(.clk(clk), .a_addr(a_addr), .a_din(a_din[7:0]),  .a_we(a_we[0]), .a_dout(a_dout[7:0]),  .b_addr(b_addr), .b_en(b_en), .b_dout(b_dout[7:0]));
endmodule
