// Simulation only: T80pa does nothing between its clock enables, so it gets a clock
// only for those. This makes the simulation several times faster.
module T80pa
(
	input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n, OUT0, R800_mode, DIRSet,
	input [7:0] DI, input [211:0] DIR,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, HALT_n, BUSAK_n,
	output [15:0] A, output [7:0] DO, output [211:0] REG
);
reg en = 0;
always @(negedge CLK) en <= CEN_p | CEN_n | ~RESET_n;
wire gclk = CLK & en;
T80pa_syn u
(
	.RESET_n(RESET_n), .CLK(gclk), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(WAIT_n), .INT_n(INT_n), .NMI_n(NMI_n),
	.BUSRQ_n(BUSRQ_n), .OUT0(OUT0), .R800_mode(R800_mode), .DIRSet(DIRSet), .DI(DI), .DIR(DIR),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(RFSH_n), .HALT_n(HALT_n),
	.BUSAK_n(BUSAK_n), .A(A), .DO(DO), .REG(REG)
);
endmodule
