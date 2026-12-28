// Simulation only. The processors get a clock of their own that ticks
// once per enable, which leaves the simulator far less to do. The
// inputs are taken with the enable, the part itself ticks one clock later.
module tick2(input clk, input en, output c1, output c2);
reg e1 = 0, e2 = 0, d = 0;
always_latch if(!clk) begin e1 = en; e2 = d; end
always @(posedge clk) d <= en;
assign c1 = clk & e1;
assign c2 = clk & e2;
endmodule

module T65
(
	input [1:0] Mode, input BCD_en, Res_n, Enable, Clk, Rdy, Abort_n, IRQ_n, NMI_n, SO_n,
	output R_W_n, output [23:0] A, input [7:0] DI, output [7:0] DO
);
wire c1, c2;
tick2 t(Clk, Enable | ~Res_n, c1, c2);
reg [7:0] di; reg irq, nmi, res = 0;
always @(posedge c1) begin di <= DI; irq <= IRQ_n; nmi <= NMI_n; res <= Res_n; end
T65_core cpu
(
	.Mode(Mode), .BCD_en(BCD_en), .Res_n(res), .Enable(1'b1), .Clk(c2), .Rdy(1'b1), .Abort_n(1'b1),
	.IRQ_n(irq), .NMI_n(nmi), .SO_n(1'b1), .R_W_n(R_W_n), .A(A), .DI(di), .DO(DO)
);
endmodule
