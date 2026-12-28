// Simulation only: clocks the processors and sound chips just on the clocks
// where they can change. Every input is sampled as at the real clock edge.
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

module jt03 (input rst, clk, cen, input [7:0] din, input addr, cs_n, wr_n, output [7:0] dout, output irq_n, input [7:0] IOA_in, IOB_in, output [7:0] IOA_out, IOB_out, output IOA_oe, IOB_oe,
	output [7:0] psg_A, psg_B, psg_C, output signed [15:0] fm_snd, output [9:0] psg_snd, output signed [15:0] snd, output snd_sample, output [7:0] debug_view);
reg en = 0, ce, wr, more = 0, ad, r; reg [7:0] d;
wire act = cen | rst | ~(wr_n | cs_n);
always @(negedge clk) begin en <= act | more; more <= act; ce <= cen; wr <= wr_n | cs_n; d <= din; ad <= addr; r <= rst; end
wire g = clk & en;
jt03_core u (.rst(r), .clk(g), .cen(ce), .din(d), .addr(ad), .cs_n(wr), .wr_n(wr), .dout(dout), .irq_n(irq_n), .IOA_in(IOA_in), .IOB_in(IOB_in), .IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(),
	.psg_A(psg_A), .psg_B(psg_B), .psg_C(psg_C), .fm_snd(fm_snd), .psg_snd(psg_snd), .snd(snd), .snd_sample(snd_sample), .debug_view());
endmodule

module cpu6502 (input clk, ce, reset, irq_n, nmi_n, output [15:0] addr, input [7:0] din, output [7:0] dout, output we, sync);
reg en = 0, c, r, i, n; reg [7:0] d;
always @(negedge clk) begin en <= ce | reset; if (ce | reset) begin c <= ce; r <= reset; i <= irq_n; n <= nmi_n; d <= din; end end
wire g = clk & en;
cpu6502_core u (.clk(g), .ce(c), .reset(r), .irq_n(i), .nmi_n(n), .addr(addr), .din(d), .dout(dout), .we(we), .sync(sync));
endmodule
