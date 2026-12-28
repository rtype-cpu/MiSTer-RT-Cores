module top (input clk, input long_frame, input [3:0] h_adj, v_adj, output ce, output hblank, vblank, hsync, vsync, output [14:0] rgb, output act, output [8:0] h, v);
assign act = v0.act, h = v0.h, v = v0.v;
reg [2:0] d = 0; always @(posedge clk) d <= d == 5 ? 3'd0 : d + 1'd1;
assign ce = d == 5;
video v0 (.clk, .ce_pix(ce), .long_frame, .flip(1'b0), .h_adj, .v_adj, .cpu_a(17'd0), .cpu_d(8'd0), .we_pal(1'b0), .we_spr(1'b0), .we_spr2(1'b0), .q_pal(), .q_spr(), .q_spr2(),
	.gfx_req(), .gfx_addr(), .gfx_ack(1'b0), .gfx_q(96'd0), .gfx_ok(1'b0), .vbl_start(), .busy_copy(), .late(), .rgb, .hblank, .vblank, .hsync, .vsync);
endmodule
