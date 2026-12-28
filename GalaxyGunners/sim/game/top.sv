module top (input clk, input reset, input [7:0] p1, p2, dsw1, dsw2, input flip, long_frame, pause,
	output ce_pix, output [14:0] rgb, output hblank, vblank, hsync, vsync, output signed [15:0] audio, output ready,
	input ioctl_wr, input [21:0] ioctl_addr, input [7:0] ioctl_dout, output ioctl_wait);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba, dqm; wire r, c, w;
galaxygn_mem g (.clk, .reset, .init(1'b0), .restart(1'b0), .pause, .p1, .p2, .dsw1, .dsw2, .flip, .long_frame, .h_adj(4'd0), .v_adj(4'd0), .ce_pix, .rgb, .hblank, .vblank, .hsync, .vsync, .audio, .ready,
	.ioctl_wr, .ioctl_addr, .ioctl_dout, .ioctl_wait,
	.SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(), .SDRAM_nRAS(r), .SDRAM_nCAS(c), .SDRAM_nWE(w), .SDRAM_CKE());
sdram_model m (.clk, .dq, .a, .ba, .dqm, .ras_n(r), .cas_n(c), .we_n(w));
endmodule
