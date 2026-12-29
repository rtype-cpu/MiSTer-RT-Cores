// The picture timing with random dots, and the shorter picture behind it.
module shorter_top
(
	input clk, enable, input [7:0] v_first, v_last, v_sync, input [3:0] h_adj, v_adj, input [2:0] dots,
	output ce_in, output reg [23:0] rgb_in, output reg hblank_in, vblank_in, hsync_in, vsync_in,
	output ce_out, output [23:0] rgb_out, output hblank_out, vblank_out, hsync_out, vsync_out
);
reg [3:0] div = 0;
assign ce_in = (div == 9);
always @(posedge clk) div <= ce_in ? 4'd0 : div + 1'd1;
wire hb, vb, hs, vs;
video_timing timing (.clk(clk), .ce_pix(ce_in), .v_first, .v_last, .v_sync, .h_adj, .v_adj, .h(), .v(), .hblank(hb), .vblank(vb), .hsync(hs), .vsync(vs));
always @(posedge clk) if (ce_in) begin
	rgb_in <= (hb | vb) ? 24'd0 : {{8{dots[2]}}, {8{dots[1]}}, {8{dots[0]}}};
	hblank_in <= hb; vblank_in <= vb; hsync_in <= hs; vsync_in <= vs;
end
shorter shorter (.*);
endmodule
