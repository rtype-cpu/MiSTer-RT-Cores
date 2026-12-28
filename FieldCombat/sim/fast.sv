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

`ifndef SHORT
// The sound chip: clocked on its own clock enable, on writes and register changes.
module jt49 #(parameter [2:0] COMP = 0, parameter MUTE_NULL_PERIOD = 1) (input rst_n, clk, clk_en, input [3:0] addr, input cs_n, wr_n, input [7:0] din, input sel,
	output [7:0] dout, output [9:0] sound, output [7:0] A, B, C, output sample,
	input [7:0] IOA_in, output [7:0] IOA_out, output IOA_oe, input [7:0] IOB_in, output [7:0] IOB_out, output IOB_oe);
reg en = 0, ce, cs, wr, wr_old = 1; reg [3:0] ad, ad_old = 0; reg [7:0] d; reg [2:0] more = 0;
wire act = clk_en | ~rst_n | ~(wr_n | cs_n) | (wr_old != (wr_n | cs_n)) | (addr != ad_old);
always @(negedge clk) begin
	en <= act | (more != 0);
	more <= act ? 3'd7 : (more != 0) ? more - 1'd1 : 3'd0;    // the channels are added up in the clocks after
	ce <= clk_en; cs <= cs_n; wr <= wr_n; d <= din; ad <= addr; ad_old <= addr; wr_old <= wr_n | cs_n;
end
wire g = clk & en;
jt49_core #(.COMP(COMP), .MUTE_NULL_PERIOD(MUTE_NULL_PERIOD)) u (.rst_n(rst_n), .clk(g), .clk_en(ce), .addr(ad), .cs_n(cs), .wr_n(wr), .din(d), .sel(1'b1), .dout(dout), .sound(sound),
	.A(), .B(), .C(), .sample(), .IOA_in(IOA_in), .IOA_out(), .IOA_oe(), .IOB_in(IOB_in), .IOB_out(), .IOB_oe());
endmodule
`endif
