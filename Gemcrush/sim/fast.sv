// Simulation only: the processor and the sound chip have clocks of their own, given
// by tb.cpp just on the clocks where they can change. They rise together with the
// main one, so every input is sampled as at the real edge.
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
T80pa_core u (.RESET_n(RESET_n), .CLK(top.ck_cpu), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(1'b1), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(A), .DI(DI), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule

// The sound chip: clocked on its own clock enable, and around writes.
module jt03 (input rst, clk, cen, input [7:0] din, input addr, cs_n, wr_n, output [7:0] dout, output irq_n,
	input [7:0] IOA_in, IOB_in, output [7:0] IOA_out, IOB_out, output IOA_oe, IOB_oe,
	output [7:0] psg_A, psg_B, psg_C, output signed [15:0] fm_snd, output [9:0] psg_snd, output signed [15:0] snd, output snd_sample, output [7:0] debug_view);
reg cs = 1; reg [2:0] more = 0;
wire act = rst | ~cs_n | ~cs;
wire en = cen | act | (more != 0);
always @(posedge clk) begin cs <= cs_n; if (act) more <= 3'd5; else if (more != 0) more <= more - 1'd1; end
jt03_core u (.rst(rst), .clk(top.ck_snd), .cen(cen), .din(din), .addr(addr), .cs_n(cs_n), .wr_n(wr_n), .dout(dout), .irq_n(irq_n),
	.IOA_in(IOA_in), .IOB_in(IOB_in), .IOA_out(IOA_out), .IOB_out(IOB_out), .IOA_oe(IOA_oe), .IOB_oe(IOB_oe),
	.psg_A(psg_A), .psg_B(psg_B), .psg_C(psg_C), .fm_snd(fm_snd), .psg_snd(), .snd(), .snd_sample(), .debug_view());
endmodule
