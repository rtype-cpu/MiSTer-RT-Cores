// Simulation only: the three sound sources alone, driven by the writes that MAME logged
module snd_top (input clk, reset, ce, we_ay, we_msm, input [3:0] a, input [7:0] din, output [9:0] ay, output signed [15:0] msm);
jt49 #(.COMP(3'd7), .MUTE_NULL_PERIOD(0), .ENV_RESET(1)) psg (.rst_n(~reset), .clk(clk), .clk_en(ce), .addr(a), .cs_n(~we_ay), .wr_n(~we_ay), .din(din), .sel(1'b1), .dout(), .sound(ay), .A(), .B(), .C(), .sample(),
	.IOA_in(8'hFF), .IOA_out(), .IOA_oe(), .IOB_in(8'hFF), .IOB_out(), .IOB_oe());
msm5232 m (.clk(clk), .reset(reset), .ce(ce), .we(we_msm), .a(a), .din(din), .sound(msm));
endmodule
