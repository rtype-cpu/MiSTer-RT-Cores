// timing and shorter picture alone, for sync_test.cpp
module sync_top (input clk, mame, input [3:0] h_adj, v_adj, input [1:0] shorter, output hblank, vblank, hsync, vsync, output reg [2:0] div);
initial div = 0;
always @(posedge clk) div <= div + 1'd1;
wire ce = &div; wire [1:0] mode; wire [8:0] h, v; wire hb, vb, hs, vs; reg [3:0] q = 0;
video_timing t (.clk(clk), .ce_pix(ce), .mame(mame), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mode(mode), .h(h), .v(v), .quiet(), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
always @(posedge clk) if (ce) q <= {hb, vb, hs, vs};
shorter s (.clk(clk), .ce(ce), .mode(mode), .h(h), .v(v), .c(24'd0), .c_hb(q[3]), .c_vb(q[2]), .c_hs(q[1]), .c_vs(q[0]), .ce_pix(), .rgb(), .hblank(hblank), .vblank(vblank), .hsync(hsync), .vsync(vsync));
endmodule
