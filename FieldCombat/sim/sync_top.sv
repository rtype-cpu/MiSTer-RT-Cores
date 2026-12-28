// Picture timing and output of the board, with a test picture: the colour of a pixel tells its place
module sync_top (input clk, orig, input [3:0] h_adj, v_adj, input [1:0] shorter, output ce_pix, output reg hblank, vblank, hsync, vsync, output reg [7:0] o_q, output [8:0] h, output [7:0] v);
reg [2:0] div = 0; always @(posedge clk) div <= div + 1'd1;
wire ce = &div; wire hb, vb, hs, vs, line_end, o_hb, o_vb; wire [1:0] mode; wire [7:0] o;
video_timing t (.clk(clk), .ce_pix(ce), .orig(orig), .h_adj(h_adj), .v_adj(v_adj), .shorter(shorter), .mode(mode), .h(h), .v(v), .line_end(line_end), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
reg hb_d, vb_d, hs_d, vs_d; reg [7:0] c;
always @(posedge clk) if (ce) begin {hb_d, vb_d, hs_d, vs_d} <= {hb, vb, hs, vs}; c <= h[7:0] * 8'd7 + v * 8'd29 + {7'd0, h[8]}; end
shorter s (.clk(clk), .ce(ce), .mode(mode), .h(h), .v(v), .c(c), .c_hb(hb_d), .c_vb(vb_d), .ce_pix(ce_pix), .o(o), .o_hb(o_hb), .o_vb(o_vb));
always @(posedge clk) if (ce_pix) begin {hblank, vblank, hsync, vsync} <= {o_hb, o_vb, hs_d, vs_d}; o_q <= o; end
endmodule
