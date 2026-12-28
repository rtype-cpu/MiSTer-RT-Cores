// The beam counters and Shorter Picture with a pattern in place of the game: colour = number of the line and of the dot
module hv_top (input clk, input [3:0] h_adj, v_adj, input [1:0] shorter, output ce_pix, output [23:0] rgb, output hblank, vblank, hsync, vsync, output [9:0] h, output [8:0] v, output [1:0] mode);
reg [2:0] p = 0; always @(posedge clk) p <= p == 5 ? 3'd0 : p + 1'd1;
wire ce = p == 5, hb, vb; wire [9:0] x = h - 10'd16; reg [23:0] c;
wire [14:0] pat = {x[4:0] ^ v[4:0], x[8:4], v[7:3]} + {v[3:0], 11'd0};
always @(posedge clk) if (ce) c <= {pat[14:10], pat[14:12], pat[9:5], pat[9:7], pat[4:0], pat[4:2]};
quizpun_timing t (.clk, .ce_pix(ce), .h_adj, .v_adj, .turn_in(1'b0), .turn(), .shorter, .mode, .h, .v, .line_end(), .frame_end(), .hblank(hb), .vblank(vb), .hsync, .vsync);
shorter s (.clk, .ce, .mode, .h, .v, .c, .c_hb(hb), .c_vb(vb), .ce_pix, .o(rgb), .o_hb(hblank), .o_vb(vblank));
endmodule
