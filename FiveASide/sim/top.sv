// Simulation top: board with an SDRAM model
module top(output [28:0] dd_a, output [63:0] dd_d, output dd_we, output [31:0] fb_base, input fb_vbl, input dd_busy, input clk_ram, input clk, input clk_chip, input [1:0] shorter, input ram_init, reset, echo_mame, single, flip, pause,
	input l_wr, input [21:0] l_addr, input [7:0] l_data, output l_wait,
	input nv_wr, input [6:0] nv_a, input [7:0] nv_d, output [7:0] nv_q, output nv_changed,
	input [11:0] tb1x, tb1y, tb2x, tb2y, input [2:0] sw1, sw2, input test,
	output ce_pix, output [23:0] rgb, rgb_a, rgb_b, output hblank, vblank, hsync, vsync, field,
	output signed [15:0] left, right, output sample,
	output dbg_ret, dbg_int, dbg_io, dbg_iowr, dbg_vb, dbg_page, dbg_swr, dbg_late, dbg_empty, dbg_sr, dbg_wempty, output [9:0] dbg_srn, output [31:0] dbg_srv, output [31:0] dbg_pc, dbg_ioa, dbg_iod, output [9:0] dbg_sa, output [7:0] dbg_sd);
wire [15:0] DQ; wire [12:0] A; wire [1:0] BA; wire L,H,CS,RAS,CAS,WE,CKE;
board board(.*, .h_adj(4'd0), .v_adj(4'd0), .SDRAM_DQ(DQ), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQML(L), .SDRAM_DQMH(H), .SDRAM_nCS(CS), .SDRAM_nRAS(RAS), .SDRAM_nCAS(CAS), .SDRAM_nWE(WE), .SDRAM_CKE(CKE));
sdram_chip chip(.clk(clk_chip), .dq(DQ), .a(A), .ba(BA), .dqm({H,L}), .cs_n(CS), .ras_n(RAS), .cas_n(CAS), .we_n(WE));
hdmi_rotate hr(.clk, .ce(ce_pix), .rgb_a, .rgb_b, .hblank, .vblank, .enable(1'b1), .FB_EN(), .FB_FORMAT(), .FB_WIDTH(), .FB_HEIGHT(), .FB_BASE(fb_base), .FB_STRIDE(), .FB_VBL(fb_vbl), .FB_LL(1'b0), .DDRAM_CLK(), .DDRAM_BUSY(dd_busy), .DDRAM_BURSTCNT(), .DDRAM_ADDR(dd_a), .DDRAM_DIN(dd_d), .DDRAM_BE(), .DDRAM_WE(dd_we), .DDRAM_RD());
endmodule
