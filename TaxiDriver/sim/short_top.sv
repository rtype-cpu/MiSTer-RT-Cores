// Simulation only: picture counters, short_picture.sv and the video output of the framework, with a test
// picture in which every dot, line and picture is different. Next to it the same without short_picture.sv.
module short_top
(
	input clk, input [1:0] want, input [3:0] h_adj, input [3:0] v_adj, input [7:0] pic,
	output [8:0] h, output [8:0] v, output ce, output [1:0] size,
	// before the framework: 0 with, 1 without short_picture
	output [1:0] p_ce, output [1:0] p_hb, output [1:0] p_vb, output [1:0] p_hs, output [1:0] p_vs, output [47:0] p_rgb,
	// after it
	output [1:0] g_ce, output [1:0] g_de, output [1:0] g_hs, output [1:0] g_vs, output [47:0] g_rgb
);
reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce = (div == 7);
assign size = short_picture.size;

wire [8:0] h2, v2;
wire hb, vb, hs, vs, hb2, vb2, hs2, vs2, h_mid, take;
video_timing timing  (.clk(clk), .ce_pix(ce), .mame_rate(1'b0), .h_adj(h_adj), .v_adj(v_adj), .h_mid(h_mid), .take(take), .h(h),  .v(v),  .hblank(hb),  .vblank(vb),  .vbl_start(), .hsync(hs),  .vsync(vs));
video_timing timing2 (.clk(clk), .ce_pix(ce), .mame_rate(1'b0), .h_adj(h_adj), .v_adj(v_adj), .h_mid(1'b0),  .take(1'b0), .h(h2), .v(v2), .hblank(hb2), .vblank(vb2), .vbl_start(), .hsync(hs2), .vsync(vs2));

wire [23:0] colour = {pic ^ {v[8], 7'd0}, v[7:0], h[7:0]};
reg  [23:0] n_rgb, o_rgb;
reg n_hb, n_vb, n_hs, n_vs, o_hb, o_vb, o_hs, o_vs;
always @(posedge clk) if (ce) begin
	n_rgb <= (hb | vb) ? 24'd0 : colour;   {n_hb, n_vb, n_hs, n_vs} <= {hb, vb, hs, vs};
	o_rgb <= (hb2 | vb2) ? 24'd0 : colour; {o_hb, o_vb, o_hs, o_vs} <= {hb2, vb2, hs2, vs2};
end

short_picture short_picture
(
	.clk(clk), .ce(ce), .h(h), .v(v), .want(want), .h_adj(h_adj), .h_mid(h_mid), .take(take),
	.colour(colour), .vb(vb), .hs(hs), .vs(vs),
	.rgb_in(n_rgb), .hblank_in(n_hb), .vblank_in(n_vb), .hsync_in(n_hs), .vsync_in(n_vs),
	.ce_out(p_ce[0]), .rgb_out(p_rgb[23:0]), .hblank_out(p_hb[0]), .vblank_out(p_vb[0]), .hsync_out(p_hs[0]), .vsync_out(p_vs[0])
);
assign p_ce[1] = ce;
assign p_rgb[47:24] = o_rgb;
assign {p_hb[1], p_vb[1], p_hs[1], p_vs[1]} = {o_hb, o_vb, o_hs, o_vs};

genvar i;
generate for (i = 0; i < 2; i = i + 1) begin : out
	wire [21:0] gamma_bus;
	assign gamma_bus[20:0] = {clk, 20'd0};
	arcade_video #(256, 24) arcade_video
	(
		.clk_video(clk), .ce_pix(p_ce[i]), .RGB_in(p_rgb[24*i +: 24]), .HBlank(p_hb[i]), .VBlank(p_vb[i]), .HSync(p_hs[i]), .VSync(p_vs[i]),
		.CLK_VIDEO(), .CE_PIXEL(g_ce[i]), .VGA_R(g_rgb[24*i+16 +: 8]), .VGA_G(g_rgb[24*i+8 +: 8]), .VGA_B(g_rgb[24*i +: 8]),
		.VGA_HS(g_hs[i]), .VGA_VS(g_vs[i]), .VGA_DE(g_de[i]), .VGA_SL(), .fx(3'd0), .forced_scandoubler(1'b0), .gamma_bus(gamma_bus)
	);
end endgenerate
endmodule

// from sys_top.v
module sync_fix(input clk, input sync_in, output sync_out);
assign sync_out = sync_in ^ pol;
reg pol;
always @(posedge clk) begin
	reg [31:0] cnt;
	reg s1,s2;
	s1 <= sync_in;
	s2 <= s1;
	cnt <= s2 ? (cnt - 1) : (cnt + 1);
	if(~s2 & s1) begin
		cnt <= 0;
		pol <= cnt[31];
	end
end
endmodule

// The scandoubler is off here, and Verilator doesn't take its filter
module Hq2x #(parameter LENGTH = 0, HALF_DEPTH = 0)
(
	input clk, input ce_in, input [23:0] inputpixel, input disable_hq2x, input reset_frame, input reset_line,
	input ce_out, input [1:0] read_y, input hblank, output [23:0] outpixel
);
assign outpixel = 0;
endmodule