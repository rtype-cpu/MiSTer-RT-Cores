// Shorter Picture, see tb_short.cpp. Two machines with the same registers and the same (made up) video memory: `a` is the reference, `b` has
// the option. Both go through the framework's arcade_video as in RocknTread.sv. Built with an older rtl folder, `a` is that version.
module short_top (input logic clk, reset, we, input logic [4:0] addr, input logic [15:0] din, input logic flip_osd, pause, input logic signed [4:0] hpos, input logic [1:0] shorter,
	input logic [15:0] seed,
	output logic a_ce, a_hb, a_vb, a_hs, a_vs, b_ce, b_hb, b_vb, b_hs, b_vs, output logic [23:0] a_c, b_c,
	output logic a_pe, a_de, a_h, a_v, b_pe, b_de, b_h, b_v, b_cs, output logic [23:0] a_p, b_p);
	function automatic logic [15:0] h(input logic [17:0] a); logic [31:0] x; x = 32'({seed, a}) * 32'd2654435761; x = x ^ (x >> 15); x = x * 32'd2246822519; h = x[28:13]; endfunction
	function automatic logic [63:0] w(input logic [19:0] a); w = {h({a[15:0], 2'd3}), h({a[15:0], 2'd2}), h({a[15:0], 2'd1}), h({a[15:0], 2'd0})}; endfunction
`define MACHINE(V, X, S) \
	logic [12:0] X``fa, X``ba, X``oa, X``pa; logic [14:0] X``ra, X``la; logic [15:0] X``fd, X``bd, X``od, X``rd, X``ld; logic [7:0] X``pd; \
	logic [16:0] X``fr; logic [17:0] X``br, X``rr; logic [18:0] X``sr; \
	always_ff @(posedge clk) begin X``fd <= h({5'd1, X``fa}); X``bd <= h({5'd2, X``ba}); X``od <= h({5'd3, X``oa}); X``pd <= {2'd0, X``pa[8:3] == 0 ? 3'd6 : X``pa[5:3], 3'd0}; X``rd <= h({3'd4, X``ra}); X``ld <= h({3'd5, X``la}); end \
	V u_``X (.clk, .reset, .crtc_we(we), .scr_we(1'b0), .rot_we(1'b0), .reg_a(addr), .reg_d(din), .flip_osd, .layer_off(4'd0), .pause, .hpos, .shorter(S), \
		.fg_va(X``fa), .fg_vd(X``fd), .bg_va(X``ba), .bg_vd(X``bd), .rot_va(X``ra), .rot_vd(X``rd), .obj_va(X``oa), .obj_vd(X``od), .pri_va(X``pa), .pri_vd(X``pd), .pal_va(X``la), .pal_vd(X``ld), \
		.fg_ra(X``fr), .bg_ra(X``br), .ro_ra(X``rr), .sp_ra(X``sr), .fg_ok(1'b1), .bg_ok(1'b1), .ro_ok(1'b1), .sp_ok(1'b1), .tile_rd(w(20'(X``fr) ^ 20'(X``br))), .sp_rd(w(20'(X``sr))), \
		.ce_pix(X``ce), .hb(X``hb), .vb(X``vb), .hs(X``hs), .vs(X``vs), .r(X``c[23:16]), .g(X``c[15:8]), .b(X``c[7:0]));
	`MACHINE(`REF, a_, 2'd0)
	`MACHINE(video, b_, shorter)
	wire [21:0] g1, g2; assign g1[20:0] = 0, g2[20:0] = 0;
	arcade_video #(320, 24) va (.clk_video(clk), .ce_pix(a_ce), .RGB_in(a_c), .HBlank(a_hb), .VBlank(a_vb), .HSync(a_hs), .VSync(a_vs), .CE_PIXEL(a_pe), .VGA_R(a_p[23:16]), .VGA_G(a_p[15:8]), .VGA_B(a_p[7:0]),
		.VGA_HS(a_h), .VGA_VS(a_v), .VGA_DE(a_de), .fx(3'd0), .forced_scandoubler(1'b0), .gamma_bus(g1));
	arcade_video #(320, 24) vb (.clk_video(clk), .ce_pix(b_ce), .RGB_in(b_c), .HBlank(b_hb), .VBlank(b_vb), .HSync(b_hs), .VSync(b_vs), .CE_PIXEL(b_pe), .VGA_R(b_p[23:16]), .VGA_G(b_p[15:8]), .VGA_B(b_p[7:0]),
		.VGA_HS(b_h), .VGA_VS(b_v), .VGA_DE(b_de), .fx(3'd0), .forced_scandoubler(1'b0), .gamma_bus(g2));
	csync cs (.clk, .hsync(b_h), .vsync(b_v), .csync(b_cs));
endmodule
// not used without a scandoubler; Verilator doesn't take the original
module Hq2x #(parameter LENGTH = 0, HALF_DEPTH = 0) (input clk, ce_in, input [23:0] inputpixel, input disable_hq2x, reset_frame, reset_line, ce_out, input [1:0] read_y, input hblank, output [23:0] outpixel); assign outpixel = 0; endmodule
