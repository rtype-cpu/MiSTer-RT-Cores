// Simulation only: one processor model is compiled once and shared by the five processors (cpu.cpp).
// It is stepped just on the clocks where it can change. Every input is sampled as at the real clock edge.
import "DPI-C" context function int cpu_new();
import "DPI-C" context function int cpu_step(input int id, input int in);
module T80pa (input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n,
	output reg M1_n, MREQ_n, IORQ_n, RD_n, WR_n, BUSAK_n, output reg [15:0] A, input [7:0] DI, output reg [7:0] DO);
int id; reg rst_old = 1;
initial id = cpu_new();
always @(posedge CLK) begin
	rst_old <= RESET_n;
	if (CEN_p | CEN_n | (RESET_n != rst_old))
		{BUSAK_n, M1_n, MREQ_n, IORQ_n, RD_n, WR_n, A, DO} <= 30'(cpu_step(id, {17'd0, RESET_n, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n, DI}));
end
endmodule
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
	.A(), .B(), .C(), .sample(), .IOA_in(IOA_in), .IOA_out(IOA_out), .IOA_oe(), .IOB_in(IOB_in), .IOB_out(), .IOB_oe());
endmodule
