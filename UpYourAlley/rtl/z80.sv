// The processor. The simulation has its own version of this file (sim/z80_sim.sv).
module z80 #(parameter N = 0)
(
	input         RESET_n, CLK, CEN, WAIT_n, INT_n, NMI_n,
	output        M1_n, MREQ_n, IORQ_n, RD_n, WR_n, HALT_n,
	output [15:0] A,
	input   [7:0] DI,
	output  [7:0] DO
);
T80s cpu
(
	.RESET_n(RESET_n), .CLK(CLK), .CEN(CEN), .WAIT_n(WAIT_n), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(1'b1), .OUT0(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(HALT_n), .BUSAK_n(),
	.A(A), .DI(DI), .DO(DO)
);
endmodule
