// A cell that is written and read in the same clock gives undefined data in the
// chip (no_rw_check, or two ports). The simulation returns random data then.
`ifdef VERILATOR
`define CLASH(when, q) if (when) q <= $bits(q)'($urandom);
`else
`define CLASH(when, q)
`endif

// Dual port memory, 16 bit words with byte writes on port A, read on port B.
// Data comes one clock after the address.
module ram16 #(parameter AW = 10)
(
	input               clk,
	input      [AW-1:0] a,
	input         [1:0] we,
	input        [15:0] d,
	output       [15:0] q,
	input      [AW-1:0] b,
	output       [15:0] qb
);
ram8 #(AW) lo (.clk(clk), .a(a), .we(we[0]), .d(d[7:0]),  .q(q[7:0]),  .b(b), .web(1'b0), .db(8'd0), .qb(qb[7:0]));
ram8 #(AW) hi (.clk(clk), .a(a), .we(we[1]), .d(d[15:8]), .q(q[15:8]), .b(b), .web(1'b0), .db(8'd0), .qb(qb[15:8]));
endmodule

// The same with writes on both ports
module ram16w #(parameter AW = 10)
(
	input               clk,
	input      [AW-1:0] a,
	input         [1:0] we,
	input        [15:0] d,
	output       [15:0] q,
	input      [AW-1:0] b,
	input         [1:0] web,
	input        [15:0] db,
	output       [15:0] qb
);
ram8 #(AW) lo (.clk(clk), .a(a), .we(we[0]), .d(d[7:0]),  .q(q[7:0]),  .b(b), .web(web[0]), .db(db[7:0]),  .qb(qb[7:0]));
ram8 #(AW) hi (.clk(clk), .a(a), .we(we[1]), .d(d[15:8]), .q(q[15:8]), .b(b), .web(web[1]), .db(db[15:8]), .qb(qb[15:8]));
endmodule

module ram8 #(parameter AW = 10, DW = 8, ONES = 0)
(
	input               clk,
	input      [AW-1:0] a,
	input               we,
	input      [DW-1:0] d,
	output     [DW-1:0] q,
	input      [AW-1:0] b,
	input               web,
	input      [DW-1:0] db,
	output     [DW-1:0] qb
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
generate if (ONES) begin : full
	initial for (int i = 0; i < (1<<AW); i++) mem[i] = '1;
end endgenerate
reg [DW-1:0] ra, rb;                          // read from the memory
reg          ca = 0, cb = 0;                  // the other port wrote this cell in the same clock
reg [DW-1:0] na, nb;
always @(posedge clk) begin
	if (we) begin mem[a] <= d; ra <= d; end
	else ra <= mem[a];
	`CLASH(web && !we && a == b, ra)
end
always @(posedge clk) begin
	if (web) begin mem[b] <= db; rb <= db; end
	else rb <= mem[b];
	`CLASH(we && !web && a == b, rb)
end
// The chip gives no defined data in that case: take the new data beside the memory
always @(posedge clk) begin
	ca <= web && !we && a == b; na <= db;
	cb <= we && !web && a == b; nb <= d;
end
assign q  = ca ? na : ra;
assign qb = cb ? nb : rb;
endmodule

// One write port, one read port. Must not read the cell that is being written
module ram1r1w #(parameter AW = 10, DW = 8)
(
	input               clk,
	input               we,
	input      [AW-1:0] wa,
	input      [DW-1:0] d,
	input      [AW-1:0] ra,
	output reg [DW-1:0] q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[0:(1<<AW)-1] /* verilator public_flat_rw */;
always @(posedge clk) begin
	if (we) mem[wa] <= d;
	q <= mem[ra];
	`CLASH(we && wa == ra, q)
end
endmodule

// Picture memory of the sprites: drawn through a, shown and wiped through b
module sprite_ram
(
	input             clk,
	input             we,
	input      [14:0] a,
	input      [16:0] d,
	input      [14:0] b,
	input             web,       // writes 0
	output reg [16:0] qb
);
(* ramstyle = "no_rw_check, M10K" *) reg [16:0] mem[0:19199] /* verilator public_flat_rw */;
always @(posedge clk) if (we) mem[a] <= d;
always @(posedge clk) begin
	if (web) begin mem[b] <= 17'd0; qb <= 17'd0; end
	else qb <= mem[b];
	`CLASH(we && !web && a == b, qb)
end
endmodule
