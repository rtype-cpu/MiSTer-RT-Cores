// Memory of 16-bit words with a write enable for each byte: port A writes and reads, port B only reads. A port that
// reads what is being written gets the old contents; the memory blocks do that only when they are told to, so this
// must not be marked "no_rw_check".
module ram16 #(parameter AW = 15)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input        [15:0] a_din,
	input         [1:0] a_we,
	output       [15:0] a_q,
	input      [AW-1:0] b_addr,
	output       [15:0] b_q
);
ram8 #(AW) lo (.clk(clk), .a_addr(a_addr), .a_din(a_din[7:0]),  .a_we(a_we[0]), .a_q(a_q[7:0]),  .b_addr(b_addr), .b_q(b_q[7:0]));
ram8 #(AW) hi (.clk(clk), .a_addr(a_addr), .a_din(a_din[15:8]), .a_we(a_we[1]), .a_q(a_q[15:8]), .b_addr(b_addr), .b_q(b_q[15:8]));
endmodule

module ram8 #(parameter AW = 15, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr,
	input      [DW-1:0] a_din,
	input               a_we,
	output reg [DW-1:0] a_q,
	input      [AW-1:0] b_addr,
	output reg [DW-1:0] b_q
);
reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
`ifdef VERILATOR
integer i;
initial for (i = 0; i < (1<<AW); i = i + 1) mem[i] = 0;
`endif
always @(posedge clk) if (a_we) begin mem[a_addr] <= a_din; a_q <= a_din; end else a_q <= mem[a_addr];
`ifdef VERILATOR
// what a memory block gives without that promise: anything. Nothing may depend on it.
always @(posedge clk) b_q <= (a_we && a_addr == b_addr) ? DW'($random) : mem[b_addr];
`else
always @(posedge clk) b_q <= mem[b_addr];
`endif
endmodule

// The same with one port
module ram16_1p #(parameter AW = 15)
(
	input               clk,
	input      [AW-1:0] addr,
	input        [15:0] din,
	input         [1:0] we,
	output reg   [15:0] q
);
reg [7:0] lo[0:(1<<AW)-1] /* verilator public_flat_rw */;
reg [7:0] hi[0:(1<<AW)-1] /* verilator public_flat_rw */;
`ifdef VERILATOR
integer i;
initial for (i = 0; i < (1<<AW); i = i + 1) begin lo[i] = 0; hi[i] = 0; end
`endif
always @(posedge clk) if (we[0]) begin lo[addr] <= din[7:0];  q[7:0]  <= din[7:0];  end else q[7:0]  <= lo[addr];
always @(posedge clk) if (we[1]) begin hi[addr] <= din[15:8]; q[15:8] <= din[15:8]; end else q[15:8] <= hi[addr];
endmodule
