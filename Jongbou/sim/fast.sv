// Simulation only: clocks the processors and sound chips just on the clocks
// where they can change. Every input is sampled as at the real clock edge.
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
reg en = 0, rst, p, n, i, m; reg [7:0] d;
always @(negedge CLK) begin
	en <= CEN_p | CEN_n | ~RESET_n;
	if (CEN_p | CEN_n | ~RESET_n) begin rst <= RESET_n; p <= CEN_p; n <= CEN_n; i <= INT_n; m <= NMI_n; d <= DI; end
end
wire g = CLK & en;
T80pa_core u (.RESET_n(rst), .CLK(g), .CEN_p(p), .CEN_n(n), .WAIT_n(1'b1), .INT_n(i), .NMI_n(m), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(A), .DI(d), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule


// The 68000: its microcode memory needs one edge between T1 and T3, so clocking it
// on the edges of its own clock is enough.
module fx68k (input clk, HALTn, extReset, pwrUp, enPhi1, enPhi2, output eRWn, ASn, LDSn, UDSn, E, VMAn, FC0, FC1, FC2, BGn, oRESETn, oHALTEDn,
	input DTACKn, VPAn, BERRn, BRn, BGACKn, IPL0n, IPL1n, IPL2n, input [15:0] iEdb, output [15:0] oEdb, output [23:1] eab);
reg en = 0, er, pu, p1, p2, dt, vp, i0, i1, i2; reg [15:0] d;
wire act = enPhi1 | enPhi2 | pwrUp;
always @(negedge clk) begin
	en <= act;
	if (act) begin er <= extReset; pu <= pwrUp; p1 <= enPhi1; p2 <= enPhi2; dt <= DTACKn; vp <= VPAn; i0 <= IPL0n; i1 <= IPL1n; i2 <= IPL2n; d <= iEdb; end
end
wire g = clk & en;
fx68k_core u (.clk(g), .HALTn(1'b1), .extReset(er), .pwrUp(pu), .enPhi1(p1), .enPhi2(p2), .DTACKn(dt), .VPAn(vp), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(i0), .IPL1n(i1), .IPL2n(i2), .iEdb(d), .*);
endmodule
