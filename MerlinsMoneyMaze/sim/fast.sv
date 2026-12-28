// Simulation only: clocks the processor just on the clocks where it can change.
// Every input is sampled as at the real clock edge.
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, HALT_n, BUSAK_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
reg en = 0, rst, p, n, i, m, w; reg [7:0] d; reg mold = 1;
// a change of the NMI line has to be seen also between the clock enables
always @(negedge CLK) begin
	en <= CEN_p | CEN_n | ~RESET_n | (NMI_n != mold); mold <= NMI_n;
	if (CEN_p | CEN_n | ~RESET_n | (NMI_n != mold)) begin rst <= RESET_n; p <= CEN_p; n <= CEN_n; i <= INT_n; m <= NMI_n; w <= WAIT_n; d <= DI; end
end
wire g = CLK & en;
T80pa_core u (.RESET_n(rst), .CLK(g), .CEN_p(p), .CEN_n(n), .WAIT_n(w), .INT_n(i), .NMI_n(m), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(RFSH_n), .HALT_n(HALT_n), .BUSAK_n(BUSAK_n),
	.A(A), .DI(d), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule
