// The core with the start signals of the top file (PLL lock, download) and the strict SDRAM chip. glitch: the chip gets no clock although the PLL says locked
module top (input clk, input ext_reset, pll_locked, glitch, download, input [7:0] p1, p2, dsw1, dsw2,
	output ce_pix, output [14:0] rgb, output hblank, vblank, hsync, vsync, output signed [15:0] audio, output ready,
	input ioctl_wr, input [21:0] ioctl_addr, input [7:0] ioctl_dout, output ioctl_wait);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba, dqm; wire r, c, w, cs, cke;
wire reset = ext_reset | download | ~pll_locked;
reg [1:0] lock_r = 0;
always @(posedge clk) lock_r <= {lock_r[0], pll_locked};
reg dl_old = 0, restart = 0;
always @(posedge clk) begin dl_old <= download; restart <= download & ~dl_old; end
galaxygn_mem g (.clk, .reset,
`ifndef V1
	.init(~lock_r[1]),
`ifndef V2
	.restart,
`endif
`endif
	.pause(1'b0), .p1, .p2, .dsw1, .dsw2, .flip(1'b0), .long_frame(1'b0), .h_adj(4'd0), .v_adj(4'd0), .ce_pix, .rgb, .hblank, .vblank, .hsync, .vsync, .audio, .ready,
	.ioctl_wr, .ioctl_addr, .ioctl_dout, .ioctl_wait,
	.SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(cs), .SDRAM_nRAS(r), .SDRAM_nCAS(c), .SDRAM_nWE(w), .SDRAM_CKE(cke));
sdram_strict #(.CLK_PS(20833)) chip (.clk(~clk), .A(a), .BA(ba), .DQ(dq), .DQML(dqm[0]), .DQMH(dqm[1]), .nCS(cs), .nRAS(r), .nCAS(c), .nWE(w), .CKE(cke), .unlocked(~pll_locked | glitch));
endmodule
