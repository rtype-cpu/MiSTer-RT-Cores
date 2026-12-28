// Simulation only: no processor, for the picture test
module T65(input [1:0] Mode, input BCD_en, Res_n, Enable, Clk, Rdy, Abort_n, IRQ_n, NMI_n, SO_n, output R_W_n, output [23:0] A, input [7:0] DI, output [7:0] DO);
assign R_W_n = 1;
endmodule
