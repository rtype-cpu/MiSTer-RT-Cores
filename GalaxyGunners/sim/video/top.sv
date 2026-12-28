module top (input clk, input ce_pix, input flip, input long_frame, output [14:0] rgb, output hblank, vblank, hsync, vsync, vbl_start, late, ready, input rom_req, input [16:0] rom_addr, output rom_ok);
wire gfx_req, gfx_ack, gfx_ok; wire [17:0] gfx_addr; wire [95:0] gfx_q;
video v (.clk, .ce_pix, .long_frame, .flip, .h_adj(0), .v_adj(0), .cpu_a(0), .cpu_d(0), .we_pal(0), .we_spr(0), .we_spr2(0), .q_pal(), .q_spr(), .q_spr2(),
	.gfx_req, .gfx_addr, .gfx_ack, .gfx_q, .gfx_ok, .vbl_start, .busy_copy(), .late, .rgb, .hblank, .vblank, .hsync, .vsync);
wire [15:0] dq; wire [12:0] a; wire [1:0] ba, dqm; wire r, c, w;
sdram s (.clk, .init(0), .restart(0), .ready, .rom_req, .rom_addr, .rom_q(), .rom_ok, .gfx_req, .gfx_addr, .gfx_ack, .gfx_q, .gfx_ok, .wr_req(0), .wr_bank(0), .wr_addr(0), .wr_data(0), .wr_ack(),
	.SDRAM_DQ(dq), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQML(dqm[0]), .SDRAM_DQMH(dqm[1]), .SDRAM_nCS(), .SDRAM_nRAS(r), .SDRAM_nCAS(c), .SDRAM_nWE(w), .SDRAM_CKE());
sdram_model m (.clk, .dq, .a, .ba, .dqm, .ras_n(r), .cas_n(c), .we_n(w));
endmodule
