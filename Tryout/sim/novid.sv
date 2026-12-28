module video
(
	input clk, ce_pix, input [8:0] h, v, input flip, turn, input [7:0] ctl0, ctl1, ctl2,
	output [13:0] bg_a, input [7:0] bg_q, output [10:0] tx_a, input [7:0] tx_q, output [6:0] sp_a, input [7:0] sp0_q, sp1_q,
	output [13:0] chr_a, input [7:0] chr_q, output [15:0] spr_a, input [7:0] spr_q0, spr_q1, spr_q2, output [4:0] pen
);
endmodule
