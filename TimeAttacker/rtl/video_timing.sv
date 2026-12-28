// Dot and line counters, blanking and sync: 256 dots a line, 256 lines a picture.
// The position of the sync pulses is taken over once per picture, in the middle, so that they stay whole.
module video_timing
(
	input             clk,
	input             ce_pix,
	input signed [3:0] h_adj, v_adj,
	output reg  [7:0] h, v,
	output            line,          // last dot of a line
	output reg        hblank, vblank, hsync, vsync
);
initial begin h = 0; v = 0; end
assign line = ce_pix && (h == 8'd255);

reg signed [3:0] ha = 0, va = 0;
wire signed [8:0] hs = 9'sd233 + {{5{ha[3]}}, ha}, vs = 9'sd253 + {{5{va[3]}}, va};
wire [7:0] hs_d = h - hs[7:0], vs_d = v - vs[7:0];
always @(posedge clk) begin
	if (ce_pix && h == 8'd128 && v == 8'd120) begin   // in the middle of a line, or a pulse could come twice
		ha <= h_adj; va <= v_adj;
	end
	if (ce_pix) begin
		h <= h + 1'd1;
		if (h == 8'd255) v <= v + 1'd1;
		hblank <= (h < 8'd24) || (h > 8'd223);
		vblank <= (v < 8'd13) || (v > 8'd244);
		hsync  <= (hs_d < 8'd19);
		if (hs_d == 0) vsync <= (vs_d < 8'd3);
	end
end
endmodule
