// Simulation only, for speed: the processors and sound chips get a clock just when they can change.
// The enables are taken at the falling edge, everything is sampled as at the real clock edge.
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, BUSAK_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
reg en = 0, p, n, w, i, m, rs = 0, rs_old = 0; reg [7:0] d;
always @(negedge CLK) begin
	en <= CEN_p | CEN_n | (RESET_n != rs_old) | ~RESET_n; rs_old <= RESET_n;
	if (CEN_p | CEN_n | (RESET_n != rs_old) | ~RESET_n) begin p <= CEN_p; n <= CEN_n; w <= WAIT_n; i <= INT_n; m <= NMI_n; rs <= RESET_n; d <= DI; end
end
wire g = CLK & en;
T80pa_core u (.RESET_n(rs), .CLK(g), .CEN_p(p), .CEN_n(n), .WAIT_n(w), .INT_n(i), .NMI_n(m), .BUSRQ_n(1'b1),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(RFSH_n), .BUSAK_n(BUSAK_n), .A(A), .DI(d), .DO(DO),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0));
endmodule

module fx68k (input clk, HALTn, extReset, pwrUp, enPhi1, enPhi2, output eRWn, ASn, LDSn, UDSn, output E, VMAn, output FC0, FC1, FC2, BGn, oRESETn, oHALTEDn,
	input DTACKn, VPAn, BERRn, BRn, BGACKn, IPL0n, IPL1n, IPL2n, input [15:0] iEdb, output [15:0] oEdb, output [23:1] eab);
reg en = 0; reg [11:0] c; reg [15:0] d;
always @(negedge clk) begin
	en <= enPhi1 | enPhi2 | extReset;
	if (enPhi1 | enPhi2 | extReset) begin c <= {extReset, pwrUp, enPhi1, enPhi2, DTACKn, VPAn, BRn, BGACKn, IPL0n, IPL1n, IPL2n, 1'b0}; d <= iEdb; end
end
wire g = clk & en;
fx68k_core u (.clk(g), .HALTn(1'b1), .extReset(c[11]), .pwrUp(c[10]), .enPhi1(c[9]), .enPhi2(c[8]), .eRWn(eRWn), .ASn(ASn), .LDSn(LDSn), .UDSn(UDSn), .E(E), .VMAn(VMAn),
	.FC0(FC0), .FC1(FC1), .FC2(FC2), .BGn(BGn), .oRESETn(oRESETn), .oHALTEDn(oHALTEDn), .DTACKn(c[7]), .VPAn(c[6]), .BERRn(1'b1), .BRn(c[5]), .BGACKn(c[4]),
	.IPL0n(c[3]), .IPL1n(c[2]), .IPL2n(c[1]), .iEdb(d), .oEdb(oEdb), .eab(eab));
endmodule

module jt49 #(parameter COMP = 0, MUTE_NULL_PERIOD = 1, AY_LOAD_2K = 0) (input rst_n, clk, clk_en, input [3:0] addr, input cs_n, wr_n, input [7:0] din, input sel,
	output [7:0] dout, output [9:0] sound, output [7:0] A, B, C, output sample,
	input [7:0] IOA_in, output [7:0] IOA_out, output IOA_oe, input [7:0] IOB_in, output [7:0] IOB_out, output IOB_oe);
reg en = 0, ce, cs, wr, wr_old = 1; reg [3:0] ad, ad_old = 0; reg [7:0] d; reg [2:0] more = 0;
wire act = clk_en | ~rst_n | ~(wr_n | cs_n) | (wr_old != (wr_n | cs_n)) | (addr != ad_old);
always @(negedge clk) begin
	en <= act | (more != 0);
	more <= act ? 3'd7 : (more != 0) ? more - 1'd1 : 3'd0;    // the channels are added up in the clocks after
	if (act | more != 0) begin ce <= clk_en; cs <= cs_n; wr <= wr_n; d <= din; ad <= addr; end
	ad_old <= addr; wr_old <= wr_n | cs_n;
end
wire g = clk & en;
jt49_core #(.COMP(COMP), .MUTE_NULL_PERIOD(MUTE_NULL_PERIOD), .AY_LOAD_2K(AY_LOAD_2K)) u (.rst_n(rst_n), .clk(g), .clk_en(ce), .addr(ad), .cs_n(cs), .wr_n(wr), .din(d), .sel(1'b1), .dout(dout), .sound(sound),
	.A(A), .B(B), .C(C), .sample(), .IOA_in(IOA_in), .IOA_out(), .IOA_oe(), .IOB_in(IOB_in), .IOB_out(), .IOB_oe());
endmodule
