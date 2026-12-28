// Memory with two equal ports on one clock.
// When one port reads what the other writes in the same clock, it gets the new byte; the memory
// block itself may return anything then. When both write the same place, port a wins.
module tdpram #(parameter AW=10, DW=8)(
	input clk,
	input [AW-1:0] a_a, input a_we, input [DW-1:0] a_d, output [DW-1:0] a_q,
	input [AW-1:0] b_a, input b_we, input [DW-1:0] b_d, output [DW-1:0] b_q
);
(* ramstyle = "no_rw_check" *) reg [DW-1:0] mem[2**AW];
reg [DW-1:0] a_m, b_m, a_f, b_f; reg a_h = 0, b_h = 0;
wire same = a_a == b_a;
wire b_wi = b_we & ~(a_we & same);
`ifdef CLASH   // simulation: random data where the memory block promises nothing
always @(posedge clk) if(a_we) begin mem[a_a] <= a_d; a_m <= a_d; end else a_m <= b_wi & same ? DW'($urandom) : mem[a_a];
always @(posedge clk) if(b_wi) begin mem[b_a] <= b_d; b_m <= b_d; end else b_m <= a_we & same ? DW'($urandom) : mem[b_a];
`else
always @(posedge clk) if(a_we) begin mem[a_a] <= a_d; a_m <= a_d; end else a_m <= mem[a_a];
always @(posedge clk) if(b_wi) begin mem[b_a] <= b_d; b_m <= b_d; end else b_m <= mem[b_a];
`endif
always @(posedge clk) begin
	a_h <= b_wi & same; a_f <= b_d;
	b_h <= a_we & same; b_f <= a_d;
end
assign a_q = a_h ? a_f : a_m;
assign b_q = b_h ? b_f : b_m;
endmodule
