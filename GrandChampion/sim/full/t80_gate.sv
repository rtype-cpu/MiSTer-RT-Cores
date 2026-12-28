// Simulation only: the Z80 gets a clock edge only when one can change something, that is with one of its enables, in
// reset and when /NMI moves (its edge detector looks at every clock). Same result, but the simulation is much faster.
// Built with NOGATE=1 it gets every edge; "full same" compares the two.
module T80pa
(
	input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n, output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, HALT_n, BUSAK_n, input OUT0,
	output [15:0] A, input [7:0] DI, output [7:0] DO, output [211:0] REG, input DIRSet, input [211:0] DIR,
	output [15:0] SS_WZ_o, output SS_NMI_o, input [15:0] SS_WZ_i, input SS_NMI_i, output [2:0] SS_MC_o, SS_TS_o
);
`ifdef NOGATE
wire gclk = CLK;
`else
reg seen = 1, on = 1;
always @(posedge CLK) seen <= NMI_n;
always_latch if (!CLK) on = CEN_p | CEN_n | ~RESET_n | (NMI_n != seen);
wire gclk = CLK & on;
`endif
T80pa_core core (.RESET_n(RESET_n), .CLK(gclk), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(WAIT_n), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(BUSRQ_n), .M1_n(M1_n), .MREQ_n(MREQ_n),
	.IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(RFSH_n), .HALT_n(HALT_n), .BUSAK_n(BUSAK_n), .OUT0(OUT0), .A(A), .DI(DI), .DO(DO), .REG(), .DIRSet(1'b0), .DIR(212'd0),
	.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o());
assign REG = 0, SS_WZ_o = 0, SS_NMI_o = 0, SS_MC_o = 0, SS_TS_o = 0;
endmodule
