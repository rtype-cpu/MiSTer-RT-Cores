// The box that cpu.cpp runs
module cpu_top(input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, BUSAK_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
T80pa_core u (.RESET_n(RESET_n), .CLK(CLK), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(WAIT_n), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(BUSRQ_n),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(BUSAK_n),
	.A(A), .DI(DI), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule
