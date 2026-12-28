// Simulation only: clocks the processors and the sound chip just on the clocks
// where they can change. The inputs are taken half a clock before, by a clock
// of their own (s), so that nothing inside has to be worked out in between.
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
reg en = 0, rst, p, n, i, m; reg [7:0] d;
reg [6:0] rc = 0; always @(posedge CLK) rc <= RESET_n ? 7'd0 : rc + (rc != 127);
wire on = CEN_p | CEN_n | (~RESET_n & rc != 127);
wire s = ~CLK & on;
always @(negedge CLK) en <= on;
always @(posedge s) begin rst <= RESET_n; p <= CEN_p; n <= CEN_n; i <= INT_n; m <= NMI_n; d <= DI; end
wire g = CLK & en;
T80pa_core u (.RESET_n(rst), .CLK(g), .CEN_p(p), .CEN_n(n), .WAIT_n(1'b1), .INT_n(i), .NMI_n(m), .BUSRQ_n(1'b1),
	.OUT0(1'b0), .DIRSet(1'b0), .DIR(212'd0), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0),
	.M1_n(M1_n), .MREQ_n(MREQ_n), .IORQ_n(IORQ_n), .RD_n(RD_n), .WR_n(WR_n), .RFSH_n(), .HALT_n(), .BUSAK_n(),
	.A(A), .DI(d), .DO(DO), .REG(), .SS_WZ_o(), .SS_NMI_o(), .SS_MC_o(), .SS_TS_o());
endmodule

// The sound chip: clocked at cen_p1, where it does everything, and two times after it
module jt51 (input rst, clk, cen, cen_p1, cs_n, wr_n, a0, input [7:0] din, output [7:0] dout, output ct1, ct2, irq_n, sample,
	output signed [15:0] left, right, xleft, xright);
reg en = 0, c1, cs, a, r; reg [7:0] d; reg [1:0] more = 0; reg [9:0] rcnt = 0;
wire on = cen_p1 | (more != 0) | (rst & rcnt != 1023);
wire s = ~clk & on;
always @(posedge clk) begin
	rcnt <= rst ? rcnt + (rcnt != 1023) : 10'd0;
	more <= cen_p1 ? 2'd2 : more != 0 ? more - 1'd1 : 2'd0;
end
always @(negedge clk) en <= on;
always @(posedge s) begin c1 <= cen_p1; cs <= cs_n; a <= a0; d <= din; r <= rst; end
wire g = clk & en;
jt51_core u (.rst(r), .clk(g), .cen(c1), .cen_p1(c1), .cs_n(cs), .wr_n(1'b0), .a0(a), .din(d), .dout(dout), .ct1(), .ct2(), .irq_n(irq_n), .sample(), .left(), .right(), .xleft(xleft), .xright(xright));
endmodule

// The main processor: clocked only when it is enabled, its inputs are taken half a clock before
module cpu8086 (input clk, ce, reset_n, output [19:0] addr, input [15:0] din, output [15:0] dout, output [1:0] be,
	output rd, wr, io, inta, t1, t3, input intr, nmi,
	input go, output idle, p_start, p_int, p_pop, p_mrm, p_flush, p_ereq, p_odd, output [7:0] p_byte, p_cl);
reg en = 0, r, i, o; reg [15:0] d;
reg [7:0] rc = 0; always @(posedge clk) rc <= reset_n ? 8'd0 : rc + (rc != 255);
wire on = ce | (~reset_n & rc != 255);
wire s = ~clk & on;
always @(negedge clk) en <= on;
reg c; always @(posedge s) begin c <= ce; r <= reset_n; i <= intr; d <= din; o <= go; end
wire g = clk & en;
cpu8086_core u (.clk(g), .ce(c), .reset_n(r), .addr(addr), .din(d), .dout(dout), .be(be), .rd(rd), .wr(wr), .io(io), .inta(inta),
	.t1(t1), .t3(t3), .intr(i), .nmi(1'b0),
	.go(o), .idle(idle), .p_start(p_start), .p_int(p_int), .p_pop(p_pop), .p_mrm(p_mrm), .p_flush(p_flush), .p_ereq(p_ereq), .p_odd(p_odd), .p_byte(p_byte), .p_cl(p_cl));
endmodule
