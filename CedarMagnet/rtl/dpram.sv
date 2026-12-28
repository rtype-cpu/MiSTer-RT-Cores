// Two ports on one clock. A write shows the new data on both ports: on its own port the block RAM does that,
// for the other port, when it reads the same cell in that clock, the data goes around the block RAM. The chip
// itself returns anything then.
module dpram #(parameter AW = 16, DW = 8)
(
	input               clk,
	input      [AW-1:0] a_addr, b_addr,
	input      [DW-1:0] a_din, b_din,
	input               a_we, b_we,
	output     [DW-1:0] a_q, b_q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem [0:(1<<AW)-1];
reg [DW-1:0] a_m, b_m, a_go, b_go;
reg          a_hit = 0, b_hit = 0;
wire         same = a_addr == b_addr;

always @(posedge clk) begin
	if (a_we) begin mem[a_addr] <= a_din; a_m <= a_din; end
	else a_m <= mem[a_addr];
`ifdef VERILATOR
	if (b_we & same) begin if (~a_we) a_m <= DW'($random); else mem[a_addr] <= DW'($random); end    // as bad as on the chip
`endif
end
always @(posedge clk) begin
`ifdef VERILATOR
	if (b_we & ~(a_we & same)) begin mem[b_addr] <= b_din; b_m <= b_din; end
`else
	if (b_we) begin mem[b_addr] <= b_din; b_m <= b_din; end
`endif
	else b_m <= mem[b_addr];
`ifdef VERILATOR
	if (a_we & ~b_we & same) b_m <= DW'($random);
`endif
end
`ifdef VERILATOR
initial for (int i = 0; i < (1 << AW); i++) mem[i] = 0;
`endif

always @(posedge clk) begin
	a_hit <= b_we & ~a_we & same; a_go <= b_din;
	b_hit <= a_we & ~b_we & same; b_go <= a_din;
end
assign a_q = a_hit ? a_go : a_m;
assign b_q = b_hit ? b_go : b_m;
endmodule
