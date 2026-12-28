// Simulation only: empty parts for the quick build
module jt03
(
	input rst, clk, cen, input [7:0] din, input addr, cs_n, wr_n, output [7:0] dout, output irq_n,
	input [7:0] IOA_in, IOB_in, output [7:0] IOA_out, IOB_out, output IOA_oe, IOB_oe,
	output [7:0] psg_A, psg_B, psg_C, output signed [15:0] fm_snd, output [9:0] psg_snd,
	output signed [15:0] snd, output snd_sample, output [7:0] debug_view
);
assign dout = 0;
endmodule
