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
`ifdef NOFM
assign snd = 0;
`else
wire g = clk & en;
jtopl_core #(.OPL_TYPE(OPL_TYPE)) u (.rst(r), .clk(g), .cen(ce), .din(d), .addr(ad), .cs_n(wr), .wr_n(wr), .dout(dout), .irq_n(irq_n), .snd(snd), .sample(sample));
`endif
endmodule
