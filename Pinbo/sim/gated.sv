// For the simulation only: the processors and sound chips see just the clocks at which they do something.
// Modules of the same names stand around the real ones, which build.sh renames to *_core. The test bench makes
// their clocks at the same instant as the main clock, so every input is taken as at the real clock edge.
module cpu6502(input clk, ce, reset, irq_n, nmi_n, output [15:0] addr, input [7:0] din, output [7:0] dout, output we, sync);
	parameter MAIN = 1;
	generate if (MAIN) begin : m cpu6502_core core(.clk(top.g_main), .*); end else begin : s cpu6502_core core(.clk(top.g_side), .*); end endgenerate
endmodule
module T80pa(input RESET_n, CLK, CEN_p, CEN_n, WAIT_n, INT_n, NMI_n, BUSRQ_n, output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, output [15:0] A, input [7:0] DI, output [7:0] DO);
	T80pa_core core(.CLK(top.g_z80), .RFSH_n(), .HALT_n(), .BUSAK_n(), .OUT0(1'b0), .REG(), .DIRSet(1'b0), .DIR(212'd0),
		.SS_WZ_o(), .SS_NMI_o(), .SS_WZ_i(16'd0), .SS_NMI_i(1'b0), .SS_MC_o(), .SS_TS_o(), .*);
endmodule
module ay8910(input clk, ce, reset, wr_addr, wr_data, input [7:0] din, output [7:0] dout, input [7:0] port_a, port_b, output [3:0] lev_a, lev_b, lev_c);
	ay8910_core core(.clk(top.g_ay), .*);
endmodule
module sn76489(input clk, ce, reset, wr, input [7:0] din, output [14:0] out);
	sn76489_core core(.clk(top.g_sn), .*);
endmodule
