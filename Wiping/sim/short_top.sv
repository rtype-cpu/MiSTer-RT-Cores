// The shorter picture alone, fed with a counting pattern
// Build in sim: verilator --cc --exe --build -O3 --top-module short_top -Mdir obj/short -o t (this file, the two modules, $PWD/tb_short.cpp)
module short_top
(
	input clk, input on, input [3:0] h_adj, v_adj,
	output ce_in, output [23:0] rgb_in, output hb_in, vb_in, hs_in, vs_in,
	output ce, output [23:0] rgb, output hb, vb, hs, vs
);
reg [2:0] div = 0;
always @(posedge clk) div <= div + 1'd1;
assign ce_in = &div;
wire [8:0] h, v;
video_timing timing (.clk(clk), .ce_pix(ce_in), .h_adj(h_adj), .v_adj(v_adj), .h(h), .v(v), .hblank(hb_in), .vblank(vb_in), .hsync(hs_in), .vsync(vs_in));
assign rgb_in = {6'h2A, v, h};
short_picture short_picture (.clk(clk), .on(on), .ce_in(ce_in), .rgb_in(rgb_in), .hblank_in(hb_in), .vblank_in(vb_in), .hsync_in(hs_in), .vsync_in(vs_in),
	.ce(ce), .rgb(rgb), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
endmodule
