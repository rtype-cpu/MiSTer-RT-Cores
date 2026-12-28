// Simulation only: the processors and sound chips have clocks of their own,
// given by tb.cpp just on the clocks where they can change. All clocks rise
// together with the main one, so every input is sampled as at the real edge.
module T80pa_sim #(parameter N = 0) (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
T80pa_core u (.RESET_n(RESET_n), .CLK(top.ck[N * 2 + 1]), .CLK_P(top.ck[N * 2]), .CEN_p(CEN_p), .CEN_n(CEN_n), .WAIT_n(1'b1), .INT_n(INT_n), .NMI_n(NMI_n), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(A), .DI(DI), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule

module jt49 #(parameter [2:0] COMP = 0, parameter MUTE_NULL_PERIOD = 1, ENV_RESET = 0) (input rst_n, clk, clk_en, input [3:0] addr, input cs_n, wr_n, input [7:0] din, input sel,
	output [7:0] dout, output [9:0] sound, output [7:0] A, B, C, output sample,
	input [7:0] IOA_in, output [7:0] IOA_out, output IOA_oe, input [7:0] IOB_in, output [7:0] IOB_out, output IOB_oe);
reg wr_old = 1; reg [3:0] ad_old = 0; reg [2:0] more = 0;
wire act = clk_en | ~rst_n | ~(wr_n | cs_n) | (wr_old != (wr_n | cs_n)) | (addr != ad_old);
wire en = act | (more != 0);
always @(posedge clk) begin
	more <= act ? 3'd7 : (more != 0) ? more - 1'd1 : 3'd0;    // the channels are added up in the clocks after
	ad_old <= addr; wr_old <= wr_n | cs_n;
end
jt49_core #(.COMP(COMP), .MUTE_NULL_PERIOD(MUTE_NULL_PERIOD), .ENV_RESET(ENV_RESET)) u (.rst_n(rst_n), .clk(top.ck[4]), .clk_en(clk_en), .addr(addr), .cs_n(cs_n), .wr_n(wr_n), .din(din), .sel(1'b1), .dout(dout), .sound(sound),
	.A(), .B(), .C(), .sample(), .IOA_in(IOA_in), .IOA_out(), .IOA_oe(), .IOB_in(IOB_in), .IOB_out(), .IOB_oe());
endmodule

module msm5232 (input clk, reset, ce, we, input [3:0] a, input [7:0] din, output signed [15:0] sound);
reg [6:0] more = 0; reg [3:0] ph = 0;
wire en = ce | we | reset | (more != 0);
always @(posedge clk) begin
	if (ce) ph <= reset ? 4'd0 : ph + 1'd1;
	if (reset) more <= 7'd63;
	else if (ce && more < 7'd12) more <= (ph == 4'd15) ? 7'd70 : 7'd9;
	else if (more != 0) more <= more - 1'd1;
end
msm5232_core u (.clk(top.ck[5]), .reset(reset), .ce(ce), .we(we), .a(a), .din(din), .sound(sound));
endmodule
