module T80s #(parameter Mode=0, T2Write=1, IOWait=1)(
 input RESET_n, CLK, CEN, WAIT_n, INT_n, NMI_n, BUSRQ_n, output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, HALT_n, BUSAK_n,
 input OUT0, output [15:0] A, input [7:0] DI, output [7:0] DO);
// clock gated with the CPU enable: same behaviour, much faster to simulate
reg en; always_latch if (!CLK) en = CEN | ~RESET_n;
wire gclk = CLK & en;
t80s_g u(.CLK(gclk), .CEN(1'b1), .*);
endmodule
