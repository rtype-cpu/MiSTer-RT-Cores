// the core's picture part as in Arcade-TriSports.sv: video.sv, shorter.sv, video_mixer
module sync_top(input clk, clk2, rst, progressive, flip, input [3:0] h_adj, v_adj, input [1:0] shorter, input gamma, gw, input [9:0] gwa, input [7:0] gwd, output hs, vs, de, f1, ce, output frame,
	input [15:0] din, input [10:0] a, input we_bg, we_pal, ld_we, input [16:0] ld_a, input [7:0] ld_d,
	output ce_pix, hb, vb, output [23:0] rgb, vga, output [1:0] mode);
wire h, v, fld, dot, hb0, vb0; wire [9:0] dh; wire [8:0] dv, c; wire [1:0] sh; wire [7:0] r, g, b; wire [21:0] gb; assign gb[20:0] = {clk, gamma, gw, gwa, gwd}; assign mode = sh;
video video(.clk(clk), .rst(rst), .progressive(progressive), .flip(flip), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .din(din), .a(a), .we_spr(0), .we_bg(we_bg), .we_pal(we_pal), .spr_q(), .bg_q(), .spr_busy(), .bg_busy(),
	.ld_we(ld_we), .ld_a(ld_a), .ld_d(ld_d), .rom_req(), .rom_a(), .rom_ack(0), .rom_we(0), .rom_n(0), .rom_q(0), .irq(), .vblnk_n(), .hblnk_n(), .frame(frame), .ce_pix(), .r(r), .g(g), .b(b), .hblank(hb0), .vblank(vb0), .hsync(h), .vsync(v), .field(fld),
	.dot(dot), .dot_h(dh), .dot_v(dv), .short_on(sh));
shorter s(.clk(clk), .clk2(clk2), .ce(dot), .mode(sh), .h(dh), .gv(dv), .c({r[7:5], g[7:5], b[7:5]}), .c_hb(hb0), .c_vb(vb0), .ce_pix(ce_pix), .o(c), .o_hb(hb), .o_vb(vb));
assign rgb = {c[8:6], c[8:6], c[8:7], c[5:3], c[5:3], c[5:4], c[2:0], c[2:0], c[2:1]};
assign f1 = fld;
video_mixer #(.LINE_LENGTH(516), .HALF_DEPTH(0), .GAMMA(1)) mix(.CLK_VIDEO(clk2), .CE_PIXEL(ce), .ce_pix(ce_pix), .scandoubler(1'b0), .hq2x(1'b0), .gamma_bus(gb), .R(rgb[23:16]), .G(rgb[15:8]), .B(rgb[7:0]),
	.HSync(h), .VSync(v), .HBlank(hb), .VBlank(vb), .HDMI_FREEZE(1'b0), .freeze_sync(), .VGA_R(vga[23:16]), .VGA_G(vga[15:8]), .VGA_B(vga[7:0]), .VGA_VS(vs), .VGA_HS(hs), .VGA_DE(de));
endmodule
