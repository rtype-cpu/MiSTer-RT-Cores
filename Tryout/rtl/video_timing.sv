// 6 MHz pixels, 384 x 272: 15.625 kHz, 57.44 Hz.
// The raster is the one of Data East's other 12 MHz boards of the time
// (B-Wings schematics; Burger Time, Karnov, Bad Dudes).
module video_timing
(
	input            clk,
	input            ce_pix,
	input      [3:0] h_adj, v_adj, // moves the picture right and down, -8 to 7 (not on the board)
	output reg [8:0] h = 0,        // 0..255 is the picture
	output reg [8:0] v = 9'd240,   // 8..247 is the picture
	output           hblank,
	output           vblank,
	output           hsync,
	output           vsync
);
// A new position is taken over in mid picture, far from both syncs: no pulse is ever cut.
reg signed [3:0] ha = 0, va = 0;
always @(posedge clk) if(ce_pix) begin
	if(h == 9'd0 && v == 9'd128) begin ha <= h_adj; va <= v_adj; end
	h <= h + 1'd1;
	if(h == 9'd383) begin
		h <= 0;
		v <= (v == 9'd271) ? 9'd0 : v + 1'd1;
	end
end
assign hblank = h[8];
assign vblank = v < 9'd8 || v >= 9'd248;
wire [8:0] hs0 = 9'd296 - {{5{ha[3]}}, ha};       // 289..304, blank from 256
wire [8:0] vs0 = 9'd256 - {{5{va[3]}}, va};       // 249..264, blank from 248
assign hsync  = h >= hs0 && h < hs0 + 9'd32;
assign vsync  = v >= vs0 && v < vs0 + 9'd3;
endmodule
