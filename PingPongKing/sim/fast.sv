// Simulation only: clocks the processor just on the clocks where it can change.
// Every input is sampled as at the real clock edge.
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

// The sound chip: clocked on its own clock enable and while the processor talks to it.
module jt03 (input rst, clk, cen, input [7:0] din, input addr, cs_n, wr_n, output [7:0] dout, output irq_n,
	input [7:0] IOA_in, IOB_in, output [7:0] IOA_out, IOB_out, output IOA_oe, IOB_oe,
	output [7:0] psg_A, psg_B, psg_C, output signed [15:0] fm_snd, output [9:0] psg_snd, output signed [15:0] snd, output snd_sample, output [7:0] debug_view);
reg en = 0, r, ce, cs, wr, a; reg [7:0] d; reg [1:0] more = 0;
wire act = cen | rst | ~cs_n;
always @(negedge clk) begin
	en <= act | (more != 0); more <= act ? 2'd3 : (more != 0) ? more - 1'd1 : 2'd0;
	r <= rst; ce <= cen; cs <= cs_n; wr <= wr_n; a <= addr; d <= din;
end
wire g = clk & en;
jt03_core u (.rst(r), .clk(g), .cen(ce), .din(d), .addr(a), .cs_n(cs), .wr_n(wr), .dout(dout), .irq_n(irq_n), .IOA_in(IOA_in), .IOB_in(IOB_in),
	.IOA_out(IOA_out), .IOB_out(IOB_out), .IOA_oe(), .IOB_oe(), .psg_A(psg_A), .psg_B(psg_B), .psg_C(psg_C), .fm_snd(fm_snd), .psg_snd(), .snd(), .snd_sample(), .debug_view());
endmodule

// The 6809: clocked on its two clock enables only.
module mc6809is (input [7:0] D, output [7:0] DOut, output [15:0] ADDR, output RnW, input clk, cen_E, cen_Q, output BS, BA, input nIRQ, nFIRQ, nNMI,
	output AVMA, BUSY, LIC, input nHALT, nRESET, nDMABREQ, output [111:0] RegData);
reg en = 0, e, q, nmi, rst; reg [7:0] d;
always @(negedge clk) begin en <= cen_E | cen_Q; if (cen_E | cen_Q) begin e <= cen_E; q <= cen_Q; nmi <= nNMI; rst <= nRESET; d <= D; end end
wire g = clk & en;
mc6809is_core u (.D(d), .DOut(DOut), .ADDR(ADDR), .RnW(RnW), .clk(g), .cen_E(e), .cen_Q(q), .BS(), .BA(), .nIRQ(1'b1), .nFIRQ(1'b1), .nNMI(nmi),
	.AVMA(), .BUSY(), .LIC(), .nHALT(1'b1), .nRESET(rst), .nDMABREQ(1'b1), .RegData());
endmodule
