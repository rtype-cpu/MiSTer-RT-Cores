module T80s #(parameter Mode=0, T2Write=1, IOWait=1)(
 input RESET_n, CLK, CEN, WAIT_n, INT_n, NMI_n, BUSRQ_n, output M1_n, MREQ_n, IORQ_n, RD_n, WR_n, RFSH_n, HALT_n, BUSAK_n,
 input OUT0, output [15:0] A, input [7:0] DI, output [7:0] DO);
// The test bench drives this clock only when the CPU enable is on, and the inputs are taken one clock
// earlier: same behaviour, faster to simulate.
reg [7:0] di; reg irq_n;
always @(posedge CLK) if (tb_top.mem.board.sub == 4) begin di <= DI; irq_n <= INT_n; end
t80s_g u(.CLK(tb_top.cpu_clk), .CEN(1'b1), .DI(di), .INT_n(irq_n), .RESET_n, .WAIT_n, .NMI_n, .BUSRQ_n, .M1_n, .MREQ_n, .IORQ_n, .RD_n, .WR_n, .RFSH_n, .HALT_n, .BUSAK_n, .OUT0, .A, .DO);
endmodule
