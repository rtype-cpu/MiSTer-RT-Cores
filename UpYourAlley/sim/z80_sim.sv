// The processor with clocks of its own, which the test bench gives only when there is a step (step) and
// just before one (pre, takes the inputs). Same behaviour, much faster to simulate.
module z80 #(parameter N = 0)
(
	input         RESET_n, CLK, CEN, WAIT_n, INT_n, NMI_n,
	output        M1_n, MREQ_n, IORQ_n, RD_n, WR_n, HALT_n,
	output [15:0] A,
	input   [7:0] DI,
	output  [7:0] DO
);
wire step = N ? top.s_clk : top.m_clk;
wire pre  = N ? top.s_pre : top.m_pre;
reg [7:0] di; reg i, n, w, r;
always @(posedge pre) begin di <= DI; i <= INT_n; n <= NMI_n; w <= WAIT_n; r <= RESET_n; end
T80s_g cpu
(
	.RESET_n(r), .CLK(step), .CEN(1'b1), .WAIT_n(w), .INT_n(i), .NMI_n(n), .BUSRQ_n(1'b1), .OUT0(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(HALT_n), .BUSAK_n(),
	.A(A), .DI(di), .DO(DO)
);
endmodule
