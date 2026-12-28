// Memories. The read register is always clocked, a write shows on the next read.

// one port to read, one to write
module sdpram #(parameter AW = 10, DW = 8, DEPTH = 1 << AW)
(
	input                 clk,
	input      [AW-1:0] wa,
	input      [DW-1:0] d,
	input               we,
	input      [AW-1:0] ra,
	output reg [DW-1:0] q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem [0:DEPTH-1];
`ifdef VERILATOR
initial for (int i = 0; i < DEPTH; i++) mem[i] = 0;
`endif
always @(posedge clk) begin
	if (we) mem[wa] <= d;
	q <= mem[ra];
end
endmodule

// a: read and write, b: read
module dpram #(parameter AW = 10, DW = 8, DEPTH = 1 << AW)
(
	input                 clk,
	input      [AW-1:0] a_a, b_a,
	input      [DW-1:0] a_d,
	input               a_we,
	output reg [DW-1:0] a_q, b_q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem [0:DEPTH-1];
`ifdef VERILATOR
initial for (int i = 0; i < DEPTH; i++) mem[i] = 0;
`endif
always @(posedge clk) begin
	if (a_we) mem[a_a] <= a_d;
	a_q <= mem[a_a];
end
always @(posedge clk) b_q <= mem[b_a];
endmodule
