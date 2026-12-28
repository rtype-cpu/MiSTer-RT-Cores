// Simulation only: the sound chips are clocked just on the clocks where they can
// change. Every input is sampled as at the real clock edge.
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
jt03_core u (.rst(r), .clk(g), .cen(ce), .din(d), .addr(a), .cs_n(cs), .wr_n(wr), .dout(dout), .irq_n(irq_n), .IOA_in(8'hff), .IOB_in(8'hff),
	.IOA_out(), .IOB_out(), .IOA_oe(), .IOB_oe(), .psg_A(psg_A), .psg_B(psg_B), .psg_C(psg_C), .fm_snd(fm_snd), .psg_snd(), .snd(), .snd_sample(), .debug_view());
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

// The 6809: works at the two clock enables. The data is taken over at the first one.
module mc6809is #(parameter ILLEGAL_INSTRUCTIONS = "GHOST") (input [7:0] D, output [7:0] DOut, output [15:0] ADDR, output RnW, input clk, cen_E, cen_Q,
	output BS, BA, input nIRQ, nFIRQ, nNMI, output AVMA, BUSY, LIC, input nHALT, nRESET, nDMABREQ, output [111:0] RegData);
reg en = 0, e, q, i, f, n, r; reg [7:0] d, dq;
always @(negedge clk) begin en <= cen_E | cen_Q; if (cen_E | cen_Q) begin e <= cen_E; q <= cen_Q; i <= nIRQ; f <= nFIRQ; n <= nNMI; r <= nRESET; d <= D; end end
wire g = clk & en;
always @(posedge g) if (q) dq <= d;
mc6809is_core u (.clk(g), .cen_E(e), .cen_Q(q), .D(dq), .DOut(DOut), .ADDR(ADDR), .RnW(RnW), .BS(), .BA(), .AVMA(), .BUSY(), .LIC(), .RegData(),
	.nIRQ(i), .nFIRQ(f), .nNMI(n), .nHALT(1'b1), .nRESET(r), .nDMABREQ(1'b1));
endmodule
