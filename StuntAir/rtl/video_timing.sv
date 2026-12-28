//============================================================================
//  Nuova Videotron Stunt Air, video timing
//
//  Dot clock 6.144 MHz (18.432 MHz crystal / 3), 384 dots per line and 264
//  lines: 16.0 kHz and 60.6 Hz. Nobody has published a measurement of the board.
//  These are the counts of the many boards with this crystal and a 256 x 224
//  picture.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module video_timing
(
	input            clk,
	input            ce_pix,
`ifdef VERILATOR
	input            mame_t,    // 400 x 256, which gives MAME's 60 Hz and its blanking
`endif

	input      [3:0] h_adj,     // signed, moves the picture, 2 dot steps
	input      [3:0] v_adj,     // signed, 1 line steps

	output reg [8:0] h = 0,     // 0-383, picture is 0-255
	output reg [8:0] v = 0,     // 0-263, picture is 0-223
	output     [8:0] h_last,
	output     [8:0] v_last,

	output           hblank,
	output           vblank,
	output reg       hsync,
	output reg       vsync
);

`ifdef VERILATOR
assign h_last = mame_t ? 9'd399 : 9'd383;
assign v_last = mame_t ? 9'd255 : 9'd263;
`else
assign h_last = 9'd383;
assign v_last = 9'd263;
`endif

// The place of the sync pulses inside the blanking is not known from the
// board, so they are placed to centre the picture.
localparam [8:0] HS_START  = 9'd305;
localparam [8:0] HS_LEN    = 9'd30;
localparam [8:0] VS_START  = 9'd236;
localparam [8:0] VS_LEN    = 9'd4;

assign hblank = h >= 9'd256;
assign vblank = v >= 9'd224;

// Moving the sync later moves the picture earlier on the screen. A new position is
// taken over in the middle of the picture, so that no pulse is cut or doubled.
reg  [8:0] hs_start = HS_START;
reg  [8:0] vs_start = VS_START;
always @(posedge clk) if (ce_pix && h == 9'd100 && v == 9'd100) begin
	hs_start <= HS_START - {{4{h_adj[3]}}, h_adj, 1'b0};
	vs_start <= VS_START - {{5{v_adj[3]}}, v_adj};
end

always @(posedge clk) if (ce_pix) begin
	if (h == h_last) begin
		h <= 0;
		v <= (v == v_last) ? 9'd0 : v + 1'd1;
	end
	else h <= h + 1'd1;

	hsync <= (h >= hs_start) && (h < hs_start + HS_LEN);
	if (h == hs_start) vsync <= (v >= vs_start) && (v < vs_start + VS_LEN);
end

endmodule
