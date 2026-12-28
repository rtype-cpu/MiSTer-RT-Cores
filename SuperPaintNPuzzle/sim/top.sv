// Simulation: the board and an SDRAM together, as in the MiSTer core
module top
(
	input clk, cclk, reset, pause, as_mame, input ld_wr, input [19:0] ld_a, input [7:0] ld_d, output ld_wait,
	input nv_we, input [6:0] nv_a, input [7:0] nv_d, output [7:0] nv_q, output nv_write,
	input [7:0] in0, in1, in2, input coin2, output [7:0] ticket, input press, input [9:0] touch_x, touch_y,
	input flip, input [3:0] h_adj, v_adj, input ptr_on, input [7:0] ptr_x, input [8:0] ptr_y, input [23:0] ptr_rgb, output [23:0] cur_rgb, output cur_wr, cur_on,
	output ce_pix, hblank, vblank, hsync, vsync, output [23:0] rgb, output frame, line, paused, ready, output signed [15:0] audio,
	input rp_intr, rp_nmi, input [31:0] rp_at, input [7:0] rp_q, rp_vec
);
// registers, because Verilator works out everything behind an input twice
reg r_reset; always @(posedge clk) r_reset <= reset;
reg r_pause; always @(posedge clk) r_pause <= pause;
reg r_as_mame; always @(posedge clk) r_as_mame <= as_mame;
reg [7:0] r_in0; always @(posedge clk) r_in0 <= in0;
reg [7:0] r_in1; always @(posedge clk) r_in1 <= in1;
reg [7:0] r_in2; always @(posedge clk) r_in2 <= in2;
reg r_coin2; always @(posedge clk) r_coin2 <= coin2;
reg r_press; always @(posedge clk) r_press <= press;
reg [9:0] r_touch_x; always @(posedge clk) r_touch_x <= touch_x;
reg [9:0] r_touch_y; always @(posedge clk) r_touch_y <= touch_y;
reg r_flip; always @(posedge clk) r_flip <= flip;
reg [3:0] r_h_adj; always @(posedge clk) r_h_adj <= h_adj;
reg [3:0] r_v_adj; always @(posedge clk) r_v_adj <= v_adj;
reg r_ptr_on; always @(posedge clk) r_ptr_on <= ptr_on;
reg [7:0] r_ptr_x; always @(posedge clk) r_ptr_x <= ptr_x;
reg [8:0] r_ptr_y; always @(posedge clk) r_ptr_y <= ptr_y;
reg [23:0] r_ptr_rgb; always @(posedge clk) r_ptr_rgb <= ptr_rgb;
reg r_rp_intr; always @(posedge clk) r_rp_intr <= rp_intr;
reg r_rp_nmi; always @(posedge clk) r_rp_nmi <= rp_nmi;
reg [31:0] r_rp_at; always @(posedge clk) r_rp_at <= rp_at;
reg [7:0] r_rp_q; always @(posedge clk) r_rp_q <= rp_q;
reg [7:0] r_rp_vec; always @(posedge clk) r_rp_vec <= rp_vec;
wire [12:0] A; wire [1:0] BA; wire [15:0] DQ; wire DQML, DQMH, nCS, nRAS, nCAS, nWE, CKE;
board board (.sd_hold(1'b0), .spk_on(1'b1), .clk, .cclk, .reset(r_reset), .pause(r_pause), .paused, .as_mame(r_as_mame), .ld_wr, .ld_a, .ld_d, .ld_wait, .nv_we, .nv_a, .nv_d, .nv_q, .nv_write, .in0(r_in0), .in1(r_in1), .in2(r_in2), .coin2(r_coin2), .ticket, .press(r_press), .touch_x(r_touch_x), .touch_y(r_touch_y),
	.flip(r_flip), .h_adj(r_h_adj), .v_adj(r_v_adj), .ptr_on(r_ptr_on), .ptr_x(r_ptr_x), .ptr_y(r_ptr_y), .ptr_rgb(r_ptr_rgb), .cur_rgb, .cur_wr, .cur_on, .ce_pix, .hblank, .vblank, .hsync, .vsync, .rgb, .frame, .line, .ready, .audio,
`ifdef REPLAY
	.rp_intr(r_rp_intr), .rp_nmi(r_rp_nmi), .rp_at(r_rp_at), .rp_q(r_rp_q), .rp_vec(r_rp_vec),
`endif
	 .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH), .SDRAM_nCS(nCS), .SDRAM_nRAS(nRAS), .SDRAM_nCAS(nCAS), .SDRAM_nWE(nWE), .SDRAM_CKE(CKE));
sdram_chip chip (.clk(clk), .A(A), .BA(BA), .DQ(DQ), .DQML(DQML), .DQMH(DQMH), .cmd({nCS, nRAS, nCAS, nWE}));
endmodule
