//============================================================================
//  Gomoku Narabe Renju picture timing
//
//  18.432 MHz crystal / 3 = 6.144 MHz dot clock, 384 dots x 264 lines, as MAME
//  assumes for the maker's Wiping, not confirmed: 16.000 kHz and 60.61 Hz.
//  256 x 224 dots are visible, lines 16 to 239.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
	input            as_mame,   // simulation: 400 x 256, 60 Hz as in MAME
	input            slow,      // 391 dots: 15.71 kHz, 59.5 Hz

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // picture is 0-255
	output reg [8:0] v = 0,     // picture is 16-239

	output           hblank,
	output           vblank,
	output           vbl_start, // with ce_pix: the last dot before vblank
	output           take_over, // with ce_pix: once a picture, away from the syncs
	output reg       hsync,
	output reg       vsync
);

localparam [8:0] HS_START = 9'd300, HS_LEN = 9'd29;   // 4.7 us
localparam [8:0] VS_START = 9'd250, VS_LEN = 9'd3;

// Menu settings are taken over at the end of line 100 only, so no pulse or line is cut
reg  [3:0] h_now = 0, v_now = 0;
reg        slow_now = 0;

wire [8:0] h_last = as_mame ? 9'd399 : slow_now ? 9'd390 : 9'd383;
wire [8:0] v_last = as_mame ? 9'd255 : 9'd263;

assign hblank    = h[8];
assign vblank    = (v < 9'd16) || (v >= 9'd240);
assign vbl_start = (h == h_last) && (v == 9'd239);
assign take_over = (h == h_last) && (v == 9'd100);

wire [8:0] hs_start = HS_START - {{4{h_now[3]}}, h_now, 1'b0};
wire [8:0] vs_start = VS_START - {{5{v_now[3]}}, v_now};

always @(posedge clk) if (ce_pix) begin
	if (take_over) begin h_now <= h_adj; v_now <= v_adj; slow_now <= slow; end

	if (h == h_last) begin
		h <= 0;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
