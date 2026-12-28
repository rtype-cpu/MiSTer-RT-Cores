//
// Block RAM. Port a reads and writes, port b only reads.
//
module dpram #(parameter AW = 8, DW = 8) (
	input               clk,
	input               we_a,
	input      [AW-1:0] addr_a,
	input      [DW-1:0] d_a,
	output reg [DW-1:0] q_a,
	input      [AW-1:0] addr_b,
	output reg [DW-1:0] q_b
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem [0:2**AW-1] /* verilator public_flat_rw */;
`ifdef VERILATOR
initial for (int i = 0; i < 2**AW; i++) mem[i] = 0;
`endif
always @(posedge clk) begin
	if (we_a) mem[addr_a] <= d_a;
	q_a <= mem[addr_a];
end
always @(posedge clk) q_b <= mem[addr_b];
endmodule

// One write port, one read port
module sdpram #(parameter AW = 8, DW = 8, DEPTH = 2**AW) (
	input               clk,
	input               we,
	input      [AW-1:0] waddr,
	input      [DW-1:0] d,
	input      [AW-1:0] raddr,
	output reg [DW-1:0] q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem [0:DEPTH-1] /* verilator public_flat_rw */;
`ifdef VERILATOR
initial for (int i = 0; i < DEPTH; i++) mem[i] = 0;
`endif
always @(posedge clk) begin
	if (we) mem[waddr] <= d;
	q <= mem[raddr];
end
endmodule
