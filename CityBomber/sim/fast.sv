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

// The FM chip: clocked on its clock enable, the clock after, and on writes.
module jtopl #(parameter OPL_TYPE = 1) (input rst, clk, cen, input [7:0] din, input addr, cs_n, wr_n,
	output [7:0] dout, output irq_n, output signed [15:0] snd, output sample);
reg en = 0, ce, wr, more = 0, ad, r; reg [7:0] d;
wire act = cen | rst | ~(wr_n | cs_n);
always @(negedge clk) begin en <= act | more; more <= act; ce <= cen; wr <= wr_n | cs_n; d <= din; ad <= addr; r <= rst; end
wire g = clk & en;
jtopl_core #(.OPL_TYPE(OPL_TYPE)) u (.rst(r), .clk(g), .cen(ce), .din(d), .addr(ad), .cs_n(wr), .wr_n(wr), .dout(dout), .irq_n(irq_n), .snd(snd), .sample(sample));
endmodule

// The 68000: clocked only with its two enables. FULL=1 in build.sh leaves it as it is.
module fx68k (input clk, HALTn, extReset, pwrUp, enPhi1, enPhi2, output eRWn, ASn, LDSn, UDSn, E, VMAn, FC0, FC1, FC2, BGn, oRESETn, oHALTEDn,
	input DTACKn, VPAn, BERRn, BRn, BGACKn, IPL0n, IPL1n, IPL2n, input [15:0] iEdb, output [15:0] oEdb, output [23:1] eab);
reg en = 0, p1, p2, x, w, d, v; reg [2:0] i; reg [15:0] q;
always @(negedge clk) begin
	en <= enPhi1 | enPhi2 | extReset;
	if (enPhi1 | enPhi2 | extReset) begin p1 <= enPhi1; p2 <= enPhi2; x <= extReset; w <= pwrUp; d <= DTACKn; v <= VPAn; i <= {IPL2n, IPL1n, IPL0n}; q <= iEdb; end
end
wire g = clk & en;
fx68k_core u (.clk(g), .HALTn(1'b1), .extReset(x), .pwrUp(w), .enPhi1(p1), .enPhi2(p2), .eRWn(eRWn), .ASn(ASn), .LDSn(LDSn), .UDSn(UDSn), .E(E), .VMAn(VMAn),
	.FC0(FC0), .FC1(FC1), .FC2(FC2), .BGn(BGn), .oRESETn(oRESETn), .oHALTEDn(oHALTEDn), .DTACKn(d), .VPAn(v), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
	.IPL0n(i[0]), .IPL1n(i[1]), .IPL2n(i[2]), .iEdb(q), .oEdb(oEdb), .eab(eab));
endmodule
